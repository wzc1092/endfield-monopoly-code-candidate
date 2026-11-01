class_name MapFNeutralPropertyRegistry
extends RefCounted

## Initializes exactly one owner-neutral runtime property snapshot from the
## validated Map F catalog.  It intentionally has no purchase, construction,
## price, rent, level, player, turn, AI, save, UI, or main-loop behavior.

const EXPECTED_BASELINE_ID := "MAP-F-V3-COMPLETE-BOARD"
const EXPECTED_STANDARD_LOT_COUNT := 230
const EXPECTED_LARGE_LOT_COUNT := 11
const EXPECTED_PROPERTY_COUNT := EXPECTED_STANDARD_LOT_COUNT + EXPECTED_LARGE_LOT_COUNT

var _graph
var _snapshot: Dictionary = {}
var _initialized := false
var _last_error := ""

func _init(graph) -> void:
	_graph = graph

func get_last_error() -> String:
	return _last_error

func snapshot() -> Dictionary:
	return _snapshot.duplicate(true)

## Builds the initial state once.  Repeating this call is rejected so the
## registry cannot silently reset a future session-owned property snapshot.
func initialize_empty_lots() -> bool:
	if _initialized:
		return _reject("MAP_F_NEUTRAL_PROPERTY_REGISTRY_ALREADY_INITIALIZED")
	var result: Dictionary = _build_candidate()
	if not bool(result.get("valid", false)):
		return _reject(str(result.get("error", "MAP_F_NEUTRAL_PROPERTY_REGISTRY_INVALID")))
	_snapshot = Dictionary(result.get("snapshot", {})).duplicate(true)
	_initialized = true
	_last_error = ""
	return true

func _build_candidate() -> Dictionary:
	if _graph == null or not _graph.is_valid():
		return {"valid": false, "error": "MAP_F_NEUTRAL_PROPERTY_REGISTRY_GRAPH_INVALID"}
	var summary: Dictionary = _graph.get_summary()
	if str(summary.get("baseline_id", "")) != EXPECTED_BASELINE_ID:
		return {"valid": false, "error": "MAP_F_NEUTRAL_PROPERTY_REGISTRY_BASELINE_INVALID"}
	if int(summary.get("standard_lots", -1)) != EXPECTED_STANDARD_LOT_COUNT or int(summary.get("large_lots", -1)) != EXPECTED_LARGE_LOT_COUNT:
		return {"valid": false, "error": "MAP_F_NEUTRAL_PROPERTY_REGISTRY_PROPERTY_COUNT_INVALID"}
	var raw_ids: Variant = _graph.get_property_ids()
	if not raw_ids is Array or raw_ids.size() != EXPECTED_PROPERTY_COUNT:
		return {"valid": false, "error": "MAP_F_NEUTRAL_PROPERTY_REGISTRY_PROPERTY_COUNT_INVALID"}
	var ids: Array = raw_ids
	var seen: Dictionary = {}
	var standard_count := 0
	var large_count := 0
	var candidate: Dictionary = {}
	for raw_property_id in ids:
		if not raw_property_id is String:
			return {"valid": false, "error": "MAP_F_NEUTRAL_PROPERTY_REGISTRY_PROPERTY_ID_DUPLICATE_OR_EMPTY"}
		var property_id := str(raw_property_id)
		if property_id.is_empty() or seen.has(property_id):
			return {"valid": false, "error": "MAP_F_NEUTRAL_PROPERTY_REGISTRY_PROPERTY_ID_DUPLICATE_OR_EMPTY"}
		seen[property_id] = true
		var source: Dictionary = _graph.get_property(property_id)
		if source.is_empty():
			return {"valid": false, "error": "MAP_F_NEUTRAL_PROPERTY_REGISTRY_PROPERTY_CATALOG_MISSING"}
		var size := str(source.get("size", ""))
		if size == "STANDARD":
			standard_count += 1
		elif size == "LARGE_TWO_TILE":
			large_count += 1
		else:
			return {"valid": false, "error": "MAP_F_NEUTRAL_PROPERTY_REGISTRY_PROPERTY_CATALOG_MISSING"}
		if str(source.get("purchase_state", "")) != "EMPTY_BUYABLE_LOT" or source.get("pre_purchase_building_type", "not-null") != null:
			return {"valid": false, "error": "MAP_F_NEUTRAL_PROPERTY_REGISTRY_PROPERTY_SOURCE_NOT_EMPTY"}
		candidate[property_id] = {"owner_id": -1, "building_state": {}}
	if candidate.size() != EXPECTED_PROPERTY_COUNT or standard_count != EXPECTED_STANDARD_LOT_COUNT or large_count != EXPECTED_LARGE_LOT_COUNT:
		return {"valid": false, "error": "MAP_F_NEUTRAL_PROPERTY_REGISTRY_PROPERTY_COUNT_INVALID"}
	return {"valid": true, "snapshot": candidate}

func _reject(message: String) -> bool:
	_last_error = message
	return false
