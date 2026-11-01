extends RefCounted

const Lifecycle = preload("res://scripts/map_f_divine_lifecycle.gd")
const Effects = preload("res://scripts/map_f_divine_effects.gd")
const PROFILES := ["WEALTH","POVERTY","FORTUNE","DECLINE","ANGEL","DEMON","LAND","CONFUSION","MARTIAL","FEROCITY"]
const NAMES := {"陈千语":"ef:chen","佩丽卡":"ef:perlica","提弗洛斯":"ef:typhoeus","管理员":"ef:endministrator"}
const PUBLIC_EVENT_FIELDS := ["id","kind","profile_id","display_name","seat","description","remaining_move_gates","cash_changes","effect_status","card_loss_count","entity_id","canonical_identity_id","generation","road_cell_id","reason","effects_applied","property_changes","card_result","movement_result","range_info"]
var lifecycle = Lifecycle.new()
var _graph

func prepare(graph, match_state: Dictionary) -> Dictionary:
	_graph = graph
	var identities: Array = []
	for index in match_state["players"].size():
		var id := str(match_state["players"][index]["player_id"])
		identities.append(NAMES.get(id, id if id.begins_with("ef:") else "ef:test-seat-%d" % index))
	return lifecycle.prepare(graph, identities)

func initialize(match_state: Dictionary, legacy := false) -> bool:
	var prepared := prepare(_graph, match_state)
	if not prepared["ok"]: return false
	match_state["divine_state"] = prepared["state"]
	match_state["divine_events"] = []
	match_state["divine_schedule"] = _new_schedule(int(match_state["seed"]), int(match_state["day"]) if legacy else 0)
	return true

func _new_schedule(seed: int, legacy_day: int) -> Dictionary:
	var order: Array = PROFILES.duplicate(); var rng := RandomNumberGenerator.new(); rng.seed = seed
	for index in range(order.size()-1, 0, -1):
		var other := rng.randi_range(0,index); var temp: Variant = order[index]; order[index] = order[other]; order[other] = temp
	var tickets: Array = []
	for index in 12:
		var profile := str(order[index]) if index < 10 else ("WEALTH" if index == 10 else "FEROCITY")
		var earliest := int(index / 2) + 1 if index < 10 else 8
		tickets.append({"ticket_id":"ticket:%d" % index,"profile_id":profile,"earliest_day":earliest,"deadline_day":earliest+4,"status":"LEGACY_SKIPPED" if earliest <= legacy_day else "PENDING","spawned_day":0,"entity_id":""})
	return {"schema":"map-f-divine-schedule/2","seed":seed,"profile_order":order,"tickets":tickets,"day_counts":{},"legacy_day":legacy_day,"last_checked_day":legacy_day,"command_seq":0,"event_seq":0,"notices":{},"effect_runtime":_empty_runtime()}

func _empty_runtime() -> Dictionary:
	return {"active_turn_key":"","active_used":0,"fizzle_index":0,"heading_index":0,"forced_move_kind":"","landing_context":{}}

func migrate_effect_runtime(match_state: Dictionary) -> void:
	var schedule: Dictionary=match_state.get("divine_schedule",{})
	if schedule.get("schema")=="map-f-divine-schedule/1":
		schedule["schema"]="map-f-divine-schedule/2"; schedule["effect_runtime"]=_empty_runtime()
		if int(match_state.get("card_effect_state",{}).get("forced_die",0))>0: schedule["effect_runtime"]["forced_move_kind"]="LEGACY_FORCED"

func validate(match_state: Dictionary) -> bool:
	if not match_state.get("divine_state") is Dictionary or not match_state.get("divine_schedule") is Dictionary or not match_state.get("divine_events") is Array: return false
	if not lifecycle.validate_state(match_state["divine_state"])["ok"]: return false
	var schedule: Dictionary = match_state["divine_schedule"]
	var runtime: Variant=schedule.get("effect_runtime")
	if not runtime is Dictionary or not runtime.get("active_turn_key") is String or not runtime.get("forced_move_kind") is String or runtime["forced_move_kind"] not in ["","REMOTE_DIE","SUPER_DIE","LEGACY_FORCED"] or not runtime.get("landing_context") is Dictionary: return false
	for key in ["active_used","fizzle_index","heading_index"]:
		if not runtime.get(key) is int or runtime[key]<0 or runtime[key]>1000000: return false
	if runtime["active_used"]>2: return false
	if str(match_state["phase"]) in ["ROLL_DIE","END_TURN","TURN_START_CARD_WINDOW","MATCH_FINISHED"] and not runtime["landing_context"].is_empty(): return false
	for key in ["legacy_day","last_checked_day","command_seq","event_seq"]:
		if not schedule.get(key) is int or int(schedule[key]) < 0 or int(schedule[key]) > 1000000: return false
	if schedule["legacy_day"] > match_state["day"] or schedule["last_checked_day"] > match_state["day"]: return false
	var expected := _new_schedule(int(match_state["seed"]), int(schedule["legacy_day"]))
	for key in ["schema","seed","profile_order"]:
		if schedule.get(key) != expected[key]: return false
	if not schedule.get("tickets") is Array or schedule["tickets"].size() != 12 or not schedule.get("day_counts") is Dictionary or not schedule.get("notices") is Dictionary: return false
	var counts := {}; var spawned := {}
	for index in 12:
		var ticket: Variant = schedule["tickets"][index]
		if not ticket is Dictionary: return false
		for key in ["ticket_id","profile_id","earliest_day","deadline_day"]:
			if ticket.get(key) != expected["tickets"][index][key]: return false
		if ticket.get("status") not in ["PENDING","SPAWNED","EXPIRED","LEGACY_SKIPPED"] or not ticket.get("spawned_day") is int or not ticket.get("entity_id") is String: return false
		if ticket["status"] == "SPAWNED":
			var entity: Dictionary = match_state["divine_state"]["entities"].get(ticket["entity_id"], {})
			if entity.is_empty() or entity["profile_id"] != ticket["profile_id"] or spawned.has(ticket["entity_id"]): return false
			spawned[ticket["entity_id"]] = true
			if ticket["spawned_day"] < ticket["earliest_day"] or ticket["spawned_day"] > ticket["deadline_day"] or ticket["spawned_day"] > match_state["day"]: return false
			var key := str(ticket["spawned_day"]); counts[key] = int(counts.get(key,0))+1
			if counts[key] > 2: return false
		else:
			if ticket["spawned_day"] != 0 or not ticket["entity_id"].is_empty(): return false
			if ticket["status"] == "LEGACY_SKIPPED" and ticket["earliest_day"] > schedule["legacy_day"]: return false
			if ticket["status"] == "EXPIRED" and match_state["day"] <= ticket["deadline_day"]: return false
	if counts != schedule["day_counts"] or spawned.size() != match_state["divine_state"]["entities"].size(): return false
	for token in match_state["divine_state"]["receipts"]:
		var parts: PackedStringArray = str(token).split(":")
		if parts.size()==2 and parts[0] in ["entry","gate","end","bankrupt"]:
			if not parts[1].is_valid_int() or int(parts[1]) < 1 or int(parts[1]) > int(schedule["command_seq"]): return false
	for key in schedule["notices"]:
		if not key is String or schedule["notices"][key] != true: return false
	var gates: Dictionary = match_state["divine_state"]["active_gates"]
	if str(match_state["phase"]) in ["ROLL_DIE","END_TURN","TURN_START_CARD_WINDOW","MATCH_FINISHED"] and not gates.is_empty(): return false
	for key in gates:
		if int(key) != int(match_state["current_player_index"]): return false
	for entity in match_state["divine_state"]["entities"].values():
		if not entity["retired"] and int(entity["attached_seat"]) >= 0 and match_state["players"][entity["attached_seat"]]["bankrupt"]: return false
	var events: Array = match_state["divine_events"]; var previous := 0
	if events.size() > 64: return false
	for event in events:
		if not event is Dictionary or not event.get("id") is int or event["id"] <= previous or event["id"] > schedule["event_seq"]: return false
		for field in event:
			if field not in PUBLIC_EVENT_FIELDS: return false
		for key in ["kind","profile_id","display_name","description"]:
			if not event.get(key) is String: return false
		if event["profile_id"] not in PROFILES or not event.get("seat") is int or event["seat"] < -1 or event["seat"] > 3 or not event.get("remaining_move_gates") is int or event["remaining_move_gates"] < 0 or event["remaining_move_gates"] > 3 or not event.get("cash_changes") is Array: return false
		for change in event["cash_changes"]:
			if not change is Dictionary: return false
			for key in ["seat","before","after","delta"]:
				if not change.get(key) is int: return false
			if change["seat"] < 0 or change["seat"] > 3 or change["before"] < 0 or change["after"] < 0 or change["after"] - change["before"] != change["delta"]: return false
		previous = event["id"]
	if previous != schedule["event_seq"]: return false
	return true

func tick_day(match_state: Dictionary) -> bool:
	var day := int(match_state["day"]); var schedule: Dictionary = match_state["divine_schedule"]
	schedule["last_checked_day"] = day
	for ticket in schedule["tickets"]:
		if ticket["status"] != "PENDING" or day < ticket["earliest_day"]: continue
		if day > ticket["deadline_day"]: ticket["status"] = "EXPIRED"; continue
		if int(schedule["day_counts"].get(str(day),0)) >= 2: continue
		var result: Dictionary = lifecycle.spawn(match_state["divine_state"],ticket["profile_id"],ticket["ticket_id"])
		if not result["ok"]:
			if result["error"] in ["LIVE_CAP_EXCEEDED","PROFILE_ALREADY_LIVE"]: continue
			return false
		if not _consume(match_state,result): return false
		ticket["status"] = "SPAWNED"; ticket["spawned_day"] = day; ticket["entity_id"] = result["events"][0]["entity_id"]
		schedule["day_counts"][str(day)] = int(schedule["day_counts"].get(str(day),0))+1
	return true

func begin_gate(match_state: Dictionary) -> bool:
	return _consume(match_state,lifecycle.begin_gate(match_state["divine_state"],int(match_state["current_player_index"]),_token(match_state,"gate")))

func end_gate(match_state: Dictionary) -> bool:
	var seat := int(match_state["current_player_index"])
	var gate: Dictionary = match_state["divine_state"]["active_gates"].get(str(seat), {})
	if gate.is_empty(): return true
	return _consume(match_state,lifecycle.end_gate(match_state["divine_state"],seat,gate["token"],_token(match_state,"end")))

func contact(match_state: Dictionary, cell: String) -> bool:
	return _consume(match_state,lifecycle.contact(match_state["divine_state"],int(match_state["current_player_index"]),cell,_token(match_state,"entry")))

func retire_player(match_state: Dictionary, seat: int) -> bool:
	return _consume(match_state,lifecycle.retire_player(match_state["divine_state"],seat,_token(match_state,"bankrupt")))

func invite(match_state: Dictionary, seat: int, entity_id: String, generation: int, command: String) -> bool:
	return _consume(match_state,lifecycle.invite(match_state["divine_state"],seat,entity_id,generation,"invite:"+command))

func favor(match_state: Dictionary, seat: int, entity_id: String, generation: int, command: String) -> bool:
	return _consume(match_state,lifecycle.favor(match_state["divine_state"],seat,entity_id,generation,"favor:"+command))

func dismiss(match_state: Dictionary, seat: int, entity_id: String, generation: int, command: String) -> bool:
	return _consume(match_state,lifecycle.dismiss(match_state["divine_state"],seat,entity_id,generation,"dismiss:"+command))

func attached(match_state: Dictionary, seat: int) -> Dictionary:
	return lifecycle.attached_entity(match_state.get("divine_state",{}),seat)

func profile(match_state: Dictionary, seat: int) -> String:
	return str(attached(match_state,seat).get("profile_id",""))

func notice(match_state: Dictionary, seat: int, kind: String, description: String, unique_key: String, extra: Dictionary={}) -> void:
	var entity := attached(match_state,seat)
	if entity.is_empty() or match_state["divine_schedule"]["notices"].has(unique_key): return
	match_state["divine_schedule"]["notices"][unique_key] = true
	var event := entity.duplicate(true)
	event["kind"] = kind; event["seat"] = seat; event["display_name"] = lifecycle._profiles[entity["profile_id"]]["display_name"]
	event["description"] = description; event["cash_changes"] = []; event["effect_status"] = Effects.status(str(entity["profile_id"]))
	event.merge(extra,true)
	_append_event(match_state,event)

func _consume(match_state: Dictionary, result: Dictionary) -> bool:
	if not result["ok"]: return false
	match_state["divine_state"] = result["state"]
	if result.get("replayed",false): return true
	for source in result["events"]:
		var event: Dictionary = source.duplicate(true)
		event["cash_changes"] = []; event["effect_status"] = Effects.status(str(event["profile_id"]))
		if event["kind"] == "FIRST_ATTACHED":
			event.merge(Effects.first_attach(match_state,event),true)
			event["effects_applied"] = not event["cash_changes"].is_empty() or int(event.get("card_loss_count",0)) > 0
		event["description"] = _description(event)
		_append_event(match_state,event)
	return true

func _append_event(match_state: Dictionary, event: Dictionary) -> void:
	match_state["divine_schedule"]["event_seq"] += 1; event["id"] = match_state["divine_schedule"]["event_seq"]
	var public_event := {}
	for key in PUBLIC_EVENT_FIELDS:
		if event.has(key): public_event[key] = event[key]
	match_state["divine_events"].append(public_event)
	while match_state["divine_events"].size() > 64: match_state["divine_events"].pop_front()

func _description(event: Dictionary) -> String:
	var name := str(event["display_name"])
	if event["kind"] == "SPAWNED": return name + "出现在道路上。"
	if event["kind"] == "RETIRED": return name + "结束本次到访。"
	if event["kind"] == "GATE_LATCHED": return name + "本次掷骰行走生效，结束后剩余%d次。" % int(event["remaining_move_gates"]) if event["effect_status"] == "IMPLEMENTED" else name + "继续陪伴；乌龟、转向和停留的可选范围增加3格道路。"
	if event["profile_id"]=="FORTUNE" and event["kind"] in ["FIRST_ATTACHED","ATTACHED"]: return name+"到访：己方已有地产可免费升层；已保留%d张待领牌，牌库不足%d张。" % [int(event.get("card_result",{}).get("queued",0)),int(event.get("card_result",{}).get("shortfall",0))]
	if event["profile_id"]=="MARTIAL" and event["kind"] in ["FIRST_ATTACHED","ATTACHED"]: return name+"到访：乌龟、转向和停留的可选范围增加3格道路。"
	if event["effect_status"] == "UNIMPLEMENTED": return name + "到访；本轮规则效果尚未接入。"
	if event["kind"] == "FIRST_ATTACHED":
		if event["profile_id"] == "WEALTH": return name + "首附：从每名存活敌方现金收取至多2000。"
		if event["profile_id"] == "POVERTY": return name + "首附：向存活敌方分摊现金，存款不变。"
		if event["profile_id"] == "DECLINE": return name + "首附：失去%d张未预留手牌；自有普通地产自愿升级暂停。" % int(event.get("card_loss_count",0))
		if event["profile_id"] == "FEROCITY": return name + "到访：暂时屏蔽银行、卡店、魔法屋及随机事件。"
	return name + "附着，剩余%d次正常掷骰行走。" % int(event["remaining_move_gates"])

func _token(match_state: Dictionary, kind: String) -> String:
	match_state["divine_schedule"]["command_seq"] += 1
	return "%s:%d" % [kind,int(match_state["divine_schedule"]["command_seq"])]
