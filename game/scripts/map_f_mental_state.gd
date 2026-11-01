extends RefCounted

const SCHEMA := "map-f-mental/1"
const KINDS := ["HIBERNATE","SLEEPWALK"]
const NAMES := {"HIBERNATE":"冬眠","SLEEPWALK":"梦游"}

static func initialize(state: Dictionary) -> void:
	var players := {}
	for seat in 4: players[str(seat)] = {"kind":"","remaining_move_gates":0,"generation":0}
	state["mental_state"] = {"schema":SCHEMA,"players":players,"active_gate":{},"path_decisions":[],"visual_path":[]}

static func status(state: Dictionary, seat: int) -> Dictionary:
	var s: Dictionary = state.get("mental_state",{})
	var p: Dictionary = s.get("players",{}).get(str(seat),{"kind":"","remaining_move_gates":0,"generation":0})
	var gate: Dictionary = s.get("active_gate",{})
	var latched: bool = gate.get("seat",-1) == seat and not str(gate.get("kind","")).is_empty()
	var effective: String = str(gate["kind"]) if latched else str(p["kind"])
	var result := p.duplicate(true)
	result.merge({"gate_active":latched,"latched_kind":str(gate.get("kind","")) if latched else "","latched_generation":int(gate.get("generation",0)) if latched else 0,"denies_active":not effective.is_empty(),"denies_reaction":not effective.is_empty(),"denies_voluntary":not effective.is_empty(),"skip_movement":effective == "HIBERNATE","auto_route":effective == "SLEEPWALK","auto_bypass_services":not effective.is_empty()},true)
	return result

static func apply(state: Dictionary, seat: int, kind: String) -> void:
	var p: Dictionary = state["mental_state"]["players"][str(seat)]
	p["generation"] += 1; p["kind"] = kind; p["remaining_move_gates"] = 2

static func clear(state: Dictionary, seat: int) -> void:
	var p: Dictionary = state["mental_state"]["players"][str(seat)]
	p["kind"] = ""; p["remaining_move_gates"] = 0
	if state["mental_state"]["active_gate"].get("seat",-1) == seat: state["mental_state"]["active_gate"] = {}

static func begin_gate(state: Dictionary, origin_previous_cell_id := "") -> void:
	var seat := int(state["current_player_index"]); var s: Dictionary = state["mental_state"]; var p: Dictionary = s["players"][str(seat)]
	s["path_decisions"] = []; s["visual_path"] = []
	if origin_previous_cell_id.is_empty(): origin_previous_cell_id = state["players"][seat]["previous_cell_id"]
	s["active_gate"] = {"seat":seat,"key":state["control_state"]["last_gate_keys"][str(seat)],"kind":p["kind"],"generation":p["generation"],"debt_paid":false,"bypassed":false,"origin_previous_cell_id":origin_previous_cell_id}
	if not str(p["kind"]).is_empty(): p["remaining_move_gates"] -= 1

static func finish_gate(state: Dictionary) -> void:
	var s: Dictionary = state["mental_state"]; var gate: Dictionary = s["active_gate"]
	if not gate.is_empty():
		var p: Dictionary = s["players"][str(gate["seat"])]
		if gate["generation"] == p["generation"] and not str(p["kind"]).is_empty() and int(p["remaining_move_gates"]) == 0:
			emit(state,"MENTAL_EXPIRED",int(gate["seat"]),str(p["kind"]),"%s结束，已恢复清醒。" % NAMES[p["kind"]])
			p["kind"] = ""
	s["active_gate"] = {}

static func emit(state: Dictionary, kind: String, seat: int, card: String, description: String) -> void:
	var events: Dictionary = state["control_state"]; events["event_seq"] += 1
	events["events"].append({"id":events["event_seq"],"kind":kind,"actor_seat":seat,"target_seat":seat,"card_id":card,"display_name":NAMES.get(card,card),"description":description})
	while events["events"].size() > 64: events["events"].pop_front()

static func choose_route(state: Dictionary, graph, movement) -> String:
	var options: Array[String] = movement.get_route_options(); options.sort()
	if options.is_empty(): return ""
	# This Map F graph has stable cell IDs rather than a separate edge table.
	# Directed edge identity is source>destination; equal-source ordering is exact.
	var p: Dictionary = movement.snapshot(); var chosen: String = options[0]
	state["mental_state"]["path_decisions"].append({"from":p["current_cell_id"],"previous":p["previous_cell_id"],"next":chosen,"edge_id":str(p["current_cell_id"])+">"+chosen})
	return chosen

static func validate(state: Dictionary, graph) -> bool:
	var s: Variant = state.get("mental_state")
	if not s is Dictionary or s.size() != 5 or s.get("schema") != SCHEMA or not s.get("players") is Dictionary or s["players"].size() != 4 or not s.get("active_gate") is Dictionary or not s.get("path_decisions") is Array or not s.get("visual_path") is Array: return false
	var gate: Dictionary = s["active_gate"]
	for seat in 4:
		var p: Variant = s["players"].get(str(seat))
		if not p is Dictionary or p.size() != 3 or p.get("kind") not in ["","HIBERNATE","SLEEPWALK"]: return false
		for key in ["generation","remaining_move_gates"]:
			if not p.get(key) is int or p[key] < 0 or p[key] > (2 if key == "remaining_move_gates" else 1000000): return false
		if p["kind"].is_empty() and p["remaining_move_gates"] != 0: return false
		if not p["kind"].is_empty() and (p["generation"] == 0 or (p["remaining_move_gates"] == 0 and (gate.get("seat") != seat or gate.get("kind") != p["kind"] or gate.get("generation") != p["generation"]))): return false
		if state["players"][seat]["bankrupt"] and not p["kind"].is_empty(): return false
		if seat == int(state["current_player_index"]) and p["kind"] == "HIBERNATE" and int(state["card_effect_state"].get("forced_die",0)) > 0: return false
	if not gate.is_empty():
		if gate.size() != 7 or state["phase"] not in ["WAIT_ROUTE_CHOICE","RESOLVE_FINAL_LANDING"] or gate.get("seat") != state["current_player_index"]: return false
		var seat := int(gate["seat"]); var control: Dictionary = state["control_state"]["active_gate"]; var p: Dictionary = s["players"][str(seat)]
		if control.get("seat") != seat or control.get("key") != gate.get("key") or gate.get("kind") != p["kind"] or gate.get("generation") != p["generation"] or not gate.get("debt_paid") is bool or not gate.get("bypassed") is bool: return false
		# Payment and landing completion are one synchronous transaction. There is
		# no persisted interval in which debt_paid may be true but landing pending.
		if gate["debt_paid"]: return false
		if not gate.get("origin_previous_cell_id") is String or gate["origin_previous_cell_id"] not in graph.get_allowed_neighbors(state["players"][seat]["current_cell_id"]): return false
	if s["path_decisions"].size() > 12 or s["visual_path"].size() > 13: return false
	for d in s["path_decisions"]:
		if not d is Dictionary or d.size() != 4: return false
		for key in ["from","previous","next","edge_id"]:
			if not d.get(key) is String: return false
		var options: Array[String] = graph.get_next_cells(d["from"],d["previous"]); options.sort()
		if options.is_empty() or d["next"] != options[0] or d["edge_id"] != d["from"]+">"+d["next"]: return false
	for i in s["visual_path"].size():
		var cell: Variant = s["visual_path"][i]
		if not cell is String or not graph.get_cell(cell).get("walkable",false): return false
		if i > 0 and cell not in graph.get_allowed_neighbors(s["visual_path"][i-1]): return false
	return true
