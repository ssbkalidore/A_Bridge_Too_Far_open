#!/usr/bin/env python3
"""Generate all game audio (original music and sound effects).

Everything is synthesised from scratch here: no outside samples, no copied
melodies. The music is in the style of an Amiga 500/1200 MOD: the script
first builds its own instrument samples (chorused synth-brass lead, flute,
slap bass, string ensemble, chip arpeggio and a drum kit), then a small
tracker plays them on eight channels (lead, lead echo, bass, strings,
arpeggio, kick, snare, cymbals) in 16th-note rows, repitching each sample
the way Paula does, panned in stereo with a little room reverb.

0.17.0: the game's music is now original tracks (assets/music/*.ogg). The
old MOD-style themes below are kept for reference but are no longer
written; pass --old-music to write them again.

Output: assets/audio/<name>.pcm, raw signed 16-bit little-endian at
22050 Hz (effects mono, music interleaved stereo), read by
scripts/services/sound.gd. (0.4.0 used 8-bit samples, the
Amiga's own format, but their hiss read as static on real speakers.)

Usage: python3 tools/make_audio.py      (needs numpy; same output every run)
       python3 tools/make_audio.py --m6 (only the Milestone 6 sounds)
       python3 tools/make_audio.py --m7 (only the 0.9.0 sounds)
       python3 tools/make_audio.py --m8 (only the 0.10.0 sounds)
       python3 tools/make_audio.py --m9 (only the 0.11.0 sounds)
"""
import sys
from pathlib import Path

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
OLD_MUSIC = "--old-music" in sys.argv
RNG = np.random.default_rng(1994)

NOTE_INDEX = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def midi(name):
    """'F#5' -> MIDI note number."""
    return NOTE_INDEX[name[:-1]] + 12 * (int(name[-1]) + 1)


def hz(n):
    return 440.0 * 2 ** ((n - 69) / 12.0)


def t_axis(seconds):
    return np.arange(int(seconds * RATE)) / RATE


# ------------------------------------------------------------ oscillators

def phase_of(freq, n):
    """Phase (in cycles) for a constant or per-sample frequency."""
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    return np.cumsum(f) / RATE


def pulse(freq, n, duty=0.5):
    p = phase_of(freq, n) % 1.0
    return np.where(p < duty, 1.0, -1.0)


def saw(freq, n):
    p = phase_of(freq, n) % 1.0
    return 2.0 * p - 1.0


def tri(freq, n):
    p = phase_of(freq, n) % 1.0
    return 4.0 * np.abs(p - 0.5) - 1.0


def sine(freq, n):
    return np.sin(2 * np.pi * phase_of(freq, n))


def noise(n):
    return RNG.uniform(-1.0, 1.0, n)


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff may be a per-sample array."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * c / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def env(n, attack=0.002, decay=0.1, sustain=0.0, release=0.0, hold=None):
    """Simple ADSR envelope over n samples."""
    t = np.arange(n) / RATE
    e = np.ones(n)
    a = max(attack, 1e-4)
    e = np.minimum(e, t / a)
    after = np.clip(t - a, 0, None)
    e = np.where(t >= a, sustain + (1 - sustain) * np.exp(-after / max(decay, 1e-4)), e)
    if release > 0:
        tail = int(release * RATE)
        if tail < n:
            e[-tail:] *= np.linspace(1, 0, tail)
    return e


def expsweep(f0, f1, n):
    return f0 * (f1 / f0) ** (np.arange(n) / max(n - 1, 1))


def mix(dst, src, at=0):
    end = min(len(dst), at + len(src))
    if end > at:
        dst[at:end] += src[: end - at]


# ------------------------------------------------------------ output

def save(name, x, peak=0.92):
    x = np.asarray(x, dtype=float)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    # Short fades so no sample starts or stops with a click (not for the
    # engine loop, which must join up seamlessly).
    if name not in ("engine", "river", "title") and not name.startswith("music_") and len(x) > 64:
        ramp = np.linspace(0, 1, 32)
        if x.ndim == 2:
            ramp = ramp[:, None]
        x[:32] *= ramp
        x[-32:] *= ramp[::-1]
    q = np.clip(np.round(x * 32767.0), -32768, 32767).astype("<i2")
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"{name}.pcm").write_bytes(q.tobytes())
    print(f"  {name:16s} {len(q) / RATE:6.2f} s  {q.size * 2 // 1024:5d} KB  {'stereo' if q.ndim == 2 else 'mono'}")


# ------------------------------------------------------------ sound effects

def player_crash():
    """0.5.9: the player's plane blowing up, made to sound like a real
    explosion rather than an arcade zap. A hard broadband blast up front,
    a deep sub-bass boom that drops in pitch, a rolling low rumble whose
    brightness dies away over two seconds, two smaller secondary blasts
    (fuel tank, ammunition) and a spray of falling-debris crackle. A soft
    clip at the end packs it dense, so it sounds big at any volume."""
    r = np.random.default_rng(1959)  # own seed: leaves every other sound unchanged
    secs = 2.4
    n = int(secs * RATE)
    t = np.arange(n) / RATE
    x = np.zeros(n)

    def blast(m_secs, bright, level):
        m = int(m_secs * RATE)
        raw = r.uniform(-1.0, 1.0, m)
        crack = (lowpass(raw, bright) - lowpass(raw, 300)) * env(m, 0.0003, 0.025)
        punch = lowpass(r.uniform(-1.0, 1.0, m), 900) * env(m, 0.0008, 0.09)
        return level * (1.6 * crack + 1.4 * punch)

    # 1. The initial blast wave.
    mix(x, blast(0.35, 9000, 1.0), 0)
    # 2. Sub-bass boom: a sine dropping from 95 Hz to 28 Hz, with a slight
    #    second harmonic so it still reads on small speakers.
    sweep = expsweep(95, 28, n)
    boom_env = env(n, 0.003, 0.55)
    x += 1.5 * (sine(sweep, n) + 0.35 * sine(sweep * 2, n)) * boom_env
    # 3. Rolling rumble: noise through a low-pass that falls from 2.6 kHz to
    #    90 Hz, swelling slightly after the blast before dying away.
    rumble = lowpass(r.uniform(-1.0, 1.0, n), expsweep(2600, 90, n))
    rumble_env = env(n, 0.02, 0.9) * (1.0 + 0.35 * np.exp(-((t - 0.25) / 0.15) ** 2))
    x += 1.6 * rumble * rumble_env
    # 4. Secondary blasts.
    mix(x, blast(0.25, 5000, 0.55), int(0.32 * RATE))
    mix(x, blast(0.22, 4000, 0.38), int(0.71 * RATE))
    # 5. Debris: sparse sharp ticks fading out over the tail.
    ticks = (r.uniform(0, 1, n) > 0.993) * r.uniform(0.3, 1.0, n)
    debris = lowpass(ticks, 4500) - lowpass(ticks, 900)
    x += 3.0 * debris * env(n, 0.15, 0.6) * (t > 0.1)
    # Fade the last 0.3 s fully out, then soft-clip to pack the energy.
    x *= np.clip((secs - t) / 0.3, 0.0, 1.0)
    x /= np.max(np.abs(x))
    return np.tanh(2.2 * x) / np.tanh(2.2)


def sfx():
    out = {}
    # Player gun: a quick burst of five gunshot cracks (24 ms apart),
    # so every trigger pull sounds like a short machine-gun rattle rather
    # than a laser. Each crack is a sharp band-limited noise snap over a
    # short low thump, with a little variation so the five don't sound
    # identical. Five cracks start inside the 0.12 s fire interval.
    n = int(0.14 * RATE)
    burst = np.zeros(n)
    gun_rng = np.random.default_rng(1945)  # own seed: leaves every other sound unchanged
    for k, (gap, level, pitch) in enumerate(((0.000, 1.00, 1.00), (0.024, 0.88, 0.94), (0.048, 0.82, 1.05),
                                             (0.072, 0.78, 0.97), (0.096, 0.72, 1.03))):
        m = int(0.045 * RATE)
        raw = gun_rng.uniform(-1.0, 1.0, m)
        band = lowpass(raw, 5200 * pitch) - lowpass(raw, 700 * pitch)
        snap = band * env(m, 0.0004, 0.009)
        body = lowpass(gun_rng.uniform(-1.0, 1.0, m), 1400 * pitch) * env(m, 0.0008, 0.018)
        thump = sine(expsweep(170 * pitch, 60, m), m) * env(m, 0.0006, 0.014)
        mix(burst, level * (1.3 * snap + 0.6 * body + 0.7 * thump), int(gap * RATE))
    out["shot"] = burst
    noise(int(0.08 * RATE))  # keep the shared noise stream where it was

    # (0.5.1: the old laser-like "enemy_shot" is gone; helicopters and
    # fighters fire "missile" and shore guns "cannon", made in sfx_m5.)

    def boom(seconds, bright, low, seed_shift=0.0):
        n = int(seconds * RATE)
        cut = expsweep(bright, 150, n)
        body = lowpass(noise(n), cut) * env(n, 0.001, seconds * 0.35)
        thump = sine(expsweep(low * 2, low * 0.6, n), n) * env(n, 0.001, seconds * 0.25)
        crackle = lowpass(noise(n), 3500) * (RNG.uniform(0, 1, n) > 0.985) * env(n, 0.01, seconds * 0.4) * 2.5
        return body + 0.8 * thump + crackle

    out["explode"] = boom(0.5, 4500, 90)
    out["explode_big"] = boom(1.0, 3500, 60)
    boom(1.3, 3000, 50)  # the old crash: keeps the shared noise stream where it was
    out["crash"] = player_crash()

    n = int(0.09 * RATE)
    out["hit"] = pulse(320, n, 0.5) * env(n, 0.001, 0.02) + 0.6 * lowpass(noise(n), 2500) * env(n, 0.001, 0.03)

    n = int(0.7 * RATE)
    clang = sum(a * sine(f, n) * env(n, 0.001, d) for f, a, d in
                [(523, 1.0, 0.25), (1307, 0.6, 0.15), (2213, 0.4, 0.08), (787, 0.5, 0.2)])
    out["bridge_hit"] = clang + 0.6 * lowpass(noise(n), 5000) * env(n, 0.0005, 0.02) \
        + 0.6 * sine(expsweep(120, 60, n), n) * env(n, 0.001, 0.12)

    # Bridge collapse: rumble with a falling minor sting on top.
    n = int(2.6 * RATE)
    c = lowpass(noise(n), expsweep(2500, 120, n)) * env(n, 0.005, 1.0)
    c += 0.7 * sine(expsweep(70, 35, n), n) * env(n, 0.01, 1.2)
    for i, note in enumerate(["D6", "A5", "F5", "D5", "A4"]):
        m = int(0.32 * RATE)
        mix(c, 0.35 * pulse(hz(midi(note)), m, 0.25) * env(m, 0.002, 0.12), int(i * 0.12 * RATE))
    out["bridge_collapse"] = c

    def arp(notes, step, wave=pulse, duty=0.25, decay=0.05, tail=0.1):
        total = int((len(notes) * step + tail) * RATE)
        x = np.zeros(total)
        for i, note in enumerate(notes):
            m = int((step + tail) * RATE)
            tone = wave(hz(midi(note)), m, duty) if wave is pulse else wave(hz(midi(note)), m)
            mix(x, tone * env(m, 0.001, decay), int(i * step * RATE))
        return x

    out["fuel"] = arp(["C6", "E6", "G6", "C7", "E7"], 0.045)
    out["checkpoint"] = arp(["E6", "B6"], 0.09, tri, decay=0.18, tail=0.3)
    out["respawn"] = tri(expsweep(260, 1000, int(0.35 * RATE)), int(0.35 * RATE)) * env(int(0.35 * RATE), 0.01, 0.2)

    n = int(0.11 * RATE)
    out["warn"] = pulse(880, n, 0.5) * env(n, 0.002, 0.2, release=0.02)

    # Final bridge ahead: two-tone alarm, twice.
    a = np.zeros(int(0.8 * RATE))
    for i in range(4):
        m = int(0.18 * RATE)
        mix(a, pulse(660 if i % 2 == 0 else 880, m, 0.4) * env(m, 0.005, 0.5, release=0.02), int(i * 0.2 * RATE))
    out["alarm"] = a

    n = int(0.07 * RATE)
    out["tell"] = pulse(expsweep(1400, 2400, n), n, 0.5) * env(n, 0.002, 0.04)
    n = int(0.14 * RATE)
    out["count"] = pulse(523, n, 0.5) * env(n, 0.002, 0.08)
    n = int(0.45 * RATE)
    out["go"] = (pulse(1047, n, 0.5) + 0.6 * pulse(1319, n, 0.25) + 0.5 * pulse(1568, n, 0.25)) * env(n, 0.002, 0.18)
    n = int(0.03 * RATE)
    out["move"] = pulse(1600, n, 0.5) * env(n, 0.001, 0.012)
    out["select"] = arp(["E6", "A6"], 0.05, decay=0.06, tail=0.08)
    n = int(0.12 * RATE)
    out["back"] = pulse(expsweep(520, 300, n), n, 0.5) * env(n, 0.001, 0.05)

    # Engine drone: one second, every partial a whole number of Hz so the
    # loop is seamless. Pitch per throttle band is set in the game.
    n = RATE
    e = 0.6 * pulse(60, n, 0.32) + 0.35 * saw(120, n) + 0.15 * pulse(180, n, 0.5)
    chop = 0.75 + 0.25 * np.sin(2 * np.pi * 15 * t_axis(1.0)[:n])
    e = lowpass(e * chop, 1400) + 0.08 * lowpass(noise(n), 900)
    out["engine"] = e
    return out


# ------------------------------------------------------------ music

def fir_lp(x, cutoff, taps=63):
    """Windowed-sinc low-pass (fast, vectorised; for samples and mixes)."""
    k = np.arange(taps) - (taps - 1) / 2
    h = np.sinc(2 * cutoff / RATE * k) * np.hamming(taps)
    h /= h.sum()
    return np.convolve(x, h, mode="same")


def fir_hp(x, cutoff, taps=63):
    return x - fir_lp(x, cutoff, taps)


class Inst:
    """A tracker instrument: one sample recorded at `ref` (MIDI note),
    replayed at any pitch by stepping through it faster or slower, the way
    a MOD player does it on the Amiga's Paula chip. `loop` is where playback
    jumps back to if a long, high note runs off the end."""

    def __init__(self, data, ref, loop):
        self.data = np.asarray(data, dtype=float)
        self.ref = hz(ref)
        self.loop = int(loop * RATE)
        self.idx = np.arange(len(self.data), dtype=float)

    def play(self, freq, m):
        step = np.broadcast_to(np.asarray(freq, dtype=float), (m,)) / self.ref
        pos = np.concatenate([[0.0], np.cumsum(step[:-1])])
        end = len(self.data) - 2
        over = pos > end
        if over.any():
            span = end - self.loop
            pos[over] = self.loop + (pos[over] - self.loop) % span
        return np.interp(pos, self.idx, self.data)


_INST = {}


def instruments():
    """Build the sample set once (own seed, so the effects stay unchanged)."""
    if _INST:
        return _INST
    rng = np.random.default_rng(1200)
    cents = lambda c: 2 ** (c / 1200.0)

    # Synth brass lead: two detuned saws (chorus) over a hollow pulse.
    f = hz(60)
    n = int(12 * RATE)
    x = 0.42 * saw(f * cents(-7), n) + 0.42 * saw(f * cents(7), n) + 0.32 * pulse(f, n, 0.3)
    _INST["lead"] = Inst(fir_lp(x, 4200), 60, 2.0)

    # Soft flute lead: sine and triangle, a breath of noise, slow chorus.
    t = t_axis(12)
    x = sine(f * cents(-4), n) + 0.6 * sine(f * cents(5), n) + 0.25 * tri(2 * f, n)
    x += 0.05 * fir_lp(rng.uniform(-1, 1, n), 2500) * (1 + 0.5 * np.sin(2 * np.pi * 0.7 * t))
    _INST["soft"] = Inst(x, 60, 2.0)

    # Slap synth bass: saw + square with a snapping filter, plus a sub sine.
    f = hz(36)
    n = int(8 * RATE)
    t = t_axis(8)
    raw = saw(f, n) + 0.6 * pulse(f * cents(5), n, 0.5)
    bright, dark = fir_lp(raw, 2600), fir_lp(raw, 420)
    x = dark + (bright - dark) * np.exp(-t / 0.07) + 0.7 * sine(f, n)
    _INST["bass"] = Inst(x, 36, 1.0)

    # String ensemble pad: five detuned saws, darkened, with gentle tremolo.
    f = hz(48)
    n = int(12 * RATE)
    t = t_axis(12)
    x = sum(saw(f * cents(c), n) for c in (-13, -6, 0, 7, 12))
    x = fir_lp(x, 1900) * (1 + 0.08 * np.sin(2 * np.pi * 4.6 * t))
    _INST["pad"] = Inst(x, 48, 2.0)

    # Chip arpeggio: a thin pulse with slow pulse-width sweep.
    f = hz(60)
    n = int(8 * RATE)
    t = t_axis(8)
    duty = 0.18 + 0.12 * np.sin(2 * np.pi * 0.9 * t)
    x = np.where(phase_of(f, n) % 1.0 < duty, 1.0, -1.0)
    _INST["arp"] = Inst(fir_lp(x, 6000), 60, 1.0)

    # Drum kit samples (each hit replays the same sample, as on a MOD).
    m = int(0.32 * RATE)
    tm = np.arange(m) / RATE
    body = sine(expsweep(160, 44, m), m) * np.exp(-tm / 0.11)
    click = fir_lp(rng.uniform(-1, 1, m), 4000) * np.exp(-tm / 0.004)
    _INST["kick"] = np.tanh(1.6 * (body + 0.5 * click))
    m = int(0.3 * RATE)
    tm = np.arange(m) / RATE
    nz = rng.uniform(-1, 1, m)
    crack = fir_hp(fir_lp(nz, 7000), 900) * np.exp(-tm / 0.06)
    tone = (tri(185, m) + 0.5 * sine(330, m)) * np.exp(-tm / 0.035)
    room = fir_lp(rng.uniform(-1, 1, m), 3000) * np.exp(-tm / 0.12) * 0.25
    _INST["snare"] = 0.9 * crack + 0.6 * tone + room
    m = int(0.06 * RATE)
    tm = np.arange(m) / RATE
    _INST["hat"] = fir_hp(rng.uniform(-1, 1, m), 6500) * np.exp(-tm / 0.014)
    m = int(0.35 * RATE)
    tm = np.arange(m) / RATE
    _INST["ohat"] = fir_hp(rng.uniform(-1, 1, m), 6000) * np.exp(-tm / 0.09)
    m = int(1.8 * RATE)
    tm = np.arange(m) / RATE
    metal = sum(sine(fq, m) for fq in (3170, 4315, 5627, 6911)) * 0.15
    _INST["crash"] = (fir_hp(rng.uniform(-1, 1, m), 4500) + metal) * np.exp(-tm / 0.55)

    # ---- 0.5.7 per-river instrument kits (own seed: the set above stays put).
    rng = np.random.default_rng(1207)
    f = hz(60)
    n = int(12 * RATE)
    t = t_axis(12)
    # Redstone Gorge: overdriven power-chord guitar (root + fifth).
    x = saw(f * cents(-6), n) + saw(f * cents(6), n) + 0.7 * saw(f * 1.5, n)
    _INST["lead_guitar"] = Inst(fir_lp(np.tanh(2.6 * x), 3200), 60, 2.0)
    # Blackwater Marsh: nasal reed / sax-like pulse lead.
    x = pulse(f, n, 0.12) + 0.5 * pulse(f * 2 * cents(4), n, 0.3)
    _INST["lead_reed"] = Inst(fir_lp(fir_hp(x, 350), 3600), 60, 2.0)
    # Frostfall River: glassy bell lead (inharmonic partials) over a soft sine.
    x = (sine(f, n) * (0.5 + 0.5 * np.exp(-t / 1.2)) + 0.6 * sine(f * 2.76, n) * np.exp(-t / 0.5)
         + 0.35 * sine(f * 5.4, n) * np.exp(-t / 0.25) + 0.3 * sine(f * 2, n))
    _INST["lead_bell"] = Inst(x, 60, 3.0)
    # Iron Harbor: wide detuned "hoover" synth with an octave-down saw.
    x = sum(pulse(f * cents(c), n, 0.4) for c in (-22, -8, 8, 22)) * 0.5 + 0.8 * saw(f / 2, n)
    _INST["lead_hoover"] = Inst(fir_lp(x, 3800), 60, 2.0)

    f = hz(36)
    n = int(8 * RATE)
    t = t_axis(8)
    raw = saw(f, n)
    bright, dark = fir_lp(raw, 3800), fir_lp(raw, 700)
    _INST["bass_pick"] = Inst(dark + (bright - dark) * np.exp(-t / 0.04) + 0.4 * sine(f, n), 36, 1.0)
    raw = pulse(f, n, 0.5)
    bright, dark = fir_lp(raw, 3000), fir_lp(raw, 300)
    _INST["bass_funk"] = Inst(np.tanh(1.5 * (dark + (bright - dark) * np.exp(-t / 0.12))) + 0.5 * sine(f, n), 36, 1.0)
    _INST["bass_sub"] = Inst(sine(f, n) + 0.35 * tri(f * 2, n) + 0.15 * saw(f, n), 36, 1.0)
    _INST["bass_dist"] = Inst(fir_lp(np.tanh(3.5 * (saw(f, n) + 0.7 * pulse(f * cents(7), n, 0.5))), 1700), 36, 1.0)

    m = int(0.3 * RATE)
    tm = np.arange(m) / RATE
    body = sine(expsweep(190, 40, m), m) * np.exp(-tm / 0.09)
    click = fir_hp(rng.uniform(-1, 1, m), 2000) * np.exp(-tm / 0.003)
    _INST["kick_hard"] = np.tanh(2.6 * (body + 0.7 * click))
    m = int(0.25 * RATE)
    tm = np.arange(m) / RATE
    _INST["snare_tight"] = (fir_hp(rng.uniform(-1, 1, m), 2500) * np.exp(-tm / 0.035)
                            + 0.5 * tri(240, m) * np.exp(-tm / 0.02))
    m = int(0.35 * RATE)
    tm = np.arange(m) / RATE
    ring = sine(900, m) * sine(1370, m)
    _INST["snare_metal"] = (0.8 * fir_hp(rng.uniform(-1, 1, m), 1200) * np.exp(-tm / 0.07)
                            + 0.7 * ring * np.exp(-tm / 0.09) + 0.4 * tri(160, m) * np.exp(-tm / 0.03))
    m = int(0.3 * RATE)
    tm = np.arange(m) / RATE
    _INST["tom"] = sine(expsweep(190, 95, m), m) * np.exp(-tm / 0.12)
    m = int(0.05 * RATE)
    tm = np.arange(m) / RATE
    _INST["shaker"] = fir_hp(fir_lp(rng.uniform(-1, 1, m), 9000), 4000) * np.minimum(1, tm / 0.01) * np.exp(-tm / 0.015)
    return _INST


class Song:
    """Amiga MOD-style tracker: rows of 16th notes on eight channels
    (lead, its echo, bass, string pad, arpeggio, kick, snare, cymbals),
    each played from a sampled instrument and panned across the stereo
    field like an A500/A1200 tune, with a small room reverb on top."""

    TAIL = 2.5  # seconds of room for notes, echoes and reverb ringing past the last bar

    # Stereo position of each channel (0 left .. 1 right).
    PAN = {"lead": 0.36, "echo": 0.7, "bass": 0.5, "pad": 0.5, "arp": 0.72,
           "kick": 0.5, "snare": 0.44, "cym": 0.62}

    def __init__(self, bpm, bars, kit=None, echo=0.42, pad=0.55):
        # kit maps a role ("lead", "soft", "bass", "kick", "snare", "hat")
        # to an instrument, so each river gets its own band (0.5.7).
        self.kit = kit or {}
        self.echo_gain = echo
        self.pad_gain = pad
        self.row = 60.0 / bpm / 4.0
        self.bars = bars
        self.length = int(bars * 16 * self.row * RATE)
        self.n = self.length + int(self.TAIL * RATE)
        self.inst = instruments()
        self.lead = np.zeros(self.n)
        self.bass = np.zeros(self.n)
        self.arp = np.zeros(self.n)
        self.drums = np.zeros(self.n)   # snare channel (kept for older calls)
        self.kicks = np.zeros(self.n)
        self.cym = np.zeros(self.n)
        self.pads = np.zeros(self.n)
        self.chords = []                # (row, length, root, quality) of each arpeggio, for the pad
        self.manual_pad = False

    def at(self, row):
        return int(round(row * self.row * RATE))

    def note(self, voice, row, length, note, kind):
        m = int(length * self.row * RATE)
        if m <= 0:
            return
        f = hz(note)
        t = np.arange(m) / RATE
        if kind in ("lead", "soft"):
            # Tracker vibrato that fades in on held notes.
            depth = 0.007 if kind == "lead" else 0.005
            vib = 1 + depth * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - 0.14) * 5, 0, 1)
            x = self.inst[self.kit.get(kind, kind)].play(f * vib, m)
            if kind == "lead":
                x *= env(m, 0.005, 0.4, sustain=0.62, release=min(0.06, m / RATE / 3))
            else:
                x *= env(m, 0.03, 0.5, sustain=0.7, release=min(0.08, m / RATE / 3))
        elif kind == "bass":
            x = self.inst[self.kit.get("bass", "bass")].play(f, m) * env(m, 0.002, 0.16, sustain=0.55, release=min(0.025, m / RATE / 3))
        else:
            x = self.inst["soft"].play(f, m) * env(m, 0.02, 0.4, sustain=0.6, release=0.04)
        mix(voice, x, self.at(row))

    def chord_arp(self, row, length, root, quality, vol=0.5):
        """Tracker arpeggio (0xy effect): root, third, fifth every 1/50 s."""
        m = int(length * self.row * RATE)
        third = 3 if quality == "m" else 4
        steps = np.array([0, third, 7])
        tick = int(RATE / 50)
        idx = (np.arange(m) // tick) % 3
        f = hz(root) * 2 ** (steps[idx] / 12.0)
        x = self.inst["arp"].play(f, m) * env(m, 0.003, 0.3, sustain=0.35, release=0.02) * vol
        mix(self.arp, x, self.at(row))
        self.chords.append((row, length, root, quality))

    def pad(self, row, length, root, quality, vol=1.0):
        """Sustained string chord (root, third, fifth an octave under the arp)."""
        self.manual_pad = True
        self._pad(row, length, root, quality, vol)

    def _pad(self, row, length, root, quality, vol=1.0):
        m = int(length * self.row * RATE)
        if m <= 0:
            return
        third = 3 if quality == "m" else 4
        x = sum(self.inst["pad"].play(hz(root + s), m) for s in (0, third, 7, 12))
        x *= env(m, 0.12, 1.0, sustain=0.85, release=min(0.15, m / RATE / 3)) * 0.3 * vol
        mix(self.pads, x, self.at(row))

    def kick(self, row):
        mix(self.kicks, self.inst[self.kit.get("kick", "kick")], self.at(row))

    def snare(self, row, vol=1.0):
        mix(self.drums, self.inst[self.kit.get("snare", "snare")] * vol, self.at(row))

    def tom(self, row, semis=0, vol=0.7):
        x = self.inst["tom"]
        if semis:
            x = np.interp(np.arange(0, len(x), 2 ** (semis / 12)), np.arange(len(x)), x)
        mix(self.drums, x * vol, self.at(row))

    def hat(self, row, vol=0.3):
        # Every eighth bar's last off-beat hat opens up, as tracker drummers do.
        kind = "ohat" if row % 32 == 30 else self.kit.get("hat", "hat")
        mix(self.cym, self.inst[kind] * vol * 1.4, self.at(row))

    def crash(self, row, vol=0.5):
        mix(self.cym, self.inst["crash"] * vol, self.at(row))

    @staticmethod
    def _place(x, pan):
        a = pan * np.pi / 2
        return np.stack([x * np.cos(a), x * np.sin(a)], axis=1) * 1.41

    def render(self, levels=(0.34, 0.30, 0.16, 0.42), loop=False):
        # Pad chords follow the arpeggio's chords, a bar at a time, unless
        # the song wrote its own.
        if not self.manual_pad and self.chords:
            ch = sorted(self.chords)
            # Merge repeats of the same chord into one held string chord that
            # lasts until the next chord change (or the song end).
            spans = []
            for row, ln, root, q in ch:
                if spans and spans[-1][2] == root and spans[-1][3] == q:
                    continue
                spans.append([row, ln, root, q])
            for i, (row, ln, root, q) in enumerate(spans):
                end = spans[i + 1][0] if i + 1 < len(spans) else max(row + ln, self.bars * 16)
                self._pad(row, end - row, root - 12, q)
        # Crash on the downbeat of every eight-bar phrase.
        for bar in range(0, self.bars, 8):
            self.crash(bar * 16, 0.45)
        lv_lead, lv_bass, lv_arp, lv_drums = levels
        # Lead echo: dotted-eighth delay, three repeats, on the other side.
        d = self.at(3)
        echo = np.zeros(self.n)
        for k, g in ((1, self.echo_gain), (2, self.echo_gain * 0.48), (3, self.echo_gain * 0.2)):
            echo[k * d:] += g * self.lead[: self.n - k * d]
        echo = fir_lp(echo, 3000)
        ch = {
            "lead": lv_lead * self.lead,
            "echo": lv_lead * echo,
            "bass": lv_bass * self.bass,
            "pad": self.pad_gain * self.pads,
            "arp": lv_arp * self.arp,
            "kick": lv_drums * 1.1 * self.kicks,
            "snare": lv_drums * self.drums,
            "cym": lv_drums * 0.8 * self.cym,
        }
        out = np.zeros((self.n, 2))
        for name, x in ch.items():
            out += self._place(x, self.PAN[name])
        # Stereo pad: right side a few ms late, so the strings sound wide.
        w = int(0.013 * RATE)
        out[w:, 1] += 0.35 * ch["pad"][:-w]
        out[:, 0] += 0.35 * ch["pad"]
        # Small room: early reflections, alternating sides.
        send = ch["lead"] + 0.6 * ch["arp"] + 0.6 * ch["snare"] + 0.5 * ch["pad"]
        for ms, g, side in ((23, 0.16, 0), (31, 0.15, 1), (47, 0.12, 0), (61, 0.11, 1),
                            (89, 0.08, 0), (113, 0.07, 1), (151, 0.05, 0), (197, 0.04, 1)):
            k = int(ms / 1000 * RATE)
            out[k:, side] += g * send[:-k]
        if not loop:
            return out
        # Fold the ringing tail back onto the start so the loop joins with
        # no click or dropout.
        res = out[: self.length].copy()
        res[: self.n - self.length] += out[self.length:]
        return res


def melody(song, bars, kind, octave_shift=0, start_bar=0):
    row = start_bar * 16
    for bar in bars:
        for note, length in bar:
            if note != "-":
                song.note(song.lead if kind != "soft" else song.lead, row, length, midi(note) + octave_shift, kind)
            row += length


def river_theme():
    """'Green Valley Run': bright D major, mixolydian lift on the C chord."""
    chords = [("D3", ""), ("C3", ""), ("G2", ""), ("D3", ""), ("D3", ""), ("C3", ""), ("G2", ""), ("A2", ""),
              ("B2", "m"), ("G2", ""), ("D3", ""), ("A2", ""), ("B2", "m"), ("G2", ""), ("E3", "m"), ("A2", "")]
    lead = [
        [("F#5", 3), ("A5", 3), ("D6", 2), ("C#6", 2), ("B5", 2), ("A5", 4)],
        [("G5", 3), ("E5", 3), ("C5", 2), ("D5", 2), ("E5", 2), ("G5", 4)],
        [("B5", 3), ("A5", 3), ("G5", 2), ("F#5", 2), ("G5", 2), ("B5", 4)],
        [("A5", 6), ("F#5", 2), ("E5", 4), ("D5", 4)],
        [("F#5", 3), ("A5", 3), ("D6", 2), ("E6", 2), ("F#6", 2), ("E6", 4)],
        [("E6", 3), ("D6", 3), ("C6", 2), ("G5", 2), ("A5", 2), ("C6", 4)],
        [("D6", 3), ("B5", 3), ("G5", 2), ("A5", 2), ("B5", 2), ("D6", 4)],
        [("C#6", 6), ("E6", 2), ("A5", 8)],
        [("D6", 4), ("C#6", 2), ("B5", 2), ("F#5", 4), ("B5", 4)],
        [("D6", 4), ("E6", 2), ("D6", 2), ("B5", 4), ("G5", 4)],
        [("A5", 4), ("F#5", 2), ("A5", 2), ("D6", 4), ("F#6", 4)],
        [("E6", 6), ("C#6", 2), ("A5", 8)],
        [("F#6", 4), ("E6", 2), ("D6", 2), ("C#6", 4), ("B5", 4)],
        [("D6", 4), ("B5", 2), ("G5", 2), ("B5", 4), ("D6", 4)],
        [("E6", 3), ("D6", 3), ("B5", 2), ("G5", 4), ("E5", 4)],
        [("A5", 2), ("B5", 2), ("C#6", 2), ("E6", 2), ("A6", 8)],
    ]
    s = Song(144, len(chords), kit={"bass": "bass_pick"})
    melody(s, lead, "lead", -12)
    for b, (root, q) in enumerate(chords):
        r = midi(root)
        base = b * 16
        # Driving bass: root and octave on eighths, a fifth to walk on.
        for k, off in enumerate([0, 12, 0, 12, 0, 12, 7, 12]):
            s.note(s.bass, base + k * 2, 2, r + off - 12 + 12, "bass")
        s.chord_arp(base, 6, r + 12, q)
        s.chord_arp(base + 8, 6, r + 12, q)
        for k in (0, 6, 8, 11 if b % 4 == 3 else 10):
            s.kick(base + k)
        s.snare(base + 4)
        s.snare(base + 12)
        if b % 4 == 3:
            s.snare(base + 14, 0.6)
            s.snare(base + 15, 0.8)
        for k in range(0, 16, 2):
            s.hat(base + k, 0.35 if k % 4 == 2 else 0.2)
    return s.render(loop=True)


def title_theme():
    """Title: E minor, broader and slower, with a harmonic-minor turn."""
    chords = [("E2", "m"), ("C3", ""), ("D3", ""), ("B2", ""), ("E2", "m"), ("C3", ""), ("A2", "m"), ("B2", "")]
    lead = [
        [("E5", 4), ("G5", 4), ("B5", 6), ("A5", 2)],
        [("G5", 4), ("E5", 4), ("C5", 4), ("E5", 4)],
        [("F#5", 4), ("A5", 4), ("D6", 6), ("C6", 2)],
        [("B5", 8), ("D#5", 4), ("F#5", 4)],
        [("E5", 4), ("G5", 4), ("B5", 4), ("E6", 4)],
        [("D6", 4), ("C6", 4), ("B5", 4), ("G5", 4)],
        [("A5", 4), ("C6", 4), ("E6", 4), ("D6", 2), ("C6", 2)],
        [("B5", 12), ("B4", 4)],
    ]
    s = Song(124, len(chords))
    melody(s, lead, "lead", -12)
    for b, (root, q) in enumerate(chords):
        r = midi(root)
        base = b * 16
        for k in range(4):
            s.note(s.bass, base + k * 4, 3, r + (12 if k % 2 else 0), "bass")
        s.chord_arp(base, 16, r + 24, q, 0.45)
        s.kick(base)
        s.kick(base + 10)
        s.snare(base + 8)
        for k in range(0, 16, 4):
            s.hat(base + k + 2, 0.25)
    return s.render((0.36, 0.30, 0.18, 0.34), loop=True)


def victory_jingle():
    s = Song(150, 3)
    for i, (note, row, ln) in enumerate([("D5", 0, 1), ("F#5", 1, 1), ("A5", 2, 1), ("D6", 3, 5),
                                         ("C6", 8, 2), ("D6", 10, 2), ("E6", 12, 4), ("F#6", 16, 16)]):
        s.note(s.lead, row, ln, midi(note) - 12 + 12, "lead")
    for row, root in [(0, "D3"), (8, "C3"), (12, "A2"), (16, "D3")]:
        s.note(s.bass, row, 16 if row == 16 else 4, midi(root), "bass")
        s.chord_arp(row, 16 if row == 16 else 4, midi(root) + 12, "")
    for row in (0, 3, 8, 12, 16):
        s.kick(row)
    s.snare(16)
    x = s.render((0.42, 0.3, 0.2, 0.4))
    fade = int(0.4 * RATE)
    x[-fade:] *= np.linspace(1, 0, fade)[:, None]
    return x


def fail_sting():
    s = Song(90, 2)
    for note, row, ln in [("A4", 0, 3), ("G4", 3, 3), ("F4", 6, 3), ("E4", 9, 7)]:
        s.note(s.lead, row, ln, midi(note), "lead")
    s.note(s.bass, 0, 9, midi("D2"), "bass")
    s.note(s.bass, 9, 12, midi("E2"), "bass")
    s.chord_arp(9, 12, midi("E3"), "m", 0.4)
    s.kick(0)
    s.kick(9)
    x = s.render((0.4, 0.34, 0.2, 0.4))
    fade = int(0.5 * RATE)
    x[-fade:] *= np.linspace(1, 0, fade)[:, None]
    return x


# ------------------------------------------------------------ Milestone 5

def _check_bars(lead):
    for i, bar in enumerate(lead):
        assert sum(n for _, n in bar) == 16, ("bar", i, sum(n for _, n in bar))


def redstone_theme():
    """'Redstone Gorge': A minor with a Phrygian B-flat, galloping bass."""
    chords = [("A2", "m"), ("A2", "m"), ("F2", ""), ("G2", ""), ("A2", "m"), ("A2", "m"), ("A#2", ""), ("A2", ""),
              ("D3", "m"), ("D3", "m"), ("A2", "m"), ("A2", "m"), ("F2", ""), ("G2", ""), ("A#2", ""), ("A2", "")]
    lead = [
        [("E5", 4), ("A5", 2), ("C6", 2), ("B5", 4), ("A5", 4)],
        [("G5", 2), ("A5", 2), ("E5", 8), ("-", 4)],
        [("F5", 4), ("A5", 2), ("C6", 2), ("D6", 4), ("C6", 4)],
        [("B5", 2), ("D6", 2), ("G5", 8), ("-", 4)],
        [("E5", 2), ("E5", 2), ("A5", 4), ("C6", 2), ("E6", 2), ("D6", 4)],
        [("C6", 4), ("B5", 2), ("A5", 2), ("E5", 8)],
        [("F5", 4), ("A#5", 4), ("D6", 4), ("A#5", 4)],
        [("C#6", 8), ("E6", 4), ("A5", 4)],
        [("D6", 4), ("F6", 4), ("E6", 2), ("D6", 2), ("A5", 4)],
        [("C6", 4), ("A#5", 2), ("A5", 2), ("F5", 8)],
        [("E5", 4), ("A5", 4), ("C6", 4), ("E6", 4)],
        [("D6", 2), ("C6", 2), ("B5", 4), ("A5", 8)],
        [("A5", 4), ("C6", 4), ("F6", 4), ("E6", 4)],
        [("D6", 4), ("B5", 4), ("G5", 4), ("B5", 4)],
        [("D6", 4), ("C6", 2), ("A#5", 2), ("A5", 4), ("F5", 4)],
        [("E5", 2), ("G#5", 2), ("A5", 4), ("C#6", 4), ("E6", 4)],
    ]
    _check_bars(lead)
    s = Song(152, len(chords), kit={"lead": "lead_guitar", "bass": "bass_pick", "kick": "kick_hard", "snare": "snare_tight"},
             echo=0.22, pad=0.3)
    melody(s, lead, "lead", -12)
    for b, (root, q) in enumerate(chords):
        r = midi(root)
        base = b * 16
        # Gallop: long-short-short on every beat.
        for beat in range(4):
            for k, ln in ((0, 2), (2, 1), (3, 1)):
                s.note(s.bass, base + beat * 4 + k, ln, r + (12 if beat == 3 and k == 0 else 0), "bass")
        s.chord_arp(base, 8, r + 12, q, 0.42)
        s.chord_arp(base + 8, 8, r + 12, q, 0.42)
        for k in (0, 8, 10):
            s.kick(base + k)
        s.snare(base + 4)
        s.snare(base + 12)
        if b % 4 == 3:
            for k, sm in ((12, 7), (13, 4), (14, 0), (15, -5)):
                s.tom(base + k, sm, 0.75)
        for k in range(0, 16, 2):
            s.hat(base + k, 0.3 if k % 4 == 2 else 0.18)
    return s.render((0.34, 0.32, 0.15, 0.42), loop=True)


def marsh_theme():
    """'Blackwater Marsh': slow D dorian, a soft triangle lead over murky bass."""
    chords = [("D2", "m"), ("G2", ""), ("D2", "m"), ("C3", ""), ("D2", "m"), ("G2", ""), ("A2", "m"), ("C3", ""),
              ("A#2", ""), ("C3", ""), ("D3", "m"), ("D3", "m"), ("A#2", ""), ("C3", ""), ("A2", "m"), ("D2", "m")]
    lead = [
        [("D5", 6), ("F5", 2), ("E5", 4), ("D5", 4)],
        [("B4", 8), ("D5", 4), ("G5", 4)],
        [("A5", 6), ("G5", 2), ("F5", 4), ("E5", 4)],
        [("E5", 8), ("G5", 4), ("C5", 4)],
        [("D5", 4), ("A5", 4), ("G5", 4), ("F5", 4)],
        [("G5", 6), ("B5", 2), ("D6", 8)],
        [("C6", 4), ("A5", 4), ("E5", 4), ("G5", 4)],
        [("E5", 12), ("-", 4)],
        [("F5", 4), ("D5", 4), ("A#4", 4), ("D5", 4)],
        [("E5", 4), ("G5", 4), ("C6", 8)],
        [("A5", 6), ("F5", 2), ("D5", 8)],
        [("F5", 4), ("E5", 4), ("D5", 4), ("A4", 4)],
        [("A#4", 4), ("D5", 4), ("F5", 4), ("A#5", 4)],
        [("A5", 6), ("G5", 2), ("E5", 8)],
        [("C5", 4), ("E5", 4), ("A5", 4), ("G5", 4)],
        [("F5", 4), ("E5", 4), ("D5", 8)],
    ]
    _check_bars(lead)
    # 0.5.7: rebuilt as a fast swamp-funk chase: reedy sax lead, slap-funk
    # bass in syncopated 16ths, shakers and conga-like toms.
    s = Song(148, len(chords), kit={"lead": "lead_reed", "bass": "bass_funk", "hat": "shaker"}, echo=0.32, pad=0.35)
    melody(s, lead, "lead")
    for b, (root, q) in enumerate(chords):
        r = midi(root)
        base = b * 16
        for k, ln, off in ((0, 2, 0), (3, 1, 12), (4, 2, 0), (6, 1, 10), (7, 1, 12),
                           (8, 2, 0), (11, 1, 12), (12, 2, 7), (14, 1, 10), (15, 1, 12)):
            s.note(s.bass, base + k, ln, r + off, "bass")
        s.chord_arp(base + 2, 2, r + 12, q, 0.3)
        s.chord_arp(base + 10, 2, r + 12, q, 0.3)
        for k in (0, 6, 8, 11):
            s.kick(base + k)
        s.snare(base + 4)
        s.snare(base + 12)
        for k in range(16):
            s.hat(base + k, 0.32 if k % 4 == 2 else 0.18)
        s.tom(base + 14, 0, 0.5)
        s.tom(base + 15, -5, 0.5)
        if b % 4 == 3:
            for k, sm in ((12, 5), (13, 3), (14, 0), (15, -3)):
                s.tom(base + k, sm, 0.6)
    return s.render((0.40, 0.36, 0.15, 0.42), loop=True)


def frost_theme():
    """'Frostfall River': bright E major with a Lydian A-sharp, quick high arpeggios."""
    chords = [("E3", ""), ("F#3", ""), ("E3", ""), ("F#3", ""), ("C#3", "m"), ("A2", ""), ("B2", ""), ("E3", ""),
              ("A2", ""), ("B2", ""), ("G#2", "m"), ("C#3", "m"), ("A2", ""), ("F#2", "m"), ("B2", ""), ("B2", "")]
    lead = [
        [("B5", 4), ("G#5", 2), ("B5", 2), ("E6", 8)],
        [("D#6", 4), ("C#6", 2), ("A#5", 2), ("F#5", 8)],
        [("G#5", 4), ("B5", 4), ("E6", 4), ("G#6", 4)],
        [("F#6", 6), ("E6", 2), ("C#6", 8)],
        [("E6", 4), ("C#6", 4), ("G#5", 4), ("C#6", 4)],
        [("A5", 4), ("C#6", 4), ("E6", 8)],
        [("D#6", 4), ("F#6", 4), ("B5", 4), ("D#6", 4)],
        [("E6", 12), ("-", 4)],
        [("C#6", 4), ("E6", 4), ("A6", 4), ("E6", 4)],
        [("F#6", 4), ("D#6", 4), ("B5", 8)],
        [("B5", 4), ("D#6", 4), ("G#6", 4), ("F#6", 4)],
        [("E6", 6), ("D#6", 2), ("C#6", 8)],
        [("A5", 4), ("C#6", 4), ("E6", 4), ("A6", 4)],
        [("G#6", 4), ("F#6", 4), ("C#6", 4), ("A5", 4)],
        [("B5", 4), ("D#6", 4), ("F#6", 4), ("A#6", 4)],
        [("B6", 8), ("F#6", 4), ("D#6", 4)],
    ]
    _check_bars(lead)
    s = Song(150, len(chords), kit={"lead": "lead_bell", "bass": "bass_sub", "snare": "snare_tight"}, echo=0.5, pad=0.6)
    melody(s, lead, "lead", -12)
    for b, (root, q) in enumerate(chords):
        r = midi(root)
        base = b * 16
        for k in range(4):
            s.note(s.bass, base + k * 4, 3, r - 12 + (7 if k == 2 else 0), "bass")
        for k in range(4):
            s.chord_arp(base + k * 4, 3, r + 24, q, 0.4)
        # Breakbeat: syncopated kicks, ghost snares.
        for k in (0, 3, 10):
            s.kick(base + k)
        s.snare(base + 4, 0.9)
        s.snare(base + 12, 0.9)
        s.snare(base + 7, 0.3)
        s.snare(base + 15, 0.35)
        for k in range(16):
            s.hat(base + k, 0.22 if k % 2 == 0 else 0.1)
    return s.render((0.34, 0.28, 0.2, 0.36), loop=True)


def harbor_theme():
    """'Iron Harbor': C minor, four-on-the-floor kick and a pumping octave bass."""
    chords = [("C3", "m"), ("C3", "m"), ("G#2", ""), ("A#2", ""), ("C3", "m"), ("C3", "m"), ("F2", "m"), ("G2", ""),
              ("G#2", ""), ("A#2", ""), ("C3", "m"), ("C3", "m"), ("G#2", ""), ("F2", "m"), ("G2", ""), ("G2", "")]
    lead = [
        [("C5", 2), ("C5", 2), ("D#5", 2), ("G5", 6), ("F5", 2), ("D#5", 2)],
        [("D5", 4), ("D#5", 4), ("C5", 8)],
        [("C5", 2), ("D#5", 2), ("G#5", 4), ("G5", 4), ("D#5", 4)],
        [("F5", 4), ("D5", 4), ("A#4", 8)],
        [("G5", 2), ("G5", 2), ("C6", 4), ("A#5", 2), ("G#5", 2), ("G5", 4)],
        [("D#5", 4), ("F5", 2), ("G5", 2), ("C5", 8)],
        [("F5", 4), ("G#5", 4), ("C6", 4), ("G#5", 4)],
        [("G5", 4), ("B4", 4), ("D5", 4), ("F5", 4)],
        [("D#5", 4), ("C5", 4), ("G#4", 4), ("C5", 4)],
        [("D5", 4), ("F5", 4), ("A#5", 8)],
        [("G5", 6), ("D#5", 2), ("C5", 8)],
        [("C6", 4), ("A#5", 2), ("G5", 2), ("D#5", 8)],
        [("G#5", 4), ("G5", 4), ("D#5", 4), ("C5", 4)],
        [("F5", 4), ("G#5", 4), ("C6", 8)],
        [("B5", 4), ("G5", 4), ("D5", 4), ("F5", 4)],
        [("G5", 8), ("B4", 4), ("D5", 4)],
    ]
    _check_bars(lead)
    s = Song(156, len(chords), kit={"lead": "lead_hoover", "bass": "bass_dist", "kick": "kick_hard", "snare": "snare_metal"},
             echo=0.2, pad=0.0)
    melody(s, lead, "lead", -12)
    for b, (root, q) in enumerate(chords):
        r = midi(root)
        base = b * 16
        for k in range(8):
            s.note(s.bass, base + k * 2, 2, r - 12 + (12 if k % 2 else 0), "bass")
        s.chord_arp(base, 4, r + 12, q, 0.36)
        s.chord_arp(base + 6, 2, r + 12, q, 0.3)
        s.chord_arp(base + 8, 4, r + 12, q, 0.36)
        for k in (0, 4, 8, 12):
            s.kick(base + k)
        s.snare(base + 4)
        s.snare(base + 12)
        if b % 2 == 1:
            s.snare(base + 15, 0.5)
        for k in range(2, 16, 4):
            s.hat(base + k, 0.34)
    return s.render((0.32, 0.34, 0.15, 0.44), loop=True)


def sfx_m5():
    """Effects for the Milestone 5 enemies (own random seed, so the
    Green Valley sounds above stay exactly as they were)."""
    rng = np.random.default_rng(2005)
    out = {}
    # Jet: a rising, then falling, filtered roar with a whistle on top.
    n = int(1.1 * RATE)
    roar = lowpass(rng.uniform(-1, 1, n), np.concatenate([np.linspace(400, 2600, n // 2), np.linspace(2600, 500, n - n // 2)]))
    whistle = 0.25 * sine(np.concatenate([expsweep(900, 1500, n // 2), expsweep(1500, 700, n - n // 2)]), n)
    shape = np.concatenate([np.linspace(0, 1, n // 2) ** 1.5, np.linspace(1, 0, n - n // 2) ** 1.2])
    out["jet"] = (roar + whistle) * shape
    # 0.5.1 enemy fire, on its own seed so the jet above stays the same.
    rng = np.random.default_rng(1943)

    # Shore gun: a field-gun boom. Sharp muzzle crack, a blast of noise that
    # darkens as it fades, a deep saturated thump and a rolling rumble, with
    # a faint slap-back echo off the valley side.
    n = int(1.2 * RATE)
    t = t_axis(1.2)[:n]
    crack = fir_hp(rng.uniform(-1, 1, n), 1500) * np.exp(-t / 0.006)
    blast = lowpass(rng.uniform(-1, 1, n), expsweep(5000, 180, n)) * np.exp(-t / 0.16)
    boom = np.tanh(2.2 * (sine(expsweep(95, 30, n), n) + 0.35 * sine(expsweep(190, 60, n), n)) * np.exp(-t / 0.3))
    rumble = fir_lp(rng.uniform(-1, 1, n), 260) * np.exp(-t / 0.5) * 3.0
    c = 1.1 * crack + 1.2 * blast + 1.3 * boom + rumble
    d = int(0.15 * RATE)
    c[d:] += 0.28 * fir_lp(c[:-d], 1200)
    out["cannon"] = c

    # Helicopter and fighter missile: a launch pop, then a rocket motor's
    # rushing hiss that drops in pitch as it streaks past (Doppler), a thin
    # whistle on top and some crackle in the exhaust.
    n = int(0.95 * RATE)
    t = t_axis(0.95)[:n]
    pop = (sine(expsweep(240, 70, n), n) * np.exp(-t / 0.03)
           + fir_lp(rng.uniform(-1, 1, n), 3000) * np.exp(-t / 0.012))
    band_hi = expsweep(4200, 1500, n)
    hiss = rng.uniform(-1, 1, n)
    motor = lowpass(hiss, band_hi) - lowpass(hiss, band_hi * 0.28)
    flutter = 1.0 + 0.35 * fir_lp(rng.uniform(-1, 1, n), 35) * 6.0
    shape = np.minimum(1.0, t / 0.05) * np.clip(1.0 - (t - 0.35) / 0.6, 0, 1) ** 1.4
    whistle = 0.22 * sine(expsweep(2300, 1250, n), n) * shape
    out["missile"] = 0.9 * pop + 1.4 * motor * flutter * shape + whistle
    return out


# ------------------------------------------------------------ Milestone 6

def sfx_m6():
    """Menu, pause and high-score effects for Milestone 6 (no random
    numbers, so nothing above changes)."""
    out = {}

    def blips(freqs, step, duty=0.25, decay=0.06, tail=0.08):
        total = int((len(freqs) * step + tail) * RATE)
        x = np.zeros(total)
        for i, f in enumerate(freqs):
            m = int((step + tail) * RATE)
            mix(x, pulse(f, m, duty) * env(m, 0.001, decay), int(i * step * RATE))
        return x

    # Pause: two falling notes; resume: the same rising.
    out["pause"] = blips([hz(midi("A5")), hz(midi("E5"))], 0.07)
    out["unpause"] = blips([hz(midi("E5")), hz(midi("A5"))], 0.07)
    # Initials entry: a short bright tick for each letter change.
    n = int(0.035 * RATE)
    out["letter"] = tri(2100, n) * env(n, 0.001, 0.015) + 0.4 * pulse(4200, n, 0.5) * env(n, 0.0005, 0.006)
    # Remapping: a key or button was accepted.
    out["bind"] = blips([hz(midi("C6")), hz(midi("G6")), hz(midi("C7"))], 0.035, decay=0.05)
    return out


def hiscore_jingle():
    """Played when a run makes the top ten: a quick rising fanfare."""
    s = Song(160, 2)
    for note, row, ln in [("G5", 0, 1), ("C6", 1, 1), ("E6", 2, 1), ("G6", 3, 3), ("E6", 6, 1), ("G6", 7, 1), ("C7", 8, 8)]:
        s.note(s.lead, row, ln, midi(note) - 12, "lead")
    s.note(s.bass, 0, 8, midi("C3"), "bass")
    s.note(s.bass, 8, 8, midi("G2"), "bass")
    s.chord_arp(0, 8, midi("C4"), "")
    s.chord_arp(8, 8, midi("C4"), "")
    for row in (0, 3, 6, 8):
        s.kick(row)
    s.snare(8)
    x = s.render((0.42, 0.3, 0.2, 0.4))
    fade = int(0.3 * RATE)
    x[-fade:] *= np.linspace(1, 0, fade)[:, None]
    return x


def champion_fanfare():
    """Championship final: a longer, proud fanfare (about 8 s), then a held
    chord. Original melody in D major."""
    s = Song(132, 5)
    lead = [("D5", 0, 2), ("D5", 2, 1), ("D5", 3, 1), ("A5", 4, 4), ("F#5", 8, 2), ("G5", 10, 2), ("A5", 12, 4),
            ("B5", 16, 3), ("A5", 19, 1), ("G5", 20, 2), ("F#5", 22, 2), ("E5", 24, 4), ("A4", 28, 4),
            ("D5", 32, 2), ("F#5", 34, 2), ("A5", 36, 2), ("D6", 38, 2), ("C#6", 40, 4), ("B5", 44, 2), ("C#6", 46, 2),
            ("D6", 48, 32)]
    for note, row, ln in lead:
        s.note(s.lead, row, ln, midi(note), "lead")
    chords = [(0, "D3", ""), (8, "G3", ""), (12, "D3", ""), (16, "G3", ""), (20, "D3", ""), (24, "A2", ""),
              (32, "D3", ""), (36, "B2", "m"), (40, "A2", ""), (44, "G2", ""), (48, "D3", "")]
    for k, (row, root, q) in enumerate(chords):
        end = chords[k + 1][0] if k + 1 < len(chords) else 80
        s.note(s.bass, row, min(4, end - row), midi(root), "bass")
        s.chord_arp(row, end - row, midi(root) + 12, q, 0.45)
    for row in range(0, 48, 4):
        s.kick(row)
        if row % 8 == 4:
            s.snare(row)
    for row in range(0, 48, 2):
        s.hat(row, 0.22)
    s.kick(48)
    s.crash(48, 0.7)
    s.snare(48)
    x = s.render((0.40, 0.30, 0.18, 0.40))
    fade = int(1.2 * RATE)
    x[-fade:] *= np.linspace(1, 0, fade)[:, None]
    return x


def m6():
    print("Milestone 6:")
    for name, x in sfx_m6().items():
        save(name, x)
    if OLD_MUSIC:
        save("hiscore", music_out(hiscore_jingle(), 7000, False), 0.86)
        save("champion", music_out(champion_fanfare(), 7000, False), 0.86)


# ------------------------------------------------------------ 0.9.0

def sfx_m7():
    """Power-ups, gunboats and bridge AA guns (0.9.0; own seed, so nothing
    above changes)."""
    rng = np.random.default_rng(1990)
    out = {}
    # Power-up pickup: a bright Amiga-style arpeggio chime, two square-wave
    # voices an octave apart running up a major chord, with a little echo.
    notes = ["C5", "E5", "G5", "C6", "E6", "G6", "C7"]
    step = 0.045
    total = int((len(notes) * step + 0.35) * RATE)
    x = np.zeros(total)
    for i, nm in enumerate(notes):
        m = int(0.3 * RATE)
        f = hz(midi(nm))
        v = (pulse(f, m, 0.25) + 0.5 * pulse(f * 2, m, 0.5)) * env(m, 0.001, 0.09)
        mix(x, v * (0.6 + 0.4 * i / len(notes)), int(i * step * RATE))
    d = int(0.09 * RATE)
    x[d:] += 0.35 * x[:-d]
    out["powerup"] = fir_lp(x, 7000)

    # Shield takes a hit: an electric zap falling in pitch over a ringing tone.
    n = int(0.45 * RATE)
    t = t_axis(0.45)[:n]
    zap = pulse(expsweep(1800, 220, n), n, 0.3) * np.exp(-t / 0.12)
    ring = sine(1320, n) * 0.5 * np.exp(-t / 0.2) * (1 + 0.5 * sine(31, n))
    fizz = fir_hp(rng.uniform(-1, 1, n), 3000) * np.exp(-t / 0.05) * 0.6
    out["shield_hit"] = zap + ring + fizz

    # Smart bomb: a deep whoomp with a rushing shock wave and a rising shimmer.
    n = int(1.4 * RATE)
    t = t_axis(1.4)[:n]
    whoomp = np.tanh(2.5 * sine(expsweep(110, 28, n), n) * np.exp(-t / 0.35))
    rush = lowpass(rng.uniform(-1, 1, n), expsweep(6000, 300, n)) * np.exp(-t / 0.4) * 1.3
    shimmer = 0.25 * pulse(expsweep(400, 2400, n), n, 0.5) * np.exp(-t / 0.25)
    out["bomb"] = 1.2 * whoomp + rush + shimmer

    # AA flak gun: a short, sharp double crack, higher and drier than the
    # shore gun's boom.
    n = int(0.35 * RATE)
    t = t_axis(0.35)[:n]
    one = fir_hp(rng.uniform(-1, 1, n), 900) * np.exp(-t / 0.018) \
        + 0.8 * np.tanh(3 * sine(expsweep(320, 90, n), n) * np.exp(-t / 0.05))
    c = one.copy()
    d = int(0.07 * RATE)
    c[d:] += 0.75 * one[:-d]
    out["flak"] = c
    return out


## 0.10.0: replaced by the per-kind pickups and the new smart bomb below.
M7_REPLACED = ("powerup", "bomb")


def m7():
    print("0.9.0:")
    for name, x in sfx_m7().items():
        if name not in M7_REPLACED:
            save(name, x)


# ------------------------------------------------------------ 0.10.0

def sfx_m8():
    """0.10.0 sound polish (own seed, so nothing above changes): a sound of
    its own for each power-up, a new smart bomb, the gunboats' guns, and
    cockpit warnings for low fuel and for damage."""
    rng = np.random.default_rng(2010)
    out = {}

    # Spread shot pickup: three quick rising zaps fanning out, left-centre-
    # right in pitch, like the three-way guns it gives.
    x = np.zeros(int(0.42 * RATE))
    for i, (f0, f1) in enumerate([(500, 1500), (650, 1950), (800, 2400)]):
        m = int(0.11 * RATE)
        z = pulse(expsweep(f0, f1, m), m, 0.25) * env(m, 0.001, 0.08)
        mix(x, z * (0.75 + 0.15 * i), int(i * 0.07 * RATE))
    d = int(0.06 * RATE)
    x[d:] += 0.3 * x[:-d]
    out["pow_spread"] = fir_lp(x, 7500)

    # Shield pickup: a soft rising hum that blooms into a shimmering major
    # chord (a bubble closing round the plane).
    n = int(0.75 * RATE)
    t = t_axis(0.75)[:n]
    rise = tri(expsweep(220, 660, n), n) * np.minimum(1.0, t / 0.25) * np.exp(-np.maximum(0, t - 0.25) / 0.2)
    chord = np.zeros(n)
    for k, nm in enumerate(["E5", "G#5", "B5", "E6"]):
        f = hz(midi(nm))
        chord += sine(f, n) * (1 + 0.4 * sine(6 + k, n))
    chord *= np.clip((t - 0.18) / 0.08, 0, 1) * np.exp(-np.maximum(0, t - 0.26) / 0.22) * 0.32
    out["pow_shield"] = 0.8 * rise + chord

    # Smart bomb pickup: a heavy metal clunk as it is loaded, then a low
    # two-note "armed" tone and a short fuse hiss.
    n = int(0.6 * RATE)
    t = t_axis(0.6)[:n]
    clunk = np.tanh(3 * sine(expsweep(180, 70, n), n) * np.exp(-t / 0.05)) + fir_hp(rng.uniform(-1, 1, n), 2500) * np.exp(-t / 0.01)
    arm = np.zeros(n)
    for i, nm in enumerate(["A3", "E4"]):
        m = int(0.16 * RATE)
        mix(arm, pulse(hz(midi(nm)), m, 0.4) * env(m, 0.003, 0.12), int((0.12 + i * 0.13) * RATE))
    fuse = fir_hp(rng.uniform(-1, 1, n), 4500) * np.clip((t - 0.38) / 0.03, 0, 1) * np.exp(-np.maximum(0, t - 0.4) / 0.08) * 0.35
    out["pow_bomb"] = 0.9 * clunk + 0.6 * arm + fuse

    # Smart bomb going off: a short falling whistle, then a huge blast that
    # rolls on, with a sub-bass thud and a crackling shock wave sweeping
    # through the whole screen. Longer and deeper than any explosion.
    n = int(2.0 * RATE)
    t = t_axis(2.0)[:n]
    wn = int(0.22 * RATE)
    whistle = np.zeros(n)
    whistle[:wn] = sine(expsweep(2200, 600, wn), wn) * np.linspace(0.3, 1.0, wn) * 0.5
    tb = np.maximum(0, t - 0.2)
    on = (t >= 0.2).astype(float)
    thud = np.tanh(3.0 * sine(expsweep(90, 22, n), n) * np.exp(-tb / 0.45)) * on
    blast = lowpass(rng.uniform(-1, 1, n), expsweep(7000, 160, n)) * np.exp(-tb / 0.5) * on * 1.4
    crackle = (rng.uniform(0, 1, n) > 0.985) * rng.uniform(-1, 1, n) * np.exp(-tb / 0.6) * on * 2.5
    wave = 0.3 * pulse(expsweep(300, 1800, n), n, 0.5) * np.exp(-tb / 0.18) * on
    out["smart_bomb"] = whistle + 1.3 * thud + blast + fir_lp(crackle, 5000) + wave

    # Gunboat gun: a naval deck gun. A tight, metallic bark (shorter and
    # higher than the shore gun's rolling boom) with a ring off the steel
    # deck and a splashy echo off the water.
    n = int(0.7 * RATE)
    t = t_axis(0.7)[:n]
    bark = fir_hp(rng.uniform(-1, 1, n), 1200) * np.exp(-t / 0.01)
    body = np.tanh(2.6 * (sine(expsweep(170, 55, n), n) + 0.3 * sine(expsweep(340, 110, n), n)) * np.exp(-t / 0.12))
    ring = 0.25 * (sine(830, n) + 0.6 * sine(1245, n)) * np.exp(-t / 0.09)
    g = 1.1 * bark + 1.2 * body + ring
    d = int(0.11 * RATE)
    g[d:] += 0.3 * fir_lp(g[:-d], 1800)
    out["gunboat_gun"] = g

    # Low fuel: a cockpit caution chime, two soft falling notes ("bing-bong").
    x = np.zeros(int(0.55 * RATE))
    for i, nm in enumerate(["A5", "E5"]):
        m = int(0.4 * RATE)
        f = hz(midi(nm))
        v = (sine(f, m) + 0.35 * sine(f * 2, m) + 0.12 * tri(f * 3, m)) * env(m, 0.004, 0.22)
        mix(x, v, int(i * 0.18 * RATE))
    out["fuel_low"] = x

    # Fuel critical: the same chime made urgent, three fast high square
    # pips with a buzz under them.
    x = np.zeros(int(0.36 * RATE))
    for i in range(3):
        m = int(0.08 * RATE)
        mix(x, (pulse(1480, m, 0.5) + 0.5 * pulse(740, m, 0.3)) * env(m, 0.001, 0.06, release=0.01), int(i * 0.1 * RATE))
    out["fuel_critical"] = x

    # Damage warning: a harsh two-tone "whoop-whoop" siren with a raspy
    # buzz, the plane's systems complaining (shield knocked out, or back up
    # on the last plane).
    n = int(0.7 * RATE)
    t = t_axis(0.7)[:n]
    half = n // 2
    sweep = np.concatenate([expsweep(500, 1000, half), expsweep(500, 1000, n - half)])
    siren = pulse(sweep, n, 0.35) + 0.4 * saw(sweep * 0.5, n)
    gate = np.where((t % 0.35) < 0.3, 1.0, 0.0)
    out["damage"] = fir_lp(siren * gate * env(n, 0.005, 1.0, sustain=1.0, release=0.05, hold=0.6) * 0.8, 6000)
    return out


def m8():
    print("0.10.0:")
    for name, x in sfx_m8().items():
        save(name, x)


def sfx_m9():
    """0.11.0 heat seekers and chaff (own seed, so nothing above changes)."""
    rng = np.random.default_rng(2011)
    out = {}

    # Heat seeker launch: a fast rising "lock-on" warble (four quick high
    # pips climbing in pitch) over a rocket ignition roar that swells.
    n = int(0.9 * RATE)
    t = t_axis(0.9)[:n]
    lock = np.zeros(n)
    for i, f in enumerate([1200, 1400, 1650, 1950]):
        m = int(0.07 * RATE)
        mix(lock, pulse(f, m, 0.5) * env(m, 0.001, 0.05, release=0.01), int(i * 0.085 * RATE))
    ign = lowpass(rng.uniform(-1, 1, n), expsweep(600, 3500, n)) * np.clip((t - 0.3) / 0.15, 0, 1) * np.exp(-np.maximum(0, t - 0.5) / 0.25)
    whine = 0.35 * saw(expsweep(300, 900, n), n) * np.clip((t - 0.3) / 0.1, 0, 1) * np.exp(-np.maximum(0, t - 0.45) / 0.2)
    out["seeker"] = 0.7 * lock + 1.1 * ign + whine

    # Chaff: a sharp pop and a crackling spray of flakes that fizzles out.
    n = int(0.6 * RATE)
    t = t_axis(0.6)[:n]
    pop = np.tanh(3 * sine(expsweep(400, 90, n), n) * np.exp(-t / 0.03))
    spray = fir_hp(rng.uniform(-1, 1, n), 3000) * np.exp(-t / 0.18) * 0.6
    crackle = (rng.uniform(0, 1, n) > 0.97) * rng.uniform(-1, 1, n) * np.exp(-t / 0.25) * 2.0
    out["chaff"] = 0.9 * pop + spray + fir_lp(crackle, 7000)
    return out


def sfx_m10():
    """0.12.0: extra life jingle (no random parts)."""
    out = {}
    # A bright rising arpeggio, C major up to the high C, with a held top note.
    notes = ["C5", "E5", "G5", "C6", "E6", "G6"]
    step = 0.07
    x = np.zeros(int((step * len(notes) + 0.45) * RATE))
    for i, nm in enumerate(notes):
        m = int((0.4 if i == len(notes) - 1 else 0.12) * RATE)
        f = hz(midi(nm))
        v = (pulse(f, m, 0.25) + 0.4 * tri(f * 2, m)) * env(m, 0.002, 0.3 if i == len(notes) - 1 else 0.08)
        mix(x, v, int(i * step * RATE))
    d = int(0.09 * RATE)
    x[d:] += 0.25 * x[:-d]
    out["extra_life"] = fir_lp(x, 8000)
    return out


def m9():
    print("0.11.0:")
    for name, x in sfx_m9().items():
        save(name, x)
    print("0.12.0:")
    for name, x in sfx_m10().items():
        save(name, x)


def sfx_m11():
    """0.13.0: gunship cannon and the river report's medal chime (own seed,
    so nothing above changes)."""
    rng = np.random.default_rng(2013)
    out = {}
    # Gunship chin gun: one short, dry "brrt" crack per round, a little
    # lower and grittier than the player's own gun.
    n = int(0.16 * RATE)
    t = t_axis(0.16)[:n]
    crack = fir_hp(rng.uniform(-1, 1, n), 1200) * np.exp(-t / 0.012)
    thump = 0.7 * np.tanh(3 * sine(expsweep(260, 110, n), n) * np.exp(-t / 0.03))
    buzz = 0.25 * pulse(expsweep(180, 120, n), n, 0.3) * np.exp(-t / 0.04)
    out["gunship_gun"] = crack + thump + buzz

    # Medal awarded on the river report: a bright two-note bell with a
    # sparkle on top.
    n = int(0.7 * RATE)
    t = t_axis(0.7)[:n]
    x = np.zeros(n)
    for i, nm in enumerate(["G5", "D6"]):
        f = hz(midi(nm))
        m = n - int(i * 0.09 * RATE)
        v = (sine(f, m) + 0.45 * sine(f * 2.76, m) + 0.3 * pulse(f, m, 0.25)) * env(m, 0.002, 0.35)
        mix(x, v, int(i * 0.09 * RATE))
    sparkle = 0.15 * fir_hp(rng.uniform(-1, 1, n), 6000) * np.exp(-t / 0.08)
    out["medal"] = fir_lp(x, 9000) + sparkle
    # Report tally: a soft tick as each row of the breakdown appears.
    n = int(0.05 * RATE)
    out["tally"] = pulse(1760, n, 0.25) * env(n, 0.001, 0.025)
    return out


def m11():
    print("0.13.0:")
    for name, x in sfx_m11().items():
        save(name, x)


def sfx_m12():
    """0.23.0 out of fuel (own seed, so nothing above changes): the engine
    coughing and dying, and the plane hitting the water."""
    rng = np.random.default_rng(2023)
    out = {}
    # Sputter: the engine's buzz in three ragged coughs, each lower and
    # weaker, then a last rattle of the propeller winding down.
    n = int(1.4 * RATE)
    x = np.zeros(n)
    for i, (at, f0, amp) in enumerate([(0.0, 150, 1.0), (0.32, 125, 0.8), (0.62, 100, 0.6)]):
        m = int((0.22 - 0.03 * i) * RATE)
        t = t_axis(m / RATE)[:m]
        f = expsweep(f0, f0 * 0.7, m)
        burst = pulse(f, m, 0.3) + 0.5 * saw(f * 0.5, m)
        pops = fir_lp(rng.uniform(-1, 1, m), 900) * 1.4
        e = np.minimum(1.0, t / 0.01) * np.exp(-t / 0.09)
        mix(x, amp * np.tanh(2.0 * (burst + pops)) * e, int(at * RATE))
    m = int(0.5 * RATE)
    t = t_axis(0.5)[:m]
    clicks = (np.sin(2 * np.pi * np.cumsum(expsweep(28, 6, m)) / RATE) > 0.97).astype(float)
    rattle = fir_lp(clicks * rng.uniform(0.3, 1.0, m), 1500) * np.exp(-t / 0.25) * 2.0
    mix(x, rattle, int(0.85 * RATE))
    out["sputter"] = fir_lp(x, 5000)

    # Splash: a heavy slap on the water, a rush of spray and the patter of
    # it falling back.
    n = int(1.2 * RATE)
    t = t_axis(1.2)[:n]
    slap = np.tanh(3.0 * sine(expsweep(120, 40, n), n) * np.exp(-t / 0.07))
    rush = lowpass(rng.uniform(-1, 1, n), expsweep(5000, 600, n)) * np.minimum(1.0, t / 0.02) * np.exp(-t / 0.3) * 1.3
    drops = (rng.uniform(0, 1, n) > 0.993) * rng.uniform(-1, 1, n)
    patter = fir_hp(fir_lp(drops, 4000), 700) * np.clip((t - 0.2) / 0.2, 0, 1) * np.exp(-np.maximum(0, t - 0.3) / 0.35) * 3.0
    out["splash"] = 1.1 * slap + rush + patter
    return out


def m12():
    print("0.23.0:")
    for name, x in sfx_m12().items():
        save(name, x)


def music_out(x, cutoff, loop=True):
    """Stereo top cut (the A500's output filter), wrapping round for loops."""
    pad = 64
    out = np.empty_like(x)
    for c in range(2):
        ch = x[:, c]
        ext = np.concatenate([ch[-pad:], ch, ch[:pad]]) if loop else np.concatenate([np.zeros(pad), ch, np.zeros(pad)])
        out[:, c] = fir_lp(ext, cutoff)[pad:-pad]
    return out


def main():
    print("Effects:")
    for name, x in sfx().items():
        save(name, x)
    if OLD_MUSIC:
        print("Music:")
        # A gentle top cut takes the fizz off the raw square waves.
        save("river", music_out(river_theme(), 7500), 0.85)
        save("title", music_out(title_theme(), 7500), 0.85)
        save("victory", music_out(victory_jingle(), 7000, False), 0.88)
        save("fail", music_out(fail_sting(), 7000, False), 0.85)
        save("music_rg", music_out(redstone_theme(), 7500), 0.85)
        save("music_bm", music_out(marsh_theme(), 6000), 0.85)
        save("music_ff", music_out(frost_theme(), 8000), 0.82)
        save("music_ih", music_out(harbor_theme(), 7500), 0.85)
    print("Milestone 5:")
    for name, x in sfx_m5().items():
        save(name, x)
    m6()
    m7()
    m8()
    m9()
    m11()
    m12()


if __name__ == "__main__":
    import sys
    if "--m6" in sys.argv:
        m6()  # only the Milestone 6 sounds; leaves the rest untouched
    elif "--m7" in sys.argv:
        m7()  # only the 0.9.0 sounds
    elif "--m8" in sys.argv:
        m8()  # only the 0.10.0 sounds
    elif "--m9" in sys.argv:
        m9()  # only the 0.11.0 and 0.12.0 sounds
    elif "--m11" in sys.argv:
        m11()  # only the 0.13.0 sounds
    elif "--m12" in sys.argv:
        m12()  # only the 0.23.0 sounds
    else:
        main()
