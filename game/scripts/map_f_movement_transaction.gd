class_name MapFMovementTransaction
extends RefCounted

## Isolated traversal transaction over MapFRuntimeGraph.
##
## It owns no dice, player, cash, property, function, AI or whole-match save
## state. It can serialize only its own versioned, in-memory movement checkpoint
## so a later session/save layer can restore a route choice atomically. A later
## GameState migration must supply its own turn clock and an explicit initial
## entry edge instead of treating map presentation as a gameplay direction.

const MAX_AUTO_ADVANCES := 4096
const CHECKPOINT_SCHEMA := "map-f-movement-checkpoint/1"
const CHECKPOINT_PHASES := ["READY", "WAIT_ROUTE_CHOICE", "LANDED"]

var _graph
var _state: Dictionary = {
	"phase": "READY",
	"current_cell_id": "",
	"previous_cell_id": "",
	"remaining_steps": 0,
	"pending_route_options": [],
}
var _last_error := ""
var _last_visual_path: Array[String] = []

func get_visual_path() -> Array[String]:
	return _last_visual_path.duplicate()

func _init(graph) -> void:
	_graph = graph

func is_ready() -> bool:
	return str(_state.get("phase", "")) == "READY"

func is_waiting_for_route() -> bool:
	return str(_state.get("phase", "")) == "WAIT_ROUTE_CHOICE"

func is_landed() -> bool:
	return str(_state.get("phase", "")) == "LANDED"

func get_last_error() -> String:
	return _last_error

func snapshot() -> Dictionary:
	var value := _state.duplicate(true)
	value["last_error"] = _last_error
	return value

## A checkpoint deliberately contains movement state only. It does not include
## players, dice provenance, money, ownership, services, RNG, UI or file I/O.
func create_checkpoint() -> Dictionary:
	if _graph == null or not _graph.is_valid():
		return {}
	var summary: Dictionary = _graph.get_summary()
	return {
		"schema": CHECKPOINT_SCHEMA,
		"baseline_id": str(summary.get("baseline_id", "")),
		"movement": _state.duplicate(true),
	}

## Reject malformed checkpoints without changing the current transaction. The
## caller still owns where/how the checkpoint is persisted on disk.
func restore_checkpoint(raw: Variant) -> bool:
	if _graph == null or not _graph.is_valid():
		return _reject("MAP_F_MOVE_CHECKPOINT_GRAPH_INVALID")
	if not raw is Dictionary:
		return _reject("MAP_F_MOVE_CHECKPOINT_NOT_DICTIONARY")
	var checkpoint: Dictionary = raw
	if str(checkpoint.get("schema", "")) != CHECKPOINT_SCHEMA:
		return _reject("MAP_F_MOVE_CHECKPOINT_SCHEMA_INVALID")
	var summary: Dictionary = _graph.get_summary()
	if str(checkpoint.get("baseline_id", "")) != str(summary.get("baseline_id", "")):
		return _reject("MAP_F_MOVE_CHECKPOINT_BASELINE_INVALID")
	var movement_raw: Variant = checkpoint.get("movement", null)
	if not movement_raw is Dictionary:
		return _reject("MAP_F_MOVE_CHECKPOINT_MOVEMENT_INVALID")
	var candidate_result: Dictionary = _build_checkpoint_candidate(movement_raw)
	if not bool(candidate_result.get("valid", false)):
		return _reject(str(candidate_result.get("error", "MAP_F_MOVE_CHECKPOINT_STATE_INVALID")))
	_state = Dictionary(candidate_result.get("state", {})).duplicate(true)
	_last_visual_path.clear()
	_last_error = ""
	return true

func get_route_options() -> Array[String]:
	return _as_string_array(_state.get("pending_route_options", []))

func get_landing() -> Dictionary:
	if not is_landed() or _graph == null:
		return {}
	var cell_id := str(_state.get("current_cell_id", ""))
	var kind: String = str(_graph.get_landing_kind(cell_id))
	var record: Dictionary = {"cell_id": cell_id, "kind": kind}
	if kind == "PROPERTY":
		record["property"] = _graph.get_property_at_landing(cell_id)
	elif kind == "FUNCTION":
		record["function"] = _graph.get_function_at_landing(cell_id)
	return record

func begin(current_cell_id: String, previous_cell_id: String, step_count: int) -> bool:
	if _graph == null or not _graph.is_valid():
		return _reject("MAP_F_MOVE_GRAPH_INVALID")
	if step_count < 0:
		return _reject("MAP_F_MOVE_STEP_COUNT_NEGATIVE")
	if not _valid_entry_edge(current_cell_id, previous_cell_id):
		return _reject("MAP_F_MOVE_ENTRY_EDGE_INVALID")
	var candidate: Dictionary = {
		"phase": "MOVING",
		"current_cell_id": current_cell_id,
		"previous_cell_id": previous_cell_id,
		"remaining_steps": step_count,
		"pending_route_options": [],
	}
	var path: Array[String] = [current_cell_id]
	if not _advance(candidate, path):
		return false
	_state = candidate
	_last_visual_path = path
	_last_error = ""
	return true

func choose_route(next_cell_id: String) -> bool:
	if not is_waiting_for_route():
		return _reject("MAP_F_MOVE_NOT_WAITING_FOR_ROUTE")
	var options: Array[String] = get_route_options()
	if next_cell_id not in options:
		return _reject("MAP_F_MOVE_ROUTE_OPTION_INVALID " + next_cell_id)
	var candidate: Dictionary = _state.duplicate(true)
	var path: Array[String] = [str(candidate["current_cell_id"]), next_cell_id]
	candidate["previous_cell_id"] = str(candidate["current_cell_id"])
	candidate["current_cell_id"] = next_cell_id
	candidate["remaining_steps"] = int(candidate["remaining_steps"]) - 1
	candidate["pending_route_options"] = []
	candidate["phase"] = "MOVING"
	if not _advance(candidate, path):
		return false
	_state = candidate
	_last_visual_path = path
	_last_error = ""
	return true

func _advance(candidate: Dictionary, path: Array[String]) -> bool:
	var automatic_advances := 0
	while int(candidate.get("remaining_steps", -1)) > 0:
		if automatic_advances >= MAX_AUTO_ADVANCES:
			return _reject("MAP_F_MOVE_AUTO_ADVANCE_GUARD")
		var current_cell_id := str(candidate.get("current_cell_id", ""))
		var previous_cell_id := str(candidate.get("previous_cell_id", ""))
		var options: Array[String] = _graph.get_next_cells(current_cell_id, previous_cell_id)
		if options.is_empty():
			return _reject("MAP_F_MOVE_DECLARED_NEXT_MISSING " + current_cell_id)
		if options.size() > 1:
			candidate["phase"] = "WAIT_ROUTE_CHOICE"
			candidate["pending_route_options"] = options
			return true
		candidate["previous_cell_id"] = current_cell_id
		candidate["current_cell_id"] = options[0]
		path.append(options[0])
		candidate["remaining_steps"] = int(candidate["remaining_steps"]) - 1
		candidate["pending_route_options"] = []
		automatic_advances += 1
	candidate["phase"] = "LANDED"
	candidate["pending_route_options"] = []
	return true

func _valid_entry_edge(current_cell_id: String, previous_cell_id: String) -> bool:
	if current_cell_id.is_empty() or previous_cell_id.is_empty():
		return false
	return previous_cell_id in _graph.get_allowed_neighbors(current_cell_id)

func _reject(message: String) -> bool:
	_last_error = message
	return false

func _build_checkpoint_candidate(raw: Dictionary) -> Dictionary:
	for key in ["phase", "current_cell_id", "previous_cell_id", "remaining_steps", "pending_route_options"]:
		if not raw.has(key):
			return {"valid": false, "error": "MAP_F_MOVE_CHECKPOINT_FIELD_MISSING " + key}
	var raw_phase: Variant = raw.get("phase")
	var raw_current: Variant = raw.get("current_cell_id")
	var raw_previous: Variant = raw.get("previous_cell_id")
	var raw_steps: Variant = raw.get("remaining_steps")
	var raw_options: Variant = raw.get("pending_route_options")
	if not raw_phase is String or not raw_current is String or not raw_previous is String or not raw_steps is int or not raw_options is Array:
		return {"valid": false, "error": "MAP_F_MOVE_CHECKPOINT_FIELD_TYPE_INVALID"}
	var phase := str(raw_phase)
	var current_cell_id := str(raw_current)
	var previous_cell_id := str(raw_previous)
	var remaining_steps := int(raw_steps)
	var options: Array[String] = _as_string_array(raw_options)
	if options.size() != raw_options.size():
		return {"valid": false, "error": "MAP_F_MOVE_CHECKPOINT_ROUTE_OPTIONS_INVALID"}
	if phase not in CHECKPOINT_PHASES:
		return {"valid": false, "error": "MAP_F_MOVE_CHECKPOINT_PHASE_INVALID"}
	if phase == "READY":
		if not current_cell_id.is_empty() or not previous_cell_id.is_empty() or remaining_steps != 0 or not options.is_empty():
			return {"valid": false, "error": "MAP_F_MOVE_CHECKPOINT_READY_STATE_INVALID"}
		return {"valid": true, "state": {"phase": "READY", "current_cell_id": "", "previous_cell_id": "", "remaining_steps": 0, "pending_route_options": []}}
	if remaining_steps < 0 or not _valid_entry_edge(current_cell_id, previous_cell_id):
		return {"valid": false, "error": "MAP_F_MOVE_CHECKPOINT_ENTRY_OR_STEPS_INVALID"}
	if phase == "WAIT_ROUTE_CHOICE":
		var expected_options: Array[String] = _graph.get_next_cells(current_cell_id, previous_cell_id)
		if remaining_steps <= 0 or expected_options.size() < 2 or not _same_string_sequence(options, expected_options):
			return {"valid": false, "error": "MAP_F_MOVE_CHECKPOINT_WAIT_ROUTE_INVALID"}
	elif phase == "LANDED":
		if remaining_steps != 0 or not options.is_empty():
			return {"valid": false, "error": "MAP_F_MOVE_CHECKPOINT_LANDED_STATE_INVALID"}
	return {"valid": true, "state": {"phase": phase, "current_cell_id": current_cell_id, "previous_cell_id": previous_cell_id, "remaining_steps": remaining_steps, "pending_route_options": options}}

func _as_string_array(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	if not raw is Array:
		return result
	for value in raw:
		if not value is String:
			return []
		result.append(str(value))
	return result

func _same_string_sequence(left: Array[String], right: Array[String]) -> bool:
	if left.size() != right.size():
		return false
	for index in range(left.size()):
		if left[index] != right[index]:
			return false
	return true
