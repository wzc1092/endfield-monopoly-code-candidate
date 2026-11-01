extends RefCounted

## Seat assignments are copied at match creation and persisted unchanged.
static func valid_assignment(mode: Variant, ids: Variant) -> bool:
	if not mode is String or mode not in ["FFA", "TEAM_2V2"] or not ids is Array: return false
	if mode == "FFA": return ids.is_empty()
	if ids.size() != 4: return false
	var counts := [0, 0]
	for id in ids:
		if not id is int or id < 0 or id > 1: return false
		counts[id] += 1
	return counts == [2, 2]

static func same_team(state: Dictionary, left: int, right: int) -> bool:
	if state.get("match_mode", "FFA") != "TEAM_2V2" or left < 0 or right < 0 or left >= 4 or right >= 4: return false
	return state["team_ids"][left] == state["team_ids"][right]

static func active_team_ids(state: Dictionary) -> Array[int]:
	var active: Array[int] = []
	if state.get("match_mode", "FFA") != "TEAM_2V2": return active
	for index in 4:
		var id := int(state["team_ids"][index])
		if not bool(state["players"][index]["bankrupt"]) and id not in active: active.append(id)
	active.sort()
	return active

static func summarize(state: Dictionary, individual_results: Array[Dictionary], reason: String) -> Dictionary:
	var teams: Array[Dictionary] = [{"team_id":0,"score":0,"bankrupt":true}, {"team_id":1,"score":0,"bankrupt":true}]
	for row in individual_results:
		var id := int(state["team_ids"][int(row["player_index"])])
		teams[id]["score"] += int(row["score"])
		teams[id]["bankrupt"] = bool(teams[id]["bankrupt"]) and bool(row["bankrupt"])
	teams.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]) or (int(a["score"]) == int(b["score"]) and int(a["team_id"]) < int(b["team_id"])))
	var winners: Array[int] = []
	var winning_players: Array[int] = []
	var active := active_team_ids(state)
	for index in teams.size():
		teams[index]["rank"] = 1 if index == 0 or teams[index]["score"] == teams[0]["score"] else 2
		if active.is_empty(): continue
		if reason == "LAST_TEAM_STANDING" and int(teams[index]["team_id"]) in active:
			winners.append(int(teams[index]["team_id"]))
		elif reason != "LAST_TEAM_STANDING" and not bool(teams[index]["bankrupt"]) and int(teams[index]["rank"]) == 1:
			winners.append(int(teams[index]["team_id"]))
	winners.sort()
	for index in 4:
		# A team win includes an eliminated teammate; individual bankruptcy remains.
		if int(state["team_ids"][index]) in winners: winning_players.append(index)
	return {"team_results":teams,"winner_team_ids":winners,"winner_player_indices":winning_players}
