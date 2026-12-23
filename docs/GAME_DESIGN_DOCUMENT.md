# A BRIDGE TOO FAR: RIVER ASSAULT
## Game Design Document

**Version:** 1.0 | **Status:** Pre-production working specification | **Date:** November 18, 2026  
**Primary platform:** Raspberry Pi 500 running 64-bit Raspberry Pi OS  
**Engine:** Godot 4.x with GDScript | **Players:** 1 or 2, local  
**Art direction:** Original 256-color Amiga AGA-inspired pixel art

> **Document purpose.** This is a practical development blueprint for the game, not a claim that any software or artwork has been implemented. Values labeled *proposed* are starting parameters to prototype and tune. Decisions labeled *confirmed* reflect the creative direction established for the project. Keep this document in version control and revise it when playtesting changes the design.

---

## 1. Executive Overview

**A Bridge Too Far: River Assault** is a top-down, vertically scrolling arcade combat game inspired by the accessible, fuel-conscious river flying of classic home-computer shooters, especially *River Raid*. Players pilot an attack aircraft upstream along a constrained river, avoid banks and obstacles, destroy hostile targets, manage fuel, and reach the final bridge. **Destroying that bridge completes the course.**

The distinguishing design features are: (1) five scenic, equally available river courses that emphasize variety rather than a required difficulty ladder; (2) throttle-controlled speed that also changes the aircraft's position on the screen, making fast flying exciting but reducing forward reaction time; (3) a true finish line and mission result for each course; and (4) simultaneous local competitive play on the *same* course with independent player cameras, enemies, fuel, and results.

The experience should feel like a polished, previously undiscovered early-1990s Amiga AGA arcade game, presented on a modern Raspberry Pi 500. It should be fast to start, understandable in seconds, rewarding to master, and appropriate for short solo sessions or two-person competitions.

### 1.1 Design pillars

1. **Easy to learn, hard to perfect.** Move, adjust speed, fire, survive, destroy the final bridge.
2. **Speed is a decision.** A faster pilot covers ground more quickly but has less time to respond to what appears ahead.
3. **Variety without a difficulty staircase.** Each stage has its own geography and tactical rhythm; none must be unlocked.
4. **Fair competition.** Two players get equivalent starting conditions and the same precomputed course, not a shared mutable battlefield.
5. **Authentic pixel discipline.** Original, clean, hand-refined pixel art constrained to a 256-color master palette.
6. **Pi-first simplicity.** Reliable gamepad input, responsive 2D performance, quick loading, readable menus, and offline play.

### 1.2 Design decisions at a glance

| Topic | Decision | Status |
|---|---|---|
| Working title | A Bridge Too Far: River Assault | Confirmed |
| Target platform | Raspberry Pi 500, 64-bit Raspberry Pi OS | Confirmed |
| Engine | Godot 4.x / GDScript | Proposed implementation |
| Perspective | Top-down vertical river scrolling | Confirmed |
| Visual style | Amiga AGA-inspired, maximum 256 simultaneous palette colors | Confirmed direction |
| Stage objective | Destroy the final bridge to finish | Confirmed |
| Stage progression | All courses available; varied rather than escalating difficulty | Confirmed |
| Player speed | Faster throttle moves plane higher in viewport and speeds world advance | Confirmed |
| Multiplayer | Two-player, local split-screen, same course, separate competition | Confirmed |
| Initial release | Five handcrafted/seeded course identities | Proposed scope |
| Starting lives / stage length | 3 lives / approximately 6 minutes at medium throttle | Proposed for tuning |

## 2. Audience, Tone, and Scope

**Audience:** Players who enjoy classic C64 and Amiga shooters; families and friends who want competitive couch multiplayer; retro-gaming enthusiasts; Raspberry Pi hobbyists.

**Tone:** Adventurous military-arcade action, not gritty military simulation. Readable, colorful, and energetic. No gore or graphic violence. The player is rewarded for piloting skill, good route choices, and accurate fire rather than complex aircraft management.

**Session length (proposed):** One course lasts roughly 4 minutes at sustained high speed, 6 minutes near medium speed, and 9 minutes at minimum speed, before crashes or other delays. These are rough balance targets, not hard limits. A five-stage championship would be roughly 25–45 minutes depending on pace.

**Release scope:** Windows/Linux development build plus a tested Linux ARM64 build for Raspberry Pi 500. Offline single player, offline two-player, five fixed courses, local high scores, original graphics and sound. Internet multiplayer, aircraft upgrades, level editors, and extensive narrative are outside the initial release.

## 3. Core Game Loop

1. From the title screen, select **Solo Flight**, **Time Trial**, **Two-Player River Race**, or **Championship**.
2. Select any available river course, review its environment and best results, and choose controls.
3. Spawn with a full fuel tank, a limited number of lives, and a short launch grace period.
4. Fly upstream automatically, steer left/right, modulate throttle, and fire at hazards and enemies.
5. Manage fuel by passing through marked friendly refueling points; take care not to destroy them.
6. Pass ordinary obstacles and optional bridges, rack up points, and navigate course-specific river shapes.
7. Recognize the clearly signposted **final bridge**; land enough hits to destroy it before passing the objective line.
8. See a mission-results screen with completion status, elapsed time, score, kills, lives lost, accuracy, and personal bests.
9. Retry immediately, select another river, or advance to the next championship round.

**Primary fail states:** All lives exhausted, fuel depletion leading to an unrecoverable crash/life loss, or crossing the objective exit without destroying the final bridge. A player who crashes but has lives remaining respawns at an earlier safe checkpoint with time and score penalties. An unfinished or failed run receives no valid completed-time record.

## 4. Aircraft Handling and Camera

### 4.1 Player inputs

- **Steer left/right:** Moves the aircraft horizontally over the river; no free backward flying.
- **Throttle up/down:** Changes forward world speed continuously within an allowed minimum and maximum.
- **Fire:** Repeating forward projectiles while held, with a controlled fire rate.
- **Pause / menu:** Pause and access Resume, Restart, Controls, and Quit Course.

**Proposed movement:** Aircraft travels automatically upstream even at minimum throttle. Left/right steering is responsive, with a slight acceleration/turn ease rather than heavy inertia. Do not use realistic flight physics that make narrow passages frustrating. Nose orientation may bank slightly for visual feedback, but collision remains predictable.

### 4.2 Speed/visibility tradeoff

At minimum throttle, the aircraft sits near the bottom of its view and the river scrolls relatively slowly. At maximum throttle, it moves substantially higher and the river advances faster. Thus, players sacrifice both **distance visible in front of the aircraft** and **time to react** in exchange for faster completion.

**Proposed initial numeric settings** for a 320 x 256 gameplay viewport:

| Parameter | At minimum throttle | At maximum throttle |
|---|---:|---:|
| Forward speed | 64 world pixels/second | 150 world pixels/second |
| Aircraft anchor Y (top = 0) | 226 px | 108 px |
| Approximate forward visible distance | 226 px | 108 px |
| Approximate time from top of viewport to aircraft | 3.5 s | 0.7 s |
| Throttle input | 0.0 | 1.0 |

**HUD units (0.16.0):** the HUD shows airspeed in knots and distance in nautical miles, at **1 NM = 1,500 world px**. Knots = px/s x 3600 / 1500, so the plane reads 154 kts at minimum throttle, 257 at half and 360 at full, and a river's 36,000 px to the final bridge is 24.0 NM. The two agree: at the knots shown, the miles count down in real time. Display only; flight still uses the px/s above.

**Implementation model:** `forward_speed = lerp(64, 150, throttle)` and `screen_anchor_y = lerp(226, 108, throttle)`. Position the camera from the player's world progress and desired screen anchor. **Do not** change simulation speed or animate scenery independently from real progression. Obstacles and bullets must remain in consistent world coordinates.

The numbers above are illustrative. Start with at least 70–90 pixels of clear look-ahead at top throttle after accounting for plane sprite and HUD, then test bridge readability. Add visual speed cues through water flow, exhaust, wind streaks, engine pitch, and camera movement without blurring pixel art.

### 4.3 Steering and safe space

The navigable water corridor changes along the course. Riverbank collision is lethal in classic arcade fashion. Buildings, rocks, islands, bridge supports, mines, and enemy craft use explicit collision masks and distinguishable sprites. Do not let decorative reeds or foam act as invisible solid objects.

The generator must never demand a turn beyond the aircraft's maximum lateral movement at the current encounter speed; at very high speeds, tighter bends can be risky but should still be theoretically passable. The player must be able to see the upcoming bend before it becomes unavoidable. Collision volumes should be slightly inset from visible sprite edges.

### 4.4 Lives, recovery, and invulnerability

**Proposed:** Three lives per course; one collision or enemy hit costs one life. Respawn at the most recent safe checkpoint with a full or partially replenished fuel tank, a brief 2-second invulnerability period, and obvious flashing. A crash costs a **10-second time penalty** and **500 score points**, floored at zero. The timer does not reset. The checkpoint is placed far enough upstream to prevent immediate re-collision. These penalties are tuning values, and every mode must use the same rules for both competitors.

## 5. Weapons, Combat, and Enemies

The basic aircraft carries a forward-firing cannon with unlimited ammunition. Fire rate and projectile speed should be fixed; accurate aiming should matter. No mandatory pickups, loadouts, secondary weapons, or sophisticated ballistics in the first release.

| Enemy / hazard | Behavior | Gameplay role | Proposed score |
|---|---|---|---:|
| River patrol boat | Cruises or crosses a water lane | Basic target and moving collision | 100 |
| Helicopter | Hovers or traverses a scripted path | Timing and lane choice | 150 |
| Enemy fighter | Flies on a predictable crossing or attack path | Fast moving threat | 200 |
| Shore gun | Fires from a fixed bank position | Bank-side pressure | 125 |
| Cargo vessel / barge | Slow, large obstacle with optional weak point | Route obstruction | 175 |
| Ordinary bridge | Narrow span or guarded infrastructure | Optional target / navigation hazard | 300 |
| Final objective bridge | Large, distinct, multi-hit target | Required stage completion | 1,500 |
| Armed gunboat (0.9.0) | Always heads upriver (10% faster from 0.9.3, so it stays on screen longer), turret aims and fires up to three shells 1.2 s apart while on screen (0.9.4), 5% faster than shore-gun shells (0.9.2); five hits (0.9.1) | Mobile water-borne pressure, 4 to 7 per river | 250 |
| Final-bridge gunboat (0.10.0) | One per river, 110 px in front of the final bridge, sailing straight across from bank to bank, side on; two turrets take turns firing a shell every 1.2 s at the approaching plane (none from closer than 50 px); blocks shots at the bridge while in the way; flying into it costs a life and it sails on; eight hits | Guardian of the objective: sink it or time a pass round it | 1,000 |
| Bridge AA gun (0.9.0) | Two per wooden bridge, on the towers; flak fired down the river at the approaching plane, never point blank | Makes threading a bridge gap a fight | 150 |

**Power-ups (0.9.0; 0.16.0 counts):** five pods per river: two smart bombs, two shields and one spread shot (15 s of three-way fire). A shield stops one hit or lasts 30 s. A smart bomb (0.9.1) is kept until the player presses B, then deals five hits to every enemy on screen and clears all enemy fire; a plane carries at most two (0.16.0, shown as two bomb slots in the solo HUD's right panel and as `BOMB n` on each race strip, 0.15.1) and keeps them through a crash. Collected by flying into them; spread and shield are lost on a crash. From 0.9.1 every bridge, wooden or final, takes six hits. No ground targets on the banks: shore guns and bridge AA stay the only land-side shooters.

Enemy bullets should be visually distinct from terrain and the player's rounds. Give each enemy a short, recognizable attack tell. Initial implementation can use deterministic patterns rather than expensive or unpredictable AI. Reuse enemy types across all stages and vary placement, movement, colors, and surroundings.

**Final bridge rule:** The final bridge is a required target, visually larger than standard bridges. It should telegraph its approach through signage, a distinctive structure, and/or an on-screen **FINAL BRIDGE AHEAD** alert. Proposed durability: three cannon hits. The bridge collapses in an unmistakable multi-frame animation and stops blocking the objective. Mission completion triggers only after the final bridge's destroyed state is recorded. If the plane crosses the bridge's exit trigger with the bridge intact, the run fails as **OBJECTIVE MISSED**. This should be clearly explained to the player before the first run.

## 6. Fuel and Risk Management

Fuel constantly decreases while flying; consumption depends on speed. The meter is prominent in every game mode. Low fuel triggers a warning at 25% and a stronger warning at 10%.

**Proposed values:** Start at 100% fuel; at minimum throttle consume about 10 percentage points per minute, rising to about 20 at maximum. Tune so a player who ignores fuel opportunities is at meaningful risk on a full course, without requiring pixel-perfect refueling. *(Playtest change, 0.4.2: doubled to 24% per minute at minimum throttle and 48% at maximum, because the proposed rate carried no real risk; 0.4.3 raised the maximum a further 10% to 52.8%.)*

**Refueling design:** Friendly fuel gates or supply barges appear at carefully chosen, guaranteed-access positions. To refuel, pass through the illuminated water-side pickup corridor; a brief contact adds 35% fuel, capped at 100%. A visible pickup cue and audio confirmation communicate success. Shooting a supply point disables it for that run. The pickup is not a blocking physical obstacle. Start each seeded course with at least two realistically reachable fuel opportunities, separated so a conservative pilot can recover from one mistake.

Avoid forcing both players into an identical fuel result: each sees a separate instance of the supply point, even though they share its starting location.

## 7. Stage Structure and Variety

All stages are unlocked from the beginning. Each has approximately comparable route length and access to refueling, but different bends, channels, target compositions, and visual themes. **No stage is intended to be objectively harder merely because of its number.** Players may choose any individual stage or play them all in a championship.

Each stage comprises: a safe launch stretch; two or three scenic sections; several ordinary combat encounters; two or more fuel opportunities; one or two optional intermediate bridges; a marked final approach; and the final objective bridge. The complete route is defined by an authored stage configuration and a curated random seed. Branches may rejoin the main river before the final bridge.

### 7.1 Launch course set

| Stage | Visual character | Distinct flying decision | Signature features |
|---|---|---|---|
| **Green Valley Run** | Deep green forests, open meadows, wooden bridges | Balanced speed and accuracy | Broad bends, patrol boats, familiar landforms |
| **Redstone Gorge** | Ochre canyons, reddish stone, sparse foliage | When to accelerate on straights vs slow for sharp turns | Long straightaways, sudden canyon bends, gun positions |
| **Blackwater Marsh** | Dark wetlands, reeds, islands, muddy banks | Route choice and fuel detours | Split channels, islands, hidden patrol lanes |
| **Frostfall River** | Blue-white snow, pines, pale stone | Obstacle awareness in open water | Ice floes, winter bridges, scattered hazards |
| **Iron Harbor** | Industrial docks, cranes, concrete embankments | Accurate flying near structures | Cargo vessels, canals, piers, fortified bridge |
| **Ember Basin** (0.18.0) | Black basalt, grey ash, lava fields, teal water | Timing a pass by a hazard that comes and goes | Steam vents on a timer, cinder cones, basalt arch |
| **Emerald Delta** (0.19.0) | Jungle, palms, stilt villages, muddy brown water | Choosing a channel in wide, braided water | Big island splits, sandbars, rope bridges, timber trestle |
| **Cascade Pass** (0.20.0) | Alpine meadows, granite, pines and larches, clear water | Holding a line against a sideways current | Rapids, tight narrows, stone viaduct |

**Green Valley Run:** The recommended first-time course, not an easier or locked tutorial. The river alternates wide sections with gentle bends and one short narrow channel. Visual language should teach players how to recognize banks, fuel gates, bridges, and final-objective markings. Enemy mix: mostly patrol boats and helicopters.

**Redstone Gorge:** Wide, fast straights encourage higher speed, but turns around exposed rock faces demand throttle management. Dry terrain allows striking contrast with blue water. Enemy mix: shore guns and crossing aircraft; avoid making it a pure difficulty spike.

**Blackwater Marsh:** The river briefly divides around islands into navigable channels. Branches can offer different scoring opportunities while rejoining before the end. Keep fuel fairly accessible on both branches; no branch should create an unavoidable fuel failure. Enemy mix: small patrol boats, helicopters, and occasional hidden-position shore guns with adequate visual tells.

**Frostfall River:** Snow and ice make a distinctive visual course without unfairly obscuring hitboxes. Static ice floes and broken ice bridges add obstacles. Limit reflective effects; water, ice, snow, and bullets must be easily distinguishable. Enemy mix: conventional boats and aircraft using winter palette variants.

**Ember Basin (0.18.0):** A volcanic valley with the only warm, dark palette in the set, and especially striking at night. Steam vents in the river rest, glow as a warning, then blow a column of steam the plane can't fly through, so the pilot reads the timing rather than just the position. Lava stays on the land, away from the water, so bullets, boats and fuel pads stay readable. Enemy mix: patrol boats, helicopters, shore guns and jets, on the same challenge budget.

**Emerald Delta (0.19.0):** The widest, most open river and the first with water that isn't blue. The river braids round big islands, with fuel in both channels, and low sandbars along the open water make the pilot pick a line rather than fly the middle. Enemy mix: patrol boats and helicopters, with bunkers hidden in the jungle.

**Cascade Pass (0.20.0):** The narrowest river. White-water rapids push the plane sideways, left and right in turn, so the pilot has to lean against the current. Rapids only sit on fairly straight water, where the plane can always beat the push at top speed. Enemy mix: patrol boats, helicopters and jets, with a few granite bunkers.

**Iron Harbor:** Industrial scenery, dock structures, piers, and larger ships create frequent changes in visual rhythm. Movable obstacles should be telegraphed. The objective is a heavy steel span near an industrial complex. Enemy mix: barges, shore guns, fighters, and patrol boats, balanced to the same overall challenge budget as the other courses.

### 7.2 Course construction rules

- **Curated fixed seeds:** Assign and preserve a named seed for each release course; store it in stage data and never silently change it after high scores are established.
- **Safe launch:** Provide at least 10 seconds of low-pressure movement at medium speed for orientation.
- **Navigability:** Validate every route at min, medium, and max speed against lateral steering capacity, visible warning distance, and collision envelope.
- **Comparable runs:** Aim for about 36,000 world pixels of longitudinal distance per stage, adjusted in playtesting for approximately 6 minutes at medium throttle.
- **Spawn budget:** Balance target opportunities by expected points and danger, not just enemy count. Exact enemies need not match from stage to stage.
- **Fuel placement:** Place reliable refueling points before high-risk stretches, not exclusively behind narrow or optional branches.
- **Final approach:** The last 10–20 seconds should clearly signal the objective, and the bridge must be reasonably destroyable at all speeds by a skilled pilot.
- **Player readability:** River silhouette, bridges, enemy bullets, and fuel objects remain readable against each stage's palette.

## 8. Play Modes

### 8.1 Solo Flight

Choose a course and fly for a high score, or simply finish it. Display score, time, fuel, lives, and bridge objective. At completion, record best valid time, best score, and completion count independently for each course.

### 8.2 Time Trial

Prioritize completion time. The course seed and enemy starting placements are fixed. Score remains visible but does not change the time ranking. Record actual elapsed play time plus prescribed crash penalties. Pausing freezes the single-player timer. Invalid or failed runs cannot set a best time.

### 8.3 Two-Player River Race

Two local players fly the same named stage at the same time. The screen is split into **two independent views**. Each pilot has their own forward progress, fuel, lives, enemies, pickups, bullets, score, and clock. They begin from identical conditions with a synchronized countdown. Neither player can shoot or physically collide with the other. Destruction in one instance does not affect the other.

The same precomputed course geometry and initial enemy/pickup specifications are used for both instances, but runtime enemy behavior evolves independently based on what each pilot does. This provides equal starting opportunities without requiring artificially identical outcomes when pilots fly at different speeds.

The first valid bridge destruction determines the **Fastest Pilot** award. Once both players finish or fail, the higher final score earns **Top Ace**. A player who fails cannot win Fastest Pilot; Top Ace may be awarded even if a player fails, but results should visibly show completion status. Failed players should not be able to farm score endlessly after a loss.

After one competitor finishes, allow the other to complete rather than immediately cutting the session short. Offer an optional configurable grace window only after playtesting; the default is to allow normal course completion.

### 8.4 Five-Course Championship

Both players select the championship. The five named courses are played in a fixed or selected order; championship rules must not depend on stage-number difficulty. **Proposed points:** 3 championship points for fastest valid finish, 2 for highest stage score, and 1 for completing the objective, per course, per player. Ties split or both receive the relevant award; define exact tie resolution in code. Display a standings table after each round. The highest championship total wins after five courses; if tied, compare total completed-course times, then total scores.

Solo championship uses a personal cumulative score and completion record rather than competitive standings. Championship support can follow the single-course modes in implementation order.

## 9. Scoring, Timing, and Records

Score increases when enemies and optional targets are destroyed. Successful final-bridge destruction grants its target score plus a separate completion bonus. **Proposed completion bonus:** 1,000 points plus 100 per surviving life and 5 per percentage point of remaining fuel. **Leftover bonus (0.15.0):** clearing the river also pays for unused chaff (a full load is worth 400 on every level: 50 each on Easy, 100 on Normal, 200 on Hard) and 250 per unused smart bomb (at most two carried, so up to 500). Crash score penalty: 500 points, never below zero. Avoid a global speed multiplier in the initial build so the relationship between fast and careful flying emerges naturally.

**Timing:** Start on the GO signal; record elapsed simulation time for active flight plus explicit crash penalties. Finish time is committed on the frame the required bridge destruction is confirmed. The timer may be shown to hundredths of a second, but records use internally stored millisecond values. When paused, active-flight time does not advance. When a player dies and is respawning, the penalty compensates for the interruption; avoid accidentally granting free time.

**Record categories per stage:** fastest completion, highest completed-run score, highest any-run score (optional), fewest lives lost, and most enemy kills. Store a stage seed/version alongside each score so an updated level cannot be compared as if identical.

**Anti-exploit rules:** Repeatedly respawning cannot recreate destroyed enemies for extra points without imposing significant time/score costs. Prefer persistent destroyed-target IDs within a run; checkpoints rewind player position, not scoring history. Refueling pickups used once stay used after death unless deliberately resetting the whole attempt. No unbounded enemy spawning for point farming.

## 10. Two-Player Split-Screen Presentation

Target a 16:9 display with a **640 x 360 logical presentation canvas**. In two-player mode, allocate a **320 x 256 gameplay viewport to each player**, side by side, and reserve the remaining 104 pixels of vertical space for concise HUD and status elements. This maps neatly to a 1280 x 720 HDMI display at 2x integer scale. Other resolutions should scale by the largest whole-number factor that fits, with intentional letterboxing rather than blurred fractional scaling.

In solo play, preserve a 320 x 256 gameplay viewport and use the remaining logical canvas area for a period-style score panel, minimap, stage name, and larger instruments, or offer a separately designed widescreen layout after testing. **Do not accidentally give solo or one multiplayer pilot an unfairly larger forward-visible distance** on leaderboard modes without explicitly separating records by mode/layout.

| Display element | Solo | Split-screen |
|---|---|---|
| World viewport | One 320 x 256 view, composed in the 640 x 360 canvas | Two separate 320 x 256 views |
| Camera | Follows solo player's progress and throttle anchor | Each camera follows its own pilot |
| HUD | Score, fuel, lives, timer, objective | Per-player compact HUD; visible P1/P2 identifiers |
| Progress | Distance-to-final-bridge bar | Dual progress comparison bar |
| Target hardware test | 1280 x 720 HDMI first | 1280 x 720 HDMI first |

For implementation, Godot's `SubViewport`/`SubViewportContainer` approach is suitable for the independent split views. Do not assume two viewports automatically provide independent game state: each needs its own `RunState` and enemy simulation. Avoid processing world objects twice from the same scene tree. Profile both scenes running together on Pi 500 hardware.

## 11. Controls and Accessibility

**Recommended:** One USB gamepad per player. Input actions are separate for P1 and P2, with per-device assignment. Keyboard-only solo play is required; two players on one keyboard is optional because of key ghosting and ergonomics.

| Action | Keyboard P1 default | Controller default |
|---|---|---|
| Move left / right | Left / Right arrows | Left stick or D-pad |
| Throttle up / down | Up / Down arrows | Right trigger / left trigger, or mapped buttons |
| Fire | Space | South face button (A / Cross equivalent) |
| Pause | Escape | Start / Menu |
| Confirm / back | Enter / Escape | South / East face buttons |

Controllers may lack analog triggers or expose them differently on Linux. Provide button alternatives and an input-remapping menu. Persist assignments locally. Include a configurable dead zone, optional autofire (default on when holding Fire), separate music/effects volumes, and a high-contrast projectile palette option. Avoid color as the only indicator of player identity or fuel criticality; supplement with icons, labels, or sounds.

## 12. Art Direction and Asset Pipeline

The look is **original 1991–1994 Amiga AGA-inspired arcade pixel art**, not a reproduction of *River Raid* assets or a direct copy of any existing game. Pixels should remain crisp. The goal is scenic richness with gameplay clarity, especially when each player has only 320 pixels of horizontal view space.

**Palette rule:** Author a shared master palette with **at most 256 colors visible per rendered frame**, including terrain, sprites, explosions, and UI. Stage-specific sub-palettes can use different subsets of that master palette. Since Godot on Pi is not actual AGA hardware, the constraint is an artistic design rule enforced by the asset pipeline; no actual Amiga chipset emulation is required.

**Pixel-art production:** Generate concepts if useful, but hand-refine and quantize final sprites. Use indexed-color PNG where practical, keep alpha clean, disable texture filtering, avoid anti-aliased lines and gradients, and render via nearest-neighbor integer scaling. Artwork should be checked at native 1x and at a 2x integer scale.

### 12.1 Proposed asset specifications

| Asset | Native size / guidance |
|---|---|
| Terrain tiles | 16 x 16 px building blocks, composed into broader coastlines |
| Shoreline transitions | 16 x 16 / 32 x 32 px modular edge/corner sets |
| Player aircraft | Approximately 24 x 32 px silhouette plus 2–4 bank frames |
| Basic enemies | 16 x 16 to 32 x 32 px sprites |
| Bridges | Multi-tile compositions spanning the water; destructible layers |
| Explosions | 6–10 frames, sized by target class |
| Interface icons | 8 x 8, 12 x 12, or 16 x 16 as needed |
| Fonts | Readable bitmap font for small HUD; larger display font for menus |
| Background water | Tiled frames with restrained 2–4 frame animation |

**Readability hierarchy:** Player aircraft > hostile bullets > hazards/solid banks > enemy craft > optional decorations. Do not over-detail water and plants to the point that bullets become hard to see.

### 12.2 Minimum vertical-slice art list

Player plane (straight/left/right/damaged), standard boat, helicopter, one projectile style per side, one bridge intact/damaged/destroyed, fuel gate, grass, forest, dirt, water, five shoreline tile variants, tree, rock, simple water animation, two explosion sizes, score numbers, fuel meter, and menu UI. Develop this set for Green Valley before building five full art environments.

### 12.3 Audio

Original music inspired by chip-era and early tracker arrangements, without copying specific melodies. Distinct engine pitches for throttle bands, crisp cannon shots, restrained impact effects, fuel pickup, warning tones, bridge-collapse sting, and a short victory cue. 0.10.0 sound polish: each power-up has its own pickup sound (spread shot, shield, smart bomb), the smart bomb has its own long blast, gunboats fire with a sharper deck-gun bark than the shore guns' boom, low fuel sounds a two-note cockpit chime (urgent pips when critical, separate from the menu's warning beep), and a damage warning siren sounds when the shield is knocked out and when the player comes back on the last plane. Stereo audio is optional; the game must remain fully understandable in mono. Ship optional music volume at a comfortable default, with independent sound effects control.

## 13. Menus, Feedback, and Results

**Title screen:** Game logo, animated river backdrop, Solo Flight, Time Trial, Two-Player River Race, Championship, Options, Quit. It should look like a polished Amiga-era title screen while staying responsive to controller input.

**Stage selection:** Five simultaneously available course cards, each with a small preview, landscape descriptor, course length, current solo record, and clear selection state. Never show a padlock on stages. Difficulty icons are intentionally omitted.

**In-flight feedback:** P1/P2 names, score, elapsed time, lives, fuel, and a compact progress-to-bridge bar. Low-fuel warning flashes and emits a restrained sound. Near the end, an objective alert distinguishes the final bridge from optional ones.

**Results:** Course name, status (COMPLETE / OBJECTIVE MISSED / OUT OF LIVES), final time including penalties, score, enemies destroyed, shots fired / hit percentage, fuel left, lives lost, best-time/best-score indicators, and Retry / Stage Select / Next Championship Round. In multiplayer, show Fastest Pilot and Top Ace awards separately.

## 14. Technical Design for Godot and Raspberry Pi 500

### 14.1 Baseline stack

- Godot 4.x stable release pinned in the repository at implementation start; GDScript for gameplay.
- Raspberry Pi OS 64-bit on Raspberry Pi 500; Linux ARM64 executable and required assets.
- Start with Godot's Compatibility renderer for a lightweight 2D pipeline; validate the chosen renderer and drivers on the actual Pi 500.
- Physics/rendering aim: 60 FPS at 1280 x 720 output, including two viewports. This is a **performance target**, not a promised benchmark.
- Keep gameplay deterministic enough to reproduce a seeded course and diagnose desynchronization; avoid frame-rate-dependent motion.

The Pi 500 uses an ARM-based architecture and 8 GB memory. Godot provides Linux ARM64 support, but deployment and renderer behavior still need to be tested on the actual device and operating-system image used for release.

### 14.2 Suggested scene architecture

```text
Main.tscn
  GameServices (autoloads: Settings, SaveData, AudioBus, CourseRegistry)
  MenuRoot
  RunCoordinator
    RunStateP1 / PlayerWorldP1 / CameraP1
    RunStateP2 / PlayerWorldP2 / CameraP2   [two-player only]
    SharedCourseDefinition                 [immutable data]
  SplitScreenUI
    PlayerViewport1
    PlayerViewport2                         [two-player only]
    HUDRoot
```

**Key modules:**

| Module | Responsibility |
|---|---|
| `CourseDefinition` | Immutable stage seed, biome style, river geometry, encounter specifications, final bridge metadata |
| `CourseGenerator` | Seeded construction and geometric validation; run once before gameplay |
| `RunState` | One player's progress, score, lives, fuel, targets, checkpoint, elapsed time, and status |
| `FlightController` | Input, throttle, steering, forward travel, bank collision |
| `RunWorld` | Instance-specific enemies, bullets, pickups, and destruction states |
| `CameraRig` | Maps forward progress and throttle to camera position / anchor |
| `WeaponSystem` | Player fire cadence, bullet collision, damage |
| `BridgeObjective` | Multi-hit final bridge, destroyed event, completion trigger |
| `RaceCoordinator` | Common countdown, course assignment, result comparison, championship standings |
| `HUDController` | Per-player instruments and alerts, responsive solo/split presentation |
| `SaveData` | Settings, achievements, scores, course hashes, migration/versioning |

Each player world may reference a common immutable course definition but must have separately instantiated mutable nodes. Stage content should be data-driven: new biomes and river layouts should not require rewriting player controls or enemy classes.

### 14.3 Core data shapes (illustrative)

```text
CourseDefinition:
  id, display_name, version, seed, biome_id, nominal_length_px
  river_segments[], navigation_branches[], static_objects[]
  encounter_spawns[], fuel_spawns[], checkpoint_positions[]
  final_bridge_id, final_bridge_progress_px

RunState:
  player_id, course_id, course_version, run_seed
  world_progress_px, lateral_position_px, throttle_0_to_1
  fuel_percent, remaining_lives, elapsed_ms, time_penalty_ms
  score, destroyed_target_ids, used_pickup_ids, checkpoint_id
  shots_fired, shots_hit, enemies_destroyed, final_bridge_destroyed
  status: READY | ACTIVE | RESPAWNING | COMPLETE | FAILED
```

Course generation should use a local seeded RNG, not a shared global generator whose call order changes when a second player joins. Export a course hash or version identifier; both players' instances must report the same hash. Runtime enemy behavior can depend on local player actions, but enemy initial spawns must come from that fixed definition.

### 14.4 Performance and data practices

Generate and cache the course geometry in segments. Only render and update nearby chunks and active enemies; use pooling for projectiles and explosions. Avoid thousands of full `Node2D` objects where a tile map or batched draw is enough. Control all movement with `delta` or fixed-timestep physics, not with assumed frame times. Keep animation textures compact and avoid runtime heavy image filtering/shaders.

Maintain separate debug overlays for collision envelopes, camera anchor, world progression, spawn triggers, course seed, and per-viewport performance. On the Pi 500, test controller hotplugging, HDMI output, pause/resume, device sleep/quit behavior, save permissions, and 60-FPS stability with two players.

## 15. Course Generation and Fairness

The geometry is not purely random noise. Build courses from controllable **segments**: wide straight, broad meander, S-curve, constricted bend, island branch, bridge approach, dock/canal, and final approach. Each biome defines allowed segment types and frequencies. Authors curate seeds, run validation, then lock approved layouts as release courses.

**Validation checklist:**

- Guaranteed navigable path from launch to final bridge.
- River width, curvature, and obstacle placement remain reachable at minimum speed; aggressive speed may require skilled anticipation but not impossible steering.
- No fuel pickup is mandatory behind a branch that is invisible or impossible to enter.
- Enemy spawn locations are deterministic from the stage definition.
- No spawned enemy is placed directly overlapping the player's protected spawn/collision envelope.
- Final bridge is reachable, detectable, and damageable before the exit trigger.
- Two independently generated instances with the same seed produce the same static course hash.
- A revised seed or balance layout increments course version and separates leaderboard records.

For ordinary courses, prioritize **authored seeds with procedural assembly**, not endlessly randomized maps. A later Endless River mode can generate new chunks continuously once seeded content is proven stable.

## 16. Difficulty, Balance, and Playtesting

**Difficulty levels (0.10.0):** chosen with the controller on the course select screen (left/right) and when starting a championship; remembered between games. **Normal** is the game as balanced up to 0.9.4. **Easy:** 15% fewer enemies (each type scaled on its own: patrol boats, helicopters, jets, shore guns, barges, gunboats) and 10% less fuel burned. **Hard:** 15% more enemies, placed with the random layout's fairness rules, and every enemy shot (missiles, gunboat and shore-gun shells, flak) flies 20% faster. Floes, piers, fuel pads, power-ups, bridges and their AA guns and the final-bridge gunboat are the same on every level. **0.25.0:** Easy has 15% fewer of every enemy type, the 5 crossing jets included (4). Hard has 15% more of the shooting enemies only (gunboats, helicopters, diving jets, shore guns); boats, barges and crossing jets stay as on Normal, and on crowded rivers the extra shooters may sit closer together. Bridge AA guns and the final-bridge gunboat are the same on every level; gunships are one per wooden bridge on Easy and Normal and, from 0.26.0, two on Hard, the first 0.3 nm further down the river than the second. Personal bests and high-score tables are kept per level; scores from before 0.10.0 count as Normal. The rivers themselves still have no difficulty ratings.

Variation should not accidentally create a hidden difficulty ladder. Balance each stage around a comparable expected success rate among first-time, intermediate, and skilled pilots. Adjust enemy density, bend severity, optional scoring routes, and refueling access jointly. Faster completion should usually require accepting real steering and combat risk, but maximum throttle should be viable for experts.

**Initial balance targets (proposed, to validate):**

| Metric | Target |
|---|---|
| Average medium-speed completion time | Around 6 minutes |
| High-speed ideal clean completion | Around 4 minutes |
| Minimum-speed clean completion | Around 9 minutes |
| First-play completion likelihood | Similar across all five stages |
| Tutorial overhead | Under 60 seconds before meaningful play |
| Final bridge readability | Identifiable by an unfamiliar player before crossing |
| Multiplayer average frame rate on Pi 500 | 60 FPS target, measured on device |
| Single-player average frame rate on Pi 500 | 60 FPS target, measured on device |

Playtest questions: Can players explain the speed tradeoff without prompting? Do they understand that the final bridge must be destroyed? Does steering feel precise at max throttle? Do the two-player viewports remain readable from a couch? Does each biome feel different without one becoming the clearly inferior choice? Are fuel pickups visible but not trivial? Is a failed run disappointing in a fair way rather than mysterious?

## 17. Development Roadmap and Milestones

### Milestone 0: Technical spike

Boot a blank Godot 4 project on the Pi 500, confirm the selected renderer, verify Linux ARM64 packaging, test one and two USB controllers, and measure a simple 2D scrolling scene. **Exit:** A stable application starts and exits correctly on target hardware; both gamepads register independently.

### Milestone 1: Flight prototype

Implement a gray-box water corridor, left/right steering, continuous forward speed, camera-anchor throttle mechanic, bank collisions, and a debug HUD. **Exit:** Speed changes both scrolling and aircraft screen position; motion is frame-rate independent and controllable at both extremes.

### Milestone 2: One complete course

Build Green Valley Run as a deterministic authored seed with enemies, bullets, fuel, checkpoints, score, and a final bridge. Add result and retry screens. **Exit:** One course is winnable, fail states work, and best times/scores persist locally.

### Milestone 3: Two-player foundation

Add duplicated run worlds, independent viewports, two controller bindings, synchronized countdown, and Fastest Pilot / Top Ace awards. **Exit:** Both players can compete simultaneously at different speeds without affecting one another's course or breaking the frame-rate target in initial testing.

### Milestone 4: Art and audio vertical slice

Replace placeholders with original AGA-inspired Green Valley tiles, plane and enemies, HUD, music, and effects. Validate palette discipline and pixel scaling. **Exit:** A visually representative, polished sample can be evaluated on the Pi 500.

### Milestone 5: Full course set

Implement Redstone Gorge, Blackwater Marsh, Frostfall River, and Iron Harbor through data-driven biome packs and approved seeds. **Exit:** Five distinct, complete, selectable courses with similar challenge budgets.

### Milestone 6: Championship and release polish

Add championship scoring, save migration, controls/remapping, accessibility settings, comprehensive audio, crash recovery, high-score UI, and Linux ARM64 release packaging. **Exit:** All acceptance tests pass on target hardware and clean-install instructions work.

## 18. Acceptance Criteria / Definition of Done

A release candidate is complete only if:

1. A brand-new player can navigate the menu and start a course with keyboard or gamepad.
2. The plane moves continuously at minimum throttle, appears near the bottom, and advances faster / appears higher at maximum throttle.
3. Steering is responsive and collision behavior matches the visible riverbanks and solid hazards.
4. Enemy kills, score increments, fuel collection, warnings, deaths, respawns, and penalties behave consistently.
5. Every selected stage is available immediately and has a different terrain identity.
6. Each course has one unmistakable final bridge; destroying it completes the run, and missing it fails the run.
7. Best times and scores persist after quitting and relaunching the application.
8. Local two-player mode supports simultaneous, independently scrolling gameplay with separately tracked mutable state.
9. The same stage produces identical initial geometry, pickups, and enemy placements for both players.
10. One player's actions cannot destroy targets, consume fuel, or modify terrain in the other player's run.
11. Multiplayer results identify both the fastest valid completion and the higher score accurately.
12. Championship standings and ties are deterministic and explainable.
13. Display scaling is crisp, controls are remappable or clearly documented, and the HUD remains legible at 1280 x 720.
14. Performance, controller input, saves, and exit behavior are tested on actual Raspberry Pi 500 hardware.
15. All shipping artwork, music, sound effects, and font licenses are documented and appropriate for distribution.

## 19. Major Risks and Mitigations

| Risk | Mitigation |
|---|---|
| Pixel art looks inconsistent or AI-generated | Lock a palette, make a vertical-slice art bible, hand-review sprites at 1x |
| Fast throttle produces unavoidable crashes | Geometry validator, clear warnings, collision insets, stage playtests |
| Split-screen makes objects hard to see | 320 x 256 dedicated views, larger HUD, test from normal viewing distance |
| Procedural fairness drifts | Immutable seeded course data, hashes, automated comparison tests |
| Player crashes permit score exploits | Persist destroyed targets and consumed pickups; apply time/score costs |
| Godot version or ARM64 graphics problems | Pin engine version; run early Pi 500 technical spike, use compatibility renderer first |
| Five full art biomes inflate scope | Finish one vertical slice, then build reusable systems and palette subsets |
| Existing title conflicts at release | Conduct title, marketplace, and trademark clearance before public distribution |

## 20. Open Decisions and Change Log

### 20.1 Open decisions for prototyping

- Final exact throttle range, lateral steering rate, and camera-anchor curve.
- Whether hitting an enemy projectile costs a life immediately or drains an optional shield meter (baseline: one-hit life loss).
- Whether solo flight uses a central narrow viewport with decorative panels or a wider gameplay viewport with separate record categories.
- Whether passing the intact final bridge fails immediately or after a short exit zone (baseline: exit trigger failure).
- Number and positions of fuel opportunities and ordinary bridges per stage.
- Whether a championship race allows a stage retry between rounds (baseline: no retries inside championship).
- Whether optional branches provide equal maximum score or deliberately different risk/reward.
- Final sound/music direction and whether to include an introductory flight tutorial overlay.

### 20.2 Confirmed decisions versus working assumptions

**Confirmed by the game concept:** River combat and upstream flying, throttle-linked vertical aircraft placement, varied selectable river stages, objective bridge destruction, local two-player competition with score and completion-time comparisons, Pi 500 target, 256-color AGA-inspired pixel art, and the title *A Bridge Too Far: River Assault*.

**Working assumptions, not yet approved as final:** Five launch courses, specific stage names, three lives, one-hit collisions, numeric speeds, penalties, score values, fuel gate behavior, 320 x 256 views, 640 x 360 presentation canvas, championship point values, and the exact Godot scene structure. Change these after early playtesting without changing the core concept.

### 20.3 Change log

| Version | Date | Description |
|---|---|---|
| 1.0 | 2026-11-18 | Initial development-ready design based on concept discussion; detailed solo, split-screen, stage, scoring, art, and Pi 500 implementation plans |
| 1.1 | 2026-11-21 | Milestone 5 as built (game 0.5.0): biome packs in `data/biomes/`; islands (big splits in Blackwater Marsh, occasional small ones elsewhere) as solid land with a fuel pad in every channel of a split; fighters announced by an edge chevron before they appear; shore guns sit on bunkers at the water's edge so the forward cannon can reach them; barges take three hits or one on the wheelhouse; challenge budget defined as danger points (boat 1, helicopter/fighter/gun 2, barge 1.5, floe 0.25, pier 0.3) matched to Green Valley within 5% |
| 1.3 | 2026-11-22 | Game 0.9.0: power-up pods (spread shot, shield, smart bomb), armed gunboats, AA guns on the wooden bridges and an attract mode (title idle 20 s, demo flight 40 s, high-score tables 5 s each); still no bank-side ground targets |
| 1.4 | 2026-11-23 | Game 0.9.1: smart bomb kept and set off with B (five hits on everything on screen); gunboats five hits, always heading upriver, three shells 1.3 s apart; every bridge six hits |
| 1.5 | 2026-11-25 | Game 0.16.0: five power-up pods per river (two smart bombs, two shields, one spread shot), at most two smart bombs carried; HUD airspeed in knots and distances in nautical miles (1 NM = 1,500 px) |
| 1.2 | 2026-11-22 | Milestone 6 as built (game 0.7.0 to 0.8.0): arcade top-ten table per river with three initials (solo, both race pilots, championship rounds; one table per river despite random layouts, since river and enemy counts are fixed); championship points 3/2/1 with full awards on ties and tie-breaks points, rivers completed, total completed time, total score, then shared; championship total-score table; Options with keyboard and pad remapping, dead zone, autofire, high-contrast shots, reduce flashing; crash-safe saves with backups and format migration; Linux release packages with install.sh |

## Appendix A. Suggested Repository Layout

```text
bridge-too-far-river-assault/
  README.md
  LICENSE
  project.godot
  docs/
    GAME_DESIGN_DOCUMENT.md
    ART_STYLE_GUIDE.md
    BUILD_PI500.md
    CHANGELOG.md
  scenes/
    main.tscn
    menus/
    player/
    world/
    enemies/
    objectives/
    ui/
  scripts/
    gameplay/
    generation/
    services/
    ui/
  data/
    courses/
    enemies/
    balance/
  assets/
    palettes/
    sprites/
    tilesets/
    fonts/
    audio/
  tests/
    course_generation/
    scoring/
    multiplayer/
  exports/
    README.md
```

Store gameplay values in structured resources rather than scattered magic numbers. The Markdown GDD belongs at `docs/GAME_DESIGN_DOCUMENT.md`; its DOCX counterpart is useful for offline review or sharing, while the Markdown should be the source of truth in GitHub.

## Appendix B. First Prototype Task List

- [ ] Create a Godot 4.x project, pin version, and document Pi 500 setup.
- [ ] Define input actions for keyboard and at least two gamepads.
- [ ] Implement `FlightController` with steering, throttle, continuous progress, and camera anchor.
- [ ] Build a simple curved river collision test scene with debug shore boundaries.
- [ ] Add aircraft cannon, projectile pooling, and one patrol-boat enemy.
- [ ] Implement fuel drain and one friendly fuel gate.
- [ ] Add scoring, three lives, checkpoint recovery, and elapsed time.
- [ ] Build one final bridge with three hit points and a clear success/failure trigger.
- [ ] Implement a complete Green Valley run plus results and restart.
- [ ] Duplicate mutable worlds for two players using the same seeded course definition.
- [ ] Render two independent 320 x 256 world views and a shared race HUD.
- [ ] Test and profile at 1280 x 720 on the Pi 500.
- [ ] Replace gray-box art with a consistent palette-based vertical-slice asset set.

## Appendix C. Technical Reference Links

These links support engine and hardware planning; they do not guarantee performance on a specific Raspberry Pi installation.

- Godot, **Exporting for Linux**: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_linux.html
- Godot, **Using Viewports**: https://docs.godotengine.org/en/stable/tutorials/rendering/viewports.html
- Godot, **Multiple resolutions**: https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html
- Godot, **Overview of renderers**: https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- Raspberry Pi, **Raspberry Pi 500 product page**: https://www.raspberrypi.com/products/raspberry-pi-500/
- Raspberry Pi, **Keyboard computers documentation**: https://www.raspberrypi.com/documentation/computers/keyboard-computers.html

**Production note:** The working title should be checked for marketplace and trademark conflicts before public release; the phrase *A Bridge Too Far* is widely used in other media. No legal clearance is claimed here. This project should use entirely original game assets, code, and audio, notwithstanding its inspiration from earlier arcade titles.
