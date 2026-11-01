extends RefCounted

## UI-only privacy gate. It never advances a turn or persists acknowledgement.
var _match_id := 0
var _initialized := false
var _accepted_key := ""

func reset(match_id: int, state: Dictionary, require_current_ack: bool = false) -> void:
	_match_id = match_id
	_initialized = true
	_accepted_key = ""
	if not require_current_ack:
		var candidate := _candidate(match_id,state)
		if not candidate.is_empty(): _accepted_key = str(candidate["key"])

func pending(match_id: int, state: Dictionary) -> Dictionary:
	if not _initialized or match_id != _match_id: reset(match_id,state)
	var candidate := _candidate(match_id,state)
	if candidate.is_empty() or str(candidate["key"]) == _accepted_key: return {}
	return candidate

func accept(key: String, match_id: int, state: Dictionary) -> bool:
	# A stale callback must not reset the new Match and accidentally trust its seat.
	if not _initialized or match_id != _match_id: return false
	var current := pending(match_id,state)
	if current.is_empty() or key != str(current["key"]): return false
	_accepted_key = key
	return true

func _candidate(match_id: int, state: Dictionary) -> Dictionary:
	if str(state.get("phase","")) == "MATCH_FINISHED": return {}
	var players: Array = state.get("players",[])
	var human_count := 0
	for player in players:
		if player is Dictionary and not bool(player.get("is_ai",false)): human_count += 1
	if human_count < 2: return {}
	var seat := int(state.get("current_player_index",-1))
	if seat < 0 or seat >= players.size() or not players[seat] is Dictionary: return {}
	var player: Dictionary = players[seat]
	if bool(player.get("is_ai",false)): return {}
	var day := int(state.get("day",0))
	if day < 1: return {}
	var team_label := ""
	if str(state.get("match_mode","FFA")) == "TEAM_2V2":
		var teams: Array = state.get("team_ids",[])
		if seat < teams.size():
			if int(teams[seat]) == 0: team_label = "A队"
			elif int(teams[seat]) == 1: team_label = "B队"
	return {"key":"%d:hotseat:%d:%d" % [match_id,day,seat],"seat":seat,"player_name":str(player.get("player_id","角色")),"team_label":team_label}
