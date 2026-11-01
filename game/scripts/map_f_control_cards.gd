extends RefCounted

## Public-board-only control rules; no hand, money, hidden deck or random reads.
const Mental = preload("res://scripts/map_f_mental_state.gd")
const CARDS := ["TURTLE","REVERSE","STAY","HIBERNATE","SLEEPWALK"]
const NAMES := {"TURTLE":"乌龟","REVERSE":"转向","STAY":"停留","HIBERNATE":"冬眠","SLEEPWALK":"梦游"}
const SCHEMA := "map-f-controls/1"

static func empty_player() -> Dictionary:
	return {"turtle_remaining":0,"stay_pending":false,"reverse_next_cell_id":"","reverse_previous_cell_id":""}

static func initialize(state: Dictionary) -> void:
	var players := {}; var keys := {}
	for seat in 4: players[str(seat)] = empty_player(); keys[str(seat)] = ""
	state["control_state"] = {"schema":SCHEMA,"players":players,"active_gate":{},"last_gate_keys":keys,"command_seq":0,"receipts":{},"event_seq":0,"events":[],"super_edge":{}}

static func status(state: Dictionary, seat: int) -> Dictionary:
	return Dictionary(state.get("control_state",{}).get("players",{}).get(str(seat),empty_player())).duplicate(true)

static func heading_for_edge(graph, cell: String, next: String) -> Dictionary:
	var incoming: Array[String] = graph.get_allowed_neighbors(cell); incoming.sort()
	for previous in incoming:
		if next in graph.get_next_cells(cell,previous): return {"next_cell_id":next,"previous_cell_id":previous}
	return {}

static func edges(graph, player: Dictionary) -> Array:
	var next_ids: Array = []
	var cell := str(player["current_cell_id"])
	for previous in graph.get_allowed_neighbors(cell):
		for next in graph.get_next_cells(cell,previous):
			if next not in next_ids: next_ids.append(next)
	next_ids.sort()
	return next_ids

static func preview(state: Dictionary, graph, card: String, target: int, martial: bool) -> Dictionary:
	var actor := int(state["current_player_index"])
	var result := {"ok":false,"legal":false,"reason":"","description":"","card_id":card,"seat":target,"target_seat":target,"player_id":"","relation":"ENEMY","distance":-1,"effective_edges":8 if martial else 5,"base_edges":5,"bonus_edges":3 if martial else 0,"remaining_before":0,"remaining_after":0,"from_cell_id":"","next_cell_id":"","previous_cell_id":"","range_kind":"MAPWIDE" if card == "HIBERNATE" else "FINITE_SELECTION","mental_kind_before":"","mental_kind_after":"","replaces_mental":false}
	if card not in CARDS or target < 0 or target >= 4: result["reason"] = "目标无效"; return result
	var p: Dictionary = state["players"][target]; var control := status(state,target)
	result["player_id"] = p["player_id"]; result["from_cell_id"] = p["current_cell_id"]
	result["relation"] = "SELF" if target == actor else ("TEAM" if state.get("match_mode") == "TEAM_2V2" and state["team_ids"][target] == state["team_ids"][actor] else "ENEMY")
	if card == "HIBERNATE": result["effective_edges"] = 0; result["base_edges"] = 0; result["bonus_edges"] = 0
	var from := str(state["players"][actor]["current_cell_id"]); var distances := {from:0}; var queue: Array[String] = [from]; var cursor := 0
	while cursor < queue.size():
		var cell := queue[cursor]; cursor += 1
		if card != "HIBERNATE" and int(distances[cell]) >= int(result["effective_edges"]): continue
		for next in graph.get_allowed_neighbors(cell):
			if not distances.has(next): distances[next] = int(distances[cell])+1; queue.append(next)
	result["distance"] = int(distances.get(str(p["current_cell_id"]),-1))
	if bool(p["bankrupt"]): result["reason"] = "该角色已破产"; return result
	if int(result["distance"]) < 0: result["reason"] = "超出可选范围"; return result
	var forced := int(state["card_effect_state"].get("forced_die",0))
	var forced_kind := str(state["divine_schedule"]["effect_runtime"].get("forced_move_kind",""))
	if card in Mental.KINDS:
		var mental := Mental.status(state,target)
		result["mental_kind_before"] = mental["kind"]; result["mental_kind_after"] = card
		result["remaining_before"] = mental["remaining_move_gates"]; result["remaining_after"] = 2
		result["replaces_mental"] = not str(mental["kind"]).is_empty() and mental["kind"] != card
		if card == "SLEEPWALK" and result["relation"] != "ENEMY": result["reason"] = "梦游只能用于活跃敌方"; return result
		if mental["kind"] == card and int(mental["remaining_move_gates"]) >= 2: result["reason"] = "已有同种状态2次，无法再增加"; return result
		if card == "HIBERNATE" and target == actor and forced > 0: result["reason"] = "已确认骰子行走，不能令自己冬眠"; return result
		result["description"] = "接下来2次正常移动机会处于%s，暂停主动用牌、免费卡和自愿经营；租金与被动效果仍结算。" % NAMES[card]
		result["description"] += "不行走、不重复结算脚下地块。" if card == "HIBERNATE" else "正常掷骰，岔路自动按固定道路顺序选择。"
	elif card == "TURTLE":
		result["remaining_before"] = control["turtle_remaining"]; result["remaining_after"] = 3
		if int(control["turtle_remaining"]) >= 3: result["reason"] = "乌龟已有3次，无法再增加"; return result
		if target == actor and forced > 0 and (forced > 1 or forced_kind != "SUPER_DIE"): result["reason"] = "已确认的骰子行走会失效，不能对自己使用"; return result
		result["description"] = "接下来3次正常行走最多走1步；剩余次数取较大值，不叠加。"
	elif card == "STAY":
		result["remaining_before"] = 1 if control["stay_pending"] else 0; result["remaining_after"] = 1
		if control["stay_pending"]: result["reason"] = "已有一次尚未生效的停留"; return result
		if target == actor and forced > 0: result["reason"] = "已确认骰子行走，不能再令自己停留"; return result
		result["description"] = "跳过下一次正常行走；不会重复结算脚下地块。"
	else:
		var next := str(p["previous_cell_id"])
		if not str(control["reverse_next_cell_id"]).is_empty(): next = str(control["reverse_previous_cell_id"])
		var plan := heading_for_edge(graph,str(p["current_cell_id"]),next)
		if plan.is_empty() or next == control["reverse_next_cell_id"]: result["reason"] = "此处没有合法的反向道路"; return result
		result.merge(plan,true); result["remaining_after"] = 1
		result["description"] = "下一次行走先沿反向道路出发；当前位置不变。"
	result["ok"] = true; result["legal"] = true
	return result

static func version(state: Dictionary, card: String, target: int, preview: Dictionary) -> String:
	# Include only facts that can invalidate this public preview, never hidden hands.
	var positions: Array = []
	for p in state["players"]: positions.append([p["current_cell_id"],p["previous_cell_id"],p["bankrupt"]])
	return JSON.stringify([state["day"],state["current_player_index"],card,target,positions,state["match_mode"],state["team_ids"],state["control_state"]["players"],state.get("mental_state",{}),state["card_effect_state"].get("forced_die",0),preview])

static func commit(state: Dictionary, card: String, target: int, preview: Dictionary) -> void:
	var p: Dictionary = state["control_state"]["players"][str(target)]
	if card in Mental.KINDS: Mental.apply(state,target,card)
	elif card == "TURTLE": p["turtle_remaining"] = maxi(3,int(p["turtle_remaining"]))
	elif card == "STAY": p["stay_pending"] = true
	else:
		p["reverse_next_cell_id"] = preview["next_cell_id"]; p["reverse_previous_cell_id"] = preview["previous_cell_id"]
		state["players"][target]["previous_cell_id"] = preview["previous_cell_id"]

static func can_begin(state: Dictionary) -> bool:
	var seat := int(state["current_player_index"])
	return state["control_state"]["active_gate"].is_empty() and state["control_state"]["last_gate_keys"][str(seat)] != "%d:%d" % [int(state["day"]),seat]

static func begin_gate(state: Dictionary) -> Dictionary:
	var seat := int(state["current_player_index"]); var p: Dictionary = state["control_state"]["players"][str(seat)]
	var key := "%d:%d" % [int(state["day"]),seat]
	var gate := {"seat":seat,"key":key,"turtle_active":int(p["turtle_remaining"])>0,"skipped":bool(p["stay_pending"])}
	if gate["turtle_active"]: p["turtle_remaining"] -= 1
	p["stay_pending"] = false
	state["control_state"]["last_gate_keys"][str(seat)] = key; state["control_state"]["active_gate"] = gate
	return gate.duplicate(true)

static func finish_gate(state: Dictionary) -> void:
	state["control_state"]["active_gate"] = {}

static func clear_heading(state: Dictionary, seat: int) -> void:
	state["control_state"]["players"][str(seat)]["reverse_next_cell_id"] = ""
	state["control_state"]["players"][str(seat)]["reverse_previous_cell_id"] = ""

static func emit(state: Dictionary, kind: String, actor: int, target: int, card: String, description: String, extra: Dictionary={}) -> void:
	var s: Dictionary = state["control_state"]; s["event_seq"] += 1
	var event := {"id":s["event_seq"],"kind":kind,"actor_seat":actor,"target_seat":target,"card_id":card,"display_name":NAMES.get(card,card),"description":description}
	event.merge(extra,true); s["events"].append(event)
	while s["events"].size() > 64: s["events"].pop_front()

static func validate(state: Dictionary, graph) -> bool:
	var s: Variant = state.get("control_state")
	if not s is Dictionary or s.get("schema") != SCHEMA: return false
	for key in ["players","active_gate","last_gate_keys","receipts","super_edge"]:
		if not s.get(key) is Dictionary: return false
	for key in ["command_seq","event_seq"]:
		if not s.get(key) is int or s[key] < 0 or s[key] > 1000000: return false
	if s["players"].size() != 4 or s["last_gate_keys"].size() != 4: return false
	for seat in 4:
		var p: Variant = s["players"].get(str(seat))
		if not p is Dictionary or p.size() != 4 or not p.get("turtle_remaining") is int or p["turtle_remaining"] < 0 or p["turtle_remaining"] > 3 or not p.get("stay_pending") is bool: return false
		for key in ["reverse_next_cell_id","reverse_previous_cell_id"]:
			if not p.get(key) is String: return false
		if p["reverse_next_cell_id"].is_empty() != p["reverse_previous_cell_id"].is_empty(): return false
		if not p["reverse_next_cell_id"].is_empty():
			var player: Dictionary = state["players"][seat]
			if player["previous_cell_id"] != p["reverse_previous_cell_id"] or p["reverse_next_cell_id"] not in graph.get_next_cells(player["current_cell_id"],p["reverse_previous_cell_id"]): return false
		if state["players"][seat]["bankrupt"] and p != empty_player(): return false
		if seat == int(state["current_player_index"]) and bool(p["stay_pending"]) and int(state["card_effect_state"].get("forced_die",0)) > 0: return false
		var gate_key: Variant = s["last_gate_keys"].get(str(seat))
		if not gate_key is String: return false
		if not gate_key.is_empty():
			var parts: PackedStringArray = gate_key.split(":")
			if parts.size() != 2 or not parts[0].is_valid_int() or parts[1] != str(seat) or int(parts[0]) < 1 or int(parts[0]) > int(state["day"]): return false
			if seat == int(state["current_player_index"]) and state["phase"] == "ROLL_DIE" and int(parts[0]) == int(state["day"]): return false
	if not s["active_gate"].is_empty():
		var gate: Dictionary = s["active_gate"]
		if state["phase"] not in ["WAIT_ROUTE_CHOICE","RESOLVE_FINAL_LANDING"] or gate.get("seat") != state["current_player_index"] or gate.get("key") != s["last_gate_keys"][str(state["current_player_index"])] or not gate.get("turtle_active") is bool or not gate.get("skipped") is bool: return false
	if state["phase"] == "ROLL_DIE" and state["divine_schedule"]["effect_runtime"].get("forced_move_kind") == "SUPER_DIE" and int(s["players"][str(state["current_player_index"])]["turtle_remaining"]) > 0 and s["super_edge"].is_empty(): return false
	if not s["super_edge"].is_empty():
		var plan: Dictionary = s["super_edge"]; var player: Dictionary = state["players"][int(state["current_player_index"]) ]
		if state["phase"] != "ROLL_DIE" or int(state["card_effect_state"].get("forced_die",0)) != 1 or state["divine_schedule"]["effect_runtime"].get("forced_move_kind") != "SUPER_DIE": return false
		if not plan.get("next_cell_id") is String or not plan.get("previous_cell_id") is String or plan["next_cell_id"] not in graph.get_next_cells(player["current_cell_id"],plan["previous_cell_id"]): return false
	for token in s["receipts"]:
		var receipt: Variant = s["receipts"][token]
		if not token is String or token.is_empty() or not receipt is Dictionary or not receipt.get("payload") is Array or receipt.get("outcome") not in ["COMMITTED","FIZZLED"]: return false
	if not s.get("events") is Array or s["events"].size() > 64: return false
	var previous := 0
	for event in s["events"]:
		if not event is Dictionary or not event.get("id") is int or event["id"] <= previous or event["id"] > s["event_seq"]: return false
		for field in event:
			if field not in ["id","kind","actor_seat","target_seat","card_id","display_name","description","remaining_before","remaining_after","next_cell_id","steps","skipped","outcome","effective_edges","relation","range_kind","mental_kind_before","mental_kind_after","replaces_mental"]: return false
		for field in ["kind","card_id","display_name","description"]:
			if not event.get(field) is String: return false
		for field in ["actor_seat","target_seat"]:
			if not event.get(field) is int or event[field] < 0 or event[field] > 3: return false
		previous = event["id"]
	return true
