extends RefCounted

## Pure copied-state lifecycle. Events are effect requests, never wallet/property writes.
const SCHEMA := "map-f-divine-lifecycle/1"
const REGISTRY := "res://data/rebuild01_divine_registry.json"
const MAX_NUMBER := 1000000000
var _graph
var _profiles: Dictionary = {}
var _playable: Array = []
var _bindings: Dictionary = {}

func prepare(graph, playable_ids: Array) -> Dictionary:
	if graph == null or not graph.is_valid() or playable_ids.size() != 4: return _error("PREPARE_INVALID")
	var registry: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY))
	if not registry is Dictionary or registry.get("schema") != "map-f-divine-registry/1": return _error("REGISTRY_INVALID")
	var profiles := {}; var identities := {}
	for row in registry.get("profiles", []):
		if not row is Dictionary or not row.get("profile_id") is String or not row.get("canonical_identity_id") is String: return _error("REGISTRY_INVALID")
		if profiles.has(row["profile_id"]) or identities.has(row["canonical_identity_id"]): return _error("REGISTRY_DUPLICATE")
		profiles[row["profile_id"]] = row.duplicate(true); identities[row["canonical_identity_id"]] = true
	if profiles.size() != 10: return _error("REGISTRY_COUNT_INVALID")
	var seen := {}
	for id in playable_ids:
		if not id is String or not id.begins_with("ef:") or seen.has(id) or identities.has(id): return _error("PLAYABLE_IDENTITY_INVALID")
		seen[id] = true
	# Traverse the real graph from registered function cells; no coordinate guesses.
	var roads := {}; var queue: Array[String] = []
	for id in graph.get_function_ids():
		var cell := str(graph.get_function(id).get("landing_cell_id", ""))
		if not cell.is_empty() and not roads.has(cell): roads[cell] = true; queue.append(cell)
	var cursor := 0
	while cursor < queue.size():
		var cell := queue[cursor]; cursor += 1
		for neighbor in graph.get_allowed_neighbors(cell):
			if not roads.has(neighbor): roads[neighbor] = true; queue.append(neighbor)
	if roads.size() != 334: return _error("ROAD_GRAPH_INCOMPLETE")
	var candidates: Array[String] = []
	for id in roads:
		if bool(graph.get_cell(id).get("walkable", false)) and graph.get_function_at_landing(id).is_empty(): candidates.append(id)
	candidates.sort()
	if candidates.size() < 10: return _error("SPAWN_ROADS_INSUFFICIENT")
	var bindings := {}; var records: Array = []; var index := 0
	for profile in profiles:
		var cell := candidates[int(index * candidates.size() / 10)]
		bindings[profile] = cell
		records.append({"profile_id":profile,"canonical_identity_id":profiles[profile]["canonical_identity_id"],"road_cell_id":cell,"graph_walkable":true,"function_cell":false,"map_baseline_id":graph.get_summary().get("baseline_id", ""),"layout_version":graph.get_layout_contract().get("layout_version", "")})
		index += 1
	_graph = graph; _profiles = profiles; _playable = playable_ids.duplicate(); _bindings = bindings
	var state := {"schema":SCHEMA,"playable_ids":_playable.duplicate(),"spawn_bindings":_bindings.duplicate(),"entities":{},"active_gates":{},"receipts":{}}
	return {"ok":true,"state":state,"events":[],"binding_records":records,"road_count":334,"error":""}

func spawn(state: Dictionary, profile_id: String, token: String) -> Dictionary:
	return _command(state, token, ["SPAWN", profile_id])

func contact(state: Dictionary, seat: int, road_cell_id: String, entry_token: String) -> Dictionary:
	return _command(state, entry_token, ["CONTACT", seat, road_cell_id])

func begin_gate(state: Dictionary, seat: int, token: String, origin := "NATIVE") -> Dictionary:
	return _command(state, token, ["BEGIN_GATE", seat, origin])

func end_gate(state: Dictionary, seat: int, gate_token: String, token: String) -> Dictionary:
	return _command(state, token, ["END_GATE", seat, gate_token])

func retire_player(state: Dictionary, seat: int, token: String) -> Dictionary:
	return _command(state, token, ["RETIRE_PLAYER", seat])

func transfer(state: Dictionary, from_seat: int, to_seat: int, token: String) -> Dictionary:
	return _command(state, token, ["TRANSFER", from_seat, to_seat])

func invite(state: Dictionary, seat: int, entity_id: String, generation: int, token: String) -> Dictionary:
	return _command(state,token,["INVITE",seat,entity_id,generation])

func favor(state: Dictionary, seat: int, entity_id: String, generation: int, token: String) -> Dictionary:
	return _command(state,token,["FAVOR",seat,entity_id,generation])

func dismiss(state: Dictionary, seat: int, entity_id: String, generation: int, token: String) -> Dictionary:
	return _command(state,token,["DISMISS",seat,entity_id,generation])

func attached_entity(state: Dictionary, seat: int) -> Dictionary:
	for raw in state.get("entities", {}).values():
		if raw is Dictionary and not bool(raw.get("retired", true)) and int(raw.get("attached_seat", -1)) == seat: return raw.duplicate(true)
	return {}

func restore_save(raw: Variant) -> Dictionary:
	var checked := validate_state(raw)
	if not checked["ok"]: return checked
	return {"ok":true,"state":_normalize(raw),"events":[],"error":""}

func create_save(state: Dictionary) -> Dictionary:
	return state.duplicate(true) if validate_state(state)["ok"] else {}

func validate_state(raw: Variant) -> Dictionary:
	if _graph == null or _profiles.size() != 10: return _error("NOT_PREPARED")
	if not raw is Dictionary or not _json_numbers_valid(raw): return _error("STATE_NUMBERS_OR_TYPE_INVALID")
	var state: Dictionary = _normalize(raw)
	if state.get("schema") != SCHEMA or state.get("playable_ids") != _playable or state.get("spawn_bindings") != _bindings: return _error("STATE_IDENTITY_OR_BINDING_INVALID")
	for key in ["entities", "active_gates", "receipts"]:
		if not state.get(key) is Dictionary: return _error("STATE_CONTAINER_INVALID")
	var canonical := {}; var seats := {}; var world := {}; var live := 0
	for id in state["entities"]:
		var entity: Variant = state["entities"][id]
		if not entity is Dictionary: return _error("ENTITY_INVALID")
		var profile := str(entity.get("profile_id", ""))
		if not _profiles.has(profile) or entity.get("entity_id") != id: return _error("ENTITY_ID_INVALID")
		if entity.get("canonical_identity_id") != _profiles[profile]["canonical_identity_id"]: return _error("ENTITY_CANONICAL_INVALID")
		if not _integer(entity.get("generation"), 1, int(_profiles[profile]["max_generations"])) or id != "%s:%d" % [profile, entity["generation"]]: return _error("ENTITY_GENERATION_INVALID")
		if not _integer(entity.get("remaining_move_gates"), 0, 3) or not _integer(entity.get("attached_seat"), -1, 3): return _error("ENTITY_CLOCK_OR_SEAT_INVALID")
		if not entity.get("retired") is bool or not entity.get("first_attached") is bool or not entity.get("road_cell_id") is String: return _error("ENTITY_FIELDS_INVALID")
		var seat := int(entity["attached_seat"]); var cell := str(entity["road_cell_id"])
		if entity["retired"]:
			if seat != -1 or not cell.is_empty(): return _error("RETIRED_OCCUPANCY_INVALID")
			continue
		live += 1
		var identity := str(entity["canonical_identity_id"])
		if canonical.has(identity): return _error("DUPLICATE_LIVE_CANONICAL")
		canonical[identity] = true
		if seat == -1:
			if not _road(cell) or world.has(cell) or cell != _bindings[profile] or entity["first_attached"] or int(entity["remaining_move_gates"]) != 3: return _error("WORLD_ENTITY_INVALID")
			world[cell] = true
		else:
			if not cell.is_empty() or seats.has(seat) or not entity["first_attached"]: return _error("ATTACHED_ENTITY_INVALID")
			seats[seat] = true
			if int(entity["remaining_move_gates"]) == 0:
				var gate: Variant = state["active_gates"].get(str(seat), {})
				if not gate is Dictionary or gate.get("latched_entity_id") != id: return _error("ZERO_CLOCK_NOT_LATCHED")
	if live > 4: return _error("LIVE_CAP_EXCEEDED")
	for profile in _profiles:
		if state["entities"].has(profile + ":2") and not state["entities"].has(profile + ":1"): return _error("GENERATION_HISTORY_MISSING")
	if state["active_gates"].size() > 1: return _error("CONCURRENT_NATIVE_GATES")
	for seat_key in state["active_gates"]:
		if seat_key not in ["0","1","2","3"]: return _error("GATE_SEAT_INVALID")
		var gate: Variant = state["active_gates"][seat_key]
		if not gate is Dictionary or not gate.get("token") is String or gate["token"].is_empty() or not gate.get("latched_entity_id") is String: return _error("GATE_INVALID")
		var gate_receipt: Variant = state["receipts"].get(gate["token"], {})
		if not gate_receipt is Dictionary or gate_receipt.get("payload") != ["BEGIN_GATE",int(seat_key),"NATIVE"]: return _error("GATE_RECEIPT_INVALID")
		var id := str(gate["latched_entity_id"])
		if not id.is_empty():
			var entity: Dictionary = state["entities"].get(id, {})
			if entity.is_empty() or bool(entity["retired"]) or int(entity["attached_seat"]) != int(seat_key): return _error("GATE_LATCH_INVALID")
	for token in state["receipts"]:
		var receipt: Variant = state["receipts"][token]
		if not token is String or token.is_empty() or not receipt is Dictionary or not receipt.get("payload") is Array or not receipt.get("events") is Array: return _error("RECEIPT_INVALID")
	return {"ok":true,"error":""}

func _command(raw: Dictionary, token: String, payload: Array) -> Dictionary:
	var checked := validate_state(raw)
	if not checked["ok"]: return checked
	if token.is_empty() or token.length() > 200: return _error("TOKEN_INVALID")
	var state: Dictionary = _normalize(raw)
	if state["receipts"].has(token):
		var prior: Dictionary = state["receipts"][token]
		if prior["payload"] != payload: return _error("IDEMPOTENCY_CONFLICT")
		return {"ok":true,"state":state,"events":prior["events"].duplicate(true),"replayed":true,"error":""}
	var events: Array = []
	var outcome := _apply(state, token, payload, events)
	if not outcome.is_empty(): return _error(outcome)
	state["receipts"][token] = {"payload":payload.duplicate(true),"events":events.duplicate(true)}
	checked = validate_state(state)
	if not checked["ok"]: return checked
	return {"ok":true,"state":state,"events":events,"replayed":false,"error":""}

func _apply(state: Dictionary, token: String, payload: Array, events: Array) -> String:
	var action := str(payload[0])
	if action == "SPAWN":
		var profile := str(payload[1]); var generation := 1; var live := 0
		if not _profiles.has(profile): return "PROFILE_INVALID"
		for entity in state["entities"].values():
			if not entity["retired"]: live += 1
			if entity["profile_id"] == profile:
				if not entity["retired"]: return "PROFILE_ALREADY_LIVE"
				generation = maxi(generation, int(entity["generation"]) + 1)
		if live >= 4: return "LIVE_CAP_EXCEEDED"
		if generation > int(_profiles[profile]["max_generations"]): return "PROFILE_TICKETS_EXHAUSTED"
		var id := "%s:%d" % [profile, generation]
		var entity := {"entity_id":id,"profile_id":profile,"canonical_identity_id":_profiles[profile]["canonical_identity_id"],"generation":generation,"road_cell_id":_bindings[profile],"attached_seat":-1,"remaining_move_gates":3,"first_attached":false,"retired":false}
		state["entities"][id] = entity
		events.append(_event("SPAWNED", entity, -1, token))
		return ""
	var seat := int(payload[1])
	if seat < 0 or seat > 3: return "SEAT_INVALID"
	var current := attached_entity(state, seat)
	if action == "FAVOR":
		var found: Dictionary = state["entities"].get(str(payload[2]),{})
		if found.is_empty() or found["retired"] or int(found["attached_seat"]) == seat or found["generation"] != payload[3] or int(found["remaining_move_gates"]) <= 0: return "FAVOR_ENTITY_STALE"
		if not current.is_empty(): _retire(state,current["entity_id"],"REPLACED",token,events)
		_clear_latch(state,str(found["entity_id"]))
		found["road_cell_id"] = ""; found["attached_seat"] = seat
		if not found["first_attached"]:
			found["first_attached"] = true; events.append(_event("FIRST_ATTACHED",found,seat,token))
		events.append(_event("TRANSFERRED",found,seat,token))
	elif action == "INVITE":
		var found: Dictionary = state["entities"].get(str(payload[2]),{})
		if found.is_empty() or found["retired"] or int(found["attached_seat"]) != -1 or found["generation"] != payload[3] or int(found["remaining_move_gates"]) <= 0: return "INVITE_ENTITY_STALE"
		if not current.is_empty(): _retire(state,current["entity_id"],"REPLACED",token,events)
		found["road_cell_id"] = ""; found["attached_seat"] = seat
		if not found["first_attached"]:
			found["first_attached"] = true; events.append(_event("FIRST_ATTACHED",found,seat,token))
		events.append(_event("ATTACHED",found,seat,token))
	elif action == "DISMISS":
		if current.is_empty() or current["entity_id"] != payload[2] or current["generation"] != payload[3]: return "DISMISS_ENTITY_STALE"
		_retire(state,current["entity_id"],"DISMISSED",token,events)
	elif action == "CONTACT":
		if not _road(str(payload[2])): return "CONTACT_ROAD_INVALID"
		var found := {}
		for entity in state["entities"].values():
			if not entity["retired"] and entity["road_cell_id"] == payload[2]: found = entity; break
		if found.is_empty(): return ""
		if not current.is_empty(): _retire(state, current["entity_id"], "REPLACED", token, events)
		found["road_cell_id"] = ""; found["attached_seat"] = seat
		if not found["first_attached"]:
			found["first_attached"] = true
			events.append(_event("FIRST_ATTACHED", found, seat, token))
		events.append(_event("ATTACHED", found, seat, token))
	elif action == "BEGIN_GATE":
		if payload[2] != "NATIVE": return "NOT_NATIVE_GATE"
		if not state["active_gates"].is_empty(): return "GATE_ALREADY_ACTIVE"
		var id := str(current.get("entity_id", ""))
		if not id.is_empty():
			state["entities"][id]["remaining_move_gates"] -= 1
			events.append(_event("GATE_LATCHED", state["entities"][id], seat, token))
		state["active_gates"][str(seat)] = {"token":token,"latched_entity_id":id}
	elif action == "END_GATE":
		var gate: Dictionary = state["active_gates"].get(str(seat), {})
		if gate.is_empty() or gate["token"] != payload[2]: return "GATE_TOKEN_MISMATCH"
		var id := str(gate["latched_entity_id"])
		if not id.is_empty() and int(state["entities"][id]["remaining_move_gates"]) == 0: _retire(state, id, "DURATION_ENDED", token, events)
		state["active_gates"].erase(str(seat))
	elif action == "RETIRE_PLAYER":
		if not current.is_empty(): _retire(state, current["entity_id"], "PLAYER_BANKRUPT", token, events)
		state["active_gates"].erase(str(seat))
	elif action == "TRANSFER":
		var target := int(payload[2])
		if target < 0 or target > 3 or target == seat or current.is_empty(): return "TRANSFER_INVALID"
		if int(current["remaining_move_gates"]) <= 0: return "TRANSFER_EXPIRED_LATCH"
		var replaced := attached_entity(state, target)
		if not replaced.is_empty(): _retire(state, replaced["entity_id"], "REPLACED", token, events)
		_clear_latch(state, current["entity_id"])
		state["entities"][current["entity_id"]]["attached_seat"] = target
		events.append(_event("TRANSFERRED", state["entities"][current["entity_id"]], target, token))
	else: return "ACTION_INVALID"
	return ""

func _retire(state: Dictionary, id: String, reason: String, token: String, events: Array) -> void:
	var entity: Dictionary = state["entities"][id]
	var seat := int(entity["attached_seat"])
	entity["retired"] = true; entity["attached_seat"] = -1; entity["road_cell_id"] = ""
	_clear_latch(state, id)
	var event := _event("RETIRED", entity, seat, token); event["reason"] = reason
	events.append(event)

func _clear_latch(state: Dictionary, id: String) -> void:
	for gate in state["active_gates"].values():
		if gate["latched_entity_id"] == id: gate["latched_entity_id"] = ""

func _event(kind: String, entity: Dictionary, seat: int, token: String) -> Dictionary:
	return {"kind":kind,"token":token,"entity_id":entity["entity_id"],"profile_id":entity["profile_id"],"canonical_identity_id":entity["canonical_identity_id"],"display_name":_profiles[entity["profile_id"]]["display_name"],"generation":entity["generation"],"seat":seat,"road_cell_id":entity["road_cell_id"],"remaining_move_gates":entity["remaining_move_gates"],"effects_applied":false}

func _road(cell: String) -> bool:
	return not cell.is_empty() and bool(_graph.get_cell(cell).get("walkable", false)) and not _graph.get_allowed_neighbors(cell).is_empty()

func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return value is int and value >= minimum and value <= maximum

func _json_numbers_valid(value: Variant) -> bool:
	if value is float: return is_finite(value) and value == floor(value) and abs(value) <= MAX_NUMBER
	if value is int: return abs(value) <= MAX_NUMBER
	if value is Dictionary:
		for key in value:
			if not key is String or not _json_numbers_valid(value[key]): return false
	elif value is Array:
		for item in value:
			if not _json_numbers_valid(item): return false
	elif value != null and not value is String and not value is bool: return false
	return true

func _normalize(value: Variant) -> Variant:
	if value is float: return int(value)
	if value is Dictionary:
		var copy := {}
		for key in value: copy[key] = _normalize(value[key])
		return copy
	if value is Array:
		var copy: Array = []
		for item in value: copy.append(_normalize(item))
		return copy
	return value

func _error(code: String) -> Dictionary:
	return {"ok":false,"error":code,"events":[]}
