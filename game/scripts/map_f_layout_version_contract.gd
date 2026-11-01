class_name MapFLayoutVersionContract
extends RefCounted

## Version boundary for the REBUILD01 density expansion.  The baseline id did
## not change when 158 standard lots were added, so saves must use this contract
## rather than treating the baseline id as proof of identical property identity.

const CONTRACT_ID := "MAP-F-V3-REBUILD01-DENSITY"
const CURRENT_LAYOUT_VERSION := "3.3.0+rebuild01-density"
const LEGACY_LAYOUT_VERSION := "3.2.0"
const CURRENT_STANDARD_LOT_COUNT := 230
const CURRENT_LARGE_LOT_COUNT := 11
const CURRENT_PROPERTY_COUNT := 241
const LEGACY_STANDARD_LOT_COUNT := 72
const LEGACY_LARGE_LOT_COUNT := 11
const LEGACY_PROPERTY_COUNT := 83
const MANIFEST_PATH := "res://data/map_f-v3-legacy-property-ids.json"

var _graph
var _manifest: Dictionary = {}
var _last_error := ""

func _init(graph) -> void:
	_graph = graph

func get_last_error() -> String:
	return _last_error

func is_valid() -> bool:
	return not get_descriptor().is_empty()

func get_descriptor() -> Dictionary:
	if _graph == null or not _graph.is_valid():
		_last_error = "MAP_F_LAYOUT_CONTRACT_GRAPH_INVALID"
		return {}
	var summary: Dictionary = _graph.get_summary()
	var raw: Dictionary = _graph.get_layout_contract()
	if str(summary.get("baseline_id", "")) != "MAP-F-V3-COMPLETE-BOARD" or str(raw.get("contract_id", "")) != CONTRACT_ID or str(raw.get("layout_version", "")) != CURRENT_LAYOUT_VERSION:
		_last_error = "MAP_F_LAYOUT_CONTRACT_RUNTIME_METADATA_INVALID"
		return {}
	if int(summary.get("standard_lots", -1)) != CURRENT_STANDARD_LOT_COUNT or int(summary.get("large_lots", -1)) != CURRENT_LARGE_LOT_COUNT or _graph.get_property_ids().size() != CURRENT_PROPERTY_COUNT:
		_last_error = "MAP_F_LAYOUT_CONTRACT_RUNTIME_COUNTS_INVALID"
		return {}
	var manifest := _load_legacy_manifest()
	if manifest.is_empty():
		return {}
	_last_error = ""
	return {"contract_id": CONTRACT_ID, "layout_version": CURRENT_LAYOUT_VERSION, "property_count": CURRENT_PROPERTY_COUNT, "legacy_property_count": LEGACY_PROPERTY_COUNT}

func get_current_property_ids() -> Array[String]:
	var ids: Array[String] = []
	if is_valid(): ids = _graph.get_property_ids()
	return ids

## A save that declares the current layout must contain every current identity.
## Missing or unknown keys are rejected; they are never converted to neutral lots.
func validate_current_properties(raw_properties: Variant) -> Dictionary:
	if get_descriptor().is_empty(): return {"valid":false, "error":_last_error}
	if not raw_properties is Dictionary:
		return {"valid":false, "error":"MAP_F_MATCH_SAVE_CURRENT_PROPERTIES_NOT_DICTIONARY"}
	var properties: Dictionary = Dictionary(raw_properties)
	if not _same_property_keyset(properties, get_current_property_ids()):
		return {"valid":false, "error":"MAP_F_MATCH_SAVE_CURRENT_PROPERTY_SET_INVALID"}
	for property_id in properties:
		if not property_id is String or not properties[property_id] is Dictionary:
			return {"valid":false, "error":"MAP_F_MATCH_SAVE_CURRENT_PROPERTY_VALUE_INVALID"}
	return {"valid":true, "properties":properties.duplicate(true), "migrated":false}

## Only a complete, known v3.2 property set can be migrated.  Its entries stay
## byte-for-byte equivalent at this layer; the 158 new properties start neutral.
func migrate_legacy_properties(raw_properties: Variant) -> Dictionary:
	if get_descriptor().is_empty(): return {"valid":false, "error":_last_error}
	if not raw_properties is Dictionary:
		return {"valid":false, "error":"MAP_F_MATCH_SAVE_LEGACY_PROPERTIES_NOT_DICTIONARY"}
	var manifest := _load_legacy_manifest()
	if manifest.is_empty(): return {"valid":false, "error":_last_error}
	var legacy_ids: Array[String] = _string_array(manifest.get("property_ids", []))
	var old_properties: Dictionary = Dictionary(raw_properties)
	if not _same_property_keyset(old_properties, legacy_ids):
		return {"valid":false, "error":"MAP_F_MATCH_SAVE_LEGACY_PROPERTY_IDENTITIES_INVALID"}
	for property_id in legacy_ids:
		if not old_properties[property_id] is Dictionary:
			return {"valid":false, "error":"MAP_F_MATCH_SAVE_LEGACY_PROPERTY_VALUE_INVALID"}
	var migrated: Dictionary = old_properties.duplicate(true)
	for property_id in get_current_property_ids():
		if not migrated.has(property_id): migrated[property_id] = {"owner_id":-1, "building_state":{}}
	return {"valid":true, "properties":migrated, "migrated":true}

func _load_legacy_manifest() -> Dictionary:
	if not _manifest.is_empty(): return _manifest.duplicate(true)
	if not FileAccess.file_exists(MANIFEST_PATH):
		_last_error = "MAP_F_LAYOUT_CONTRACT_LEGACY_MANIFEST_MISSING"
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not parsed is Dictionary:
		_last_error = "MAP_F_LAYOUT_CONTRACT_LEGACY_MANIFEST_INVALID"
		return {}
	var candidate: Dictionary = Dictionary(parsed)
	var ids: Array[String] = _string_array(candidate.get("property_ids", []))
	if str(candidate.get("schema", "")) != "map-f-legacy-property-identity-manifest/1" or str(candidate.get("contract_id", "")) != CONTRACT_ID or str(candidate.get("legacy_layout_version", "")) != LEGACY_LAYOUT_VERSION or int(candidate.get("property_count", -1)) != LEGACY_PROPERTY_COUNT or int(candidate.get("standard_property_count", -1)) != LEGACY_STANDARD_LOT_COUNT or int(candidate.get("large_property_count", -1)) != LEGACY_LARGE_LOT_COUNT or ids.size() != LEGACY_PROPERTY_COUNT:
		_last_error = "MAP_F_LAYOUT_CONTRACT_LEGACY_MANIFEST_INVALID"
		return {}
	var seen: Dictionary = {}
	var standard_count := 0
	var large_count := 0
	for property_id in ids:
		var source: Dictionary = _graph.get_property(property_id)
		if property_id.is_empty() or seen.has(property_id) or source.is_empty():
			_last_error = "MAP_F_LAYOUT_CONTRACT_LEGACY_IDENTITIES_INVALID"
			return {}
		seen[property_id] = true
		if str(source.get("size", "")) == "STANDARD": standard_count += 1
		elif str(source.get("size", "")) == "LARGE_TWO_TILE": large_count += 1
		else:
			_last_error = "MAP_F_LAYOUT_CONTRACT_LEGACY_IDENTITIES_INVALID"
			return {}
	if standard_count != LEGACY_STANDARD_LOT_COUNT or large_count != LEGACY_LARGE_LOT_COUNT:
		_last_error = "MAP_F_LAYOUT_CONTRACT_LEGACY_IDENTITIES_INVALID"
		return {}
	_manifest = candidate.duplicate(true)
	return _manifest.duplicate(true)

func _same_property_keyset(properties: Dictionary, expected_ids: Array[String]) -> bool:
	if properties.size() != expected_ids.size(): return false
	var seen: Dictionary = {}
	for property_id in expected_ids:
		if property_id.is_empty() or seen.has(property_id) or not properties.has(property_id): return false
		seen[property_id] = true
	for raw_property_id in properties:
		if not raw_property_id is String or not seen.has(raw_property_id): return false
	return true

func _string_array(raw: Variant) -> Array[String]:
	var values: Array[String] = []
	if not raw is Array: return values
	for raw_value in raw:
		if not raw_value is String: return []
		values.append(str(raw_value))
	return values
