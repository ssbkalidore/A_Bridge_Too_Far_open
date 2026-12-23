extends RefCounted
## Two-Player River Race awards (GDD 8.3).
##
##   Fastest Pilot: the lowest final time (flying time plus crash penalties)
##                  among players who destroyed the final bridge. A player
##                  who failed can never win it. Nobody gets it if nobody
##                  finished.
##   Top Ace:       the higher final score once both players are done,
##                  whether they finished or not (results show the status).
##
## Ties: every tied player gets the award. Times are compared in whole
## milliseconds, the same values the results screen shows and records store.

const RunState = preload("res://scripts/gameplay/run_state.gd")


## Takes the players' RunStates (in player order) and returns
## {"fastest": [player_id, ...], "top_ace": [player_id, ...],
##  "fastest_ms": int (-1 if nobody finished), "top_score": int}.
## Only meaningful once every state is finished.
static func decide(states: Array) -> Dictionary:
	var fastest: Array[int] = []
	var best_ms := -1
	for st: RunState in states:
		if st.status != RunState.Status.COMPLETE:
			continue
		var t := st.total_time_ms()
		if best_ms < 0 or t < best_ms:
			best_ms = t
			fastest = [st.player_id]
		elif t == best_ms:
			fastest.append(st.player_id)

	var top: Array[int] = []
	var top_score := -1
	for st: RunState in states:
		if st.score > top_score:
			top_score = st.score
			top = [st.player_id]
		elif st.score == top_score:
			top.append(st.player_id)

	return {"fastest": fastest, "top_ace": top, "fastest_ms": best_ms, "top_score": maxi(0, top_score)}


## "P1", "P2", or "P1 AND P2 (TIE)"; "NO FINISHER" for an empty list.
static func winners_label(ids: Array, empty_label: String = "NO FINISHER") -> String:
	if ids.is_empty():
		return empty_label
	var names := PackedStringArray()
	for id in ids:
		names.append("P%d" % id)
	if names.size() == 1:
		return names[0]
	return "%s (TIE)" % " AND ".join(names)


static func all_finished(states: Array) -> bool:
	for st: RunState in states:
		if not st.is_finished():
			return false
	return not states.is_empty()
