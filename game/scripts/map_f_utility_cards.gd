extends RefCounted

## Read-only targets use the public road-selection graph and currently visible
## gods/control effects. No future tickets, hidden hands or deck order are read.
const Mental = preload("res://scripts/map_f_mental_state.gd")
const CARDS := ["INVITE_GOD","DISMISS_GOD","RECOVERY","DIVINE_FAVOR"]
const NAMES := {"INVITE_GOD":"请神","DISMISS_GOD":"送神","RECOVERY":"恢复","DIVINE_FAVOR":"神眷"}
const SCHEMA := "map-f-utility-cards/1"
const EVENT_FIELDS := ["choice_id","target_seat","player_id","relation","entity_id","generation","profile_id","display_name","effect_id","remaining_before","remaining_after","distance","range_kind","base_edges","effective_edges","bonus_edges","from_cell_id","target_cell_id","replaced_entity_id","replaced_profile_id","replaced_display_name","old_host","new_host","mental_kind_before","mental_kind_after"]

static func initialize(state: Dictionary) -> void:
	state["utility_state"] = {"schema":SCHEMA,"command_seq":0,"receipts":{},"event_seq":0,"events":[]}

static func distances(graph, start: String) -> Dictionary:
	var result := {start:0}; var queue: Array[String] = [start]; var cursor := 0
	while cursor < queue.size():
		var cell := queue[cursor]; cursor += 1
		for next in graph.get_neighbors(cell):
			if not result.has(next) and graph.get_cell(next).get("walkable",false): result[next] = int(result[cell])+1; queue.append(next)
	return result

static func targets(state: Dictionary, graph, card: String, adapter) -> Array:
	if card not in CARDS: return []
	var actor := int(state["current_player_index"]); var source := str(state["players"][actor]["current_cell_id"])
	var distance := distances(graph,source); var result: Array = []
	var bonus := 3 if card not in ["INVITE_GOD","DIVINE_FAVOR"] and adapter.profile(state,actor) == "MARTIAL" else 0
	if card == "DIVINE_FAVOR":
		var entities: Array = state["divine_state"]["entities"].values(); entities.sort_custom(func(a,b): return str(a["entity_id"]) < str(b["entity_id"]))
		for entity in entities:
			if entity["retired"] or int(entity["attached_seat"]) == actor: continue
			var row := _row(state,card,actor,source,0); _entity(row,entity,adapter)
			row["choice_id"] = "favor:"+str(entity["entity_id"]); row["old_host"] = entity["attached_seat"]; row["new_host"] = actor
			row["remaining_after"] = entity["remaining_move_gates"]
			row["target_cell_id"] = entity["road_cell_id"] if int(entity["attached_seat"]) < 0 else state["players"][entity["attached_seat"]]["current_cell_id"]
			row["distance"] = int(distance.get(row["target_cell_id"],-1))
			row["relation"] = "WORLD" if int(entity["attached_seat"]) < 0 else ("TEAM" if state["match_mode"] == "TEAM_2V2" and state["team_ids"][entity["attached_seat"]] == state["team_ids"][actor] else "ENEMY")
			var old: Dictionary = adapter.attached(state,actor)
			row["replaced_entity_id"] = str(old.get("entity_id","")); row["replaced_profile_id"] = str(old.get("profile_id",""))
			row["replaced_display_name"] = str(adapter.lifecycle._profiles.get(old.get("profile_id",""),{}).get("display_name",""))
			row["description"] = "将%s转为自己的同行，保留剩余%d次；首次相遇效果不会重复。" % [row["display_name"],row["remaining_after"]]
			if not old.is_empty(): row["description"] += "%s结束本次到访。" % row["replaced_display_name"]
			if row["distance"] < 0 or int(entity["remaining_move_gates"]) <= 0: _deny(row,"该神明不可达或最后一次陪伴即将结束")
			result.append(row)
	elif card == "INVITE_GOD":
		var nearest := {}; var nearest_distance := 1000000
		for entity in state["divine_state"]["entities"].values():
			if entity["retired"] or int(entity["attached_seat"]) != -1: continue
			var cell := str(entity["road_cell_id"])
			if not distance.has(cell): continue
			var d := int(distance[cell])
			if d < nearest_distance or (d == nearest_distance and str(entity["entity_id"]) < str(nearest.get("entity_id","~"))): nearest = entity; nearest_distance = d
		if nearest.is_empty(): return []
		var row := _row(state,card,actor,source,bonus)
		row["choice_id"] = "invite:"+str(nearest["entity_id"]); row["target_cell_id"] = nearest["road_cell_id"]; row["distance"] = nearest_distance
		_entity(row,nearest,adapter)
		row["remaining_after"] = nearest["remaining_move_gates"]
		var old: Dictionary = adapter.attached(state,actor)
		row["replaced_entity_id"] = str(old.get("entity_id",""))
		row["replaced_profile_id"] = str(old.get("profile_id",""))
		row["replaced_display_name"] = str(adapter.lifecycle._profiles.get(old.get("profile_id",""),{}).get("display_name",""))
		row["description"] = "邀请最近的%s陪伴，保留剩余%d次行走；角色不会移动，同一实体的首次相遇效果只执行一次。" % [row["display_name"],int(row["remaining_after"])]
		if not old.is_empty(): row["description"] += "%s将结束本次到访。" % row["replaced_display_name"]
		if int(nearest["remaining_move_gates"]) <= 0: _deny(row,"最近的神明已无可用陪伴次数，不改选其他神明")
		if nearest["canonical_identity_id"] in state["divine_state"]["playable_ids"]: _deny(row,"最近实体身份不能作为来访神明")
		result.append(row)
	else:
		for seat in 4:
			if state["players"][seat]["bankrupt"]: continue
			if card == "DISMISS_GOD":
				var entity: Dictionary = adapter.attached(state,seat)
				if entity.is_empty(): continue
				var row := _row(state,card,seat,source,bonus)
				row["choice_id"] = "dismiss:%d:%s" % [seat,entity["entity_id"]]; _entity(row,entity,adapter)
				row["description"] = "送走%s身上的%s；其他控制状态保持不变。" % [row["player_id"],row["display_name"]]
				_range(row,distance); result.append(row)
			else:
				var control: Dictionary = state["control_state"]["players"][str(seat)]
				for effect in ["STAY","TURTLE","MENTAL"]:
					var count := (1 if control["stay_pending"] else 0) if effect == "STAY" else int(control["turtle_remaining"])
					var mental := Mental.status(state,seat)
					if effect == "MENTAL": count = int(mental["remaining_move_gates"])
					if count <= 0: continue
					var row := _row(state,card,seat,source,bonus)
					row["choice_id"] = "recover:%d:%s" % [seat,effect]; row["effect_id"] = effect; row["remaining_before"] = count
					row["display_name"] = "停留" if effect == "STAY" else "乌龟"
					row["description"] = "只解除%s的%s；神明与其他状态不变，不补回已使用的行走机会。" % [row["player_id"],row["display_name"]]
					if effect == "MENTAL":
						row["display_name"] = Mental.NAMES.get(mental["kind"],"精神状态"); row["mental_kind_before"] = mental["kind"]; row["description"] = "解除%s的%s；其他控制和神明不变，不补回已用行走机会。" % [row["player_id"],row["display_name"]]
					_range(row,distance)
					if row["relation"] == "ENEMY": _deny(row,"恢复只能用于自己或活跃队友")
					result.append(row)
	return result

static func _row(state: Dictionary, card: String, seat: int, source: String, bonus: int) -> Dictionary:
	var actor := int(state["current_player_index"])
	return {"choice_id":"","target_seat":seat,"player_id":state["players"][seat]["player_id"],"relation":"SELF" if seat == actor else ("TEAM" if state["match_mode"] == "TEAM_2V2" and state["team_ids"][seat] == state["team_ids"][actor] else "ENEMY"),"entity_id":"","generation":0,"profile_id":"","display_name":"","effect_id":"","remaining_before":0,"remaining_after":0,"distance":-1,"range_kind":"MAPWIDE" if card == "DIVINE_FAVOR" else ("NEAREST_FINITE" if card == "INVITE_GOD" else "FINITE_SELECTION"),"base_edges":0 if card in ["INVITE_GOD","DIVINE_FAVOR"] else 5,"effective_edges":0 if card in ["INVITE_GOD","DIVINE_FAVOR"] else 5+bonus,"bonus_edges":bonus,"from_cell_id":source,"target_cell_id":state["players"][seat]["current_cell_id"],"legal":true,"ok":true,"reason":"","description":"","replaced_entity_id":"","replaced_profile_id":"","replaced_display_name":"","old_host":-1,"new_host":actor,"mental_kind_before":"","mental_kind_after":""}

static func _entity(row: Dictionary, entity: Dictionary, adapter) -> void:
	for key in ["entity_id","generation","profile_id"]: row[key] = entity[key]
	row["display_name"] = adapter.lifecycle._profiles[entity["profile_id"]]["display_name"]
	row["remaining_before"] = entity["remaining_move_gates"]

static func _range(row: Dictionary, distances_by_cell: Dictionary) -> void:
	row["distance"] = int(distances_by_cell.get(str(row["target_cell_id"]),-1))
	if int(row["distance"]) < 0 or int(row["distance"]) > int(row["effective_edges"]): _deny(row,"超出可选道路范围")

static func _deny(row: Dictionary, reason: String) -> void:
	row["legal"] = false; row["ok"] = false; row["reason"] = reason

static func version(state: Dictionary, row: Dictionary, card: String) -> String:
	var public_players: Array = []
	for player in state["players"]: public_players.append([player["current_cell_id"],player["bankrupt"]])
	return JSON.stringify([state["day"],state["current_player_index"],card,row,public_players,state["match_mode"],state["team_ids"],state["divine_state"]["entities"],state["control_state"]["players"],state["control_state"]["last_gate_keys"],state.get("mental_state",{})])

static func emit(state: Dictionary, actor: int, card: String, row: Dictionary, outcome: String, divine_event_ids: Array=[], command_id: String="") -> void:
	var s: Dictionary = state["utility_state"]; s["event_seq"] += 1
	var event := {"id":s["event_seq"],"kind":"UTILITY_CARD_RESULT","actor_seat":actor,"card_id":card,"card_name":NAMES[card],"outcome":outcome,"description":"本次用牌失败，已消耗卡牌与一次用牌机会。" if outcome == "FIZZLED" else row["description"]}
	for key in EVENT_FIELDS: event[key] = row[key]
	if outcome == "FIZZLED": event["remaining_after"] = row["remaining_before"]
	event["command_id"] = command_id
	event["divine_event_ids"] = divine_event_ids.duplicate()
	s["events"].append(event)
	while s["events"].size() > 64: s["events"].pop_front()

static func validate(state: Dictionary) -> bool:
	var s: Variant = state.get("utility_state")
	if not s is Dictionary or s.get("schema") != SCHEMA or not s.get("receipts") is Dictionary or not s.get("events") is Array or s["events"].size() > 64: return false
	for key in ["command_seq","event_seq"]:
		if not s.get(key) is int or s[key] < 0 or s[key] > 1000000: return false
	for token in s["receipts"]:
		if not token is String or not token.begins_with("utility:"): return false
		var number: String = token.trim_prefix("utility:")
		if not number.is_valid_int() or int(number) < 1 or int(number) > s["command_seq"]: return false
		var receipt: Variant = s["receipts"][token]
		if not receipt is Dictionary or not receipt.get("payload") is Array or receipt["payload"].size() != 3 or receipt.get("outcome") not in ["COMMITTED","FIZZLED"] or not receipt.get("version") is String: return false
		var payload: Array = receipt["payload"]
		if not payload[0] is int or payload[0] < 0 or payload[0] > 3 or payload[1] not in CARDS or not payload[2] is String: return false
	if s["event_seq"] != s["receipts"].size() or s["events"].size() != mini(64,int(s["event_seq"])): return false
	var previous: int = int(s["event_seq"])-int(s["events"].size())
	for event in s["events"]:
		if not event is Dictionary or not event.get("id") is int or event["id"] != previous+1 or event["id"] > s["event_seq"] or event.get("kind") != "UTILITY_CARD_RESULT" or event.get("card_id") not in CARDS or event.get("outcome") not in ["COMMITTED","FIZZLED"]: return false
		for key in event:
			if key not in EVENT_FIELDS and key not in ["id","kind","actor_seat","card_id","card_name","outcome","description","divine_event_ids","command_id"]: return false
		for key in ["actor_seat","target_seat"]:
			if not event.get(key) is int or event[key] < 0 or event[key] > 3: return false
		for key in ["description","card_name","choice_id","display_name","entity_id","effect_id"]:
			if not event.get(key) is String: return false
		if not event.get("command_id") is String or not s["receipts"].has(event["command_id"]): return false
		var receipt: Dictionary = s["receipts"][event["command_id"]]
		if receipt["payload"] != [event["actor_seat"],event["card_id"],event["choice_id"]] or receipt["outcome"] != event["outcome"]: return false
		if not event.get("divine_event_ids") is Array: return false
		for id in event["divine_event_ids"]:
			if not id is int or id < 1 or id > int(state["divine_schedule"]["event_seq"]): return false
		previous = event["id"]
	return true
