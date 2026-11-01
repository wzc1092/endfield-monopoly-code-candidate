class_name MapFRuntimeGraph
extends RefCounted

## Read-only runtime adapter for the approved Map F v3.3 density layout.
##
## This class deliberately has no GameState reference and does not impose dice,
## ownership, cost, event, or AI behavior. It validates the published map data
## before exposing graph, lot, and road-ground function queries to a later
## gameplay integration batch.

const EXPECTED_BASELINE_ID := "MAP-F-V3-COMPLETE-BOARD"
const EXPECTED_WIDTH := 54
const EXPECTED_HEIGHT := 32
const EXPECTED_CELL_COUNT := 1728
const EXPECTED_WALKABLE_COUNT := 334
const EXPECTED_EDGE_COUNT := 343
const EXPECTED_LAYOUT_VERSION := "3.3.0+rebuild01-density"
const EXPECTED_RUNTIME_CONTRACT_ID := "MAP-F-V3-REBUILD01-DENSITY"
const EXPECTED_STANDARD_LOT_COUNT := 230
const EXPECTED_LARGE_LOT_COUNT := 11
const EXPECTED_PROPERTY_COUNT := EXPECTED_STANDARD_LOT_COUNT + EXPECTED_LARGE_LOT_COUNT
const EXPECTED_FUNCTION_COUNT := 12
const EXPECTED_CORNER_CLEARANCE_COUNT := 48
const VALID_MOVEMENT_MODES := ["FORCED", "CHOICE"]
const VALID_FUNCTION_TYPES := ["START", "CARD_SHOP", "BANK", "MAGIC_HOUSE", "RANDOM_EVENT"]
const VALID_AXES := ["HORIZONTAL", "VERTICAL"]
const VALID_FACES := ["NORTH", "SOUTH", "EAST", "WEST"]

var _state: Dictionary = {}
var _last_errors: Array[String] = []

func load_from_path(path: String) -> bool:
	if not FileAccess.file_exists(path):
		_last_errors = ["MAP_F_GRAPH_FILE_MISSING " + path]
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		_last_errors = ["MAP_F_GRAPH_JSON_INVALID " + path]
		return false
	return load_from_dictionary(parsed)

func load_from_dictionary(raw_layout: Dictionary) -> bool:
	var result: Dictionary = _build_state(raw_layout)
	var errors: Array = result.get("errors", [])
	if not errors.is_empty():
		_last_errors.clear()
		for value in errors:
			_last_errors.append(str(value))
		return false
	_state = Dictionary(result.get("state", {})).duplicate(true)
	_last_errors.clear()
	return true

func is_valid() -> bool:
	return not _state.is_empty()

func get_errors() -> Array[String]:
	return _last_errors.duplicate()

func get_summary() -> Dictionary:
	if not is_valid():
		return {}
	return Dictionary(_state.get("summary", {})).duplicate(true)

func get_cell(cell_id: String) -> Dictionary:
	return _duplicate_dictionary(_index("cells_by_id").get(cell_id, {}))

func get_neighbors(cell_id: String) -> Array[String]:
	return _as_string_array(_index("adjacency").get(cell_id, []))

func get_allowed_neighbors(cell_id: String) -> Array[String]:
	var navigation: Dictionary = _index("navigation_by_cell").get(cell_id, {})
	return _as_string_array(navigation.get("allowed_adjacent_cell_ids", []))

func get_next_cells(current_cell_id: String, previous_cell_id: String) -> Array[String]:
	var navigation: Dictionary = _index("navigation_by_cell").get(current_cell_id, {})
	if navigation.is_empty() or previous_cell_id.is_empty():
		return []
	var next_by_previous: Dictionary = navigation.get("next_by_previous_cell_id", {})
	return _as_string_array(next_by_previous.get(previous_cell_id, []))

func get_property(property_id: String) -> Dictionary:
	return _duplicate_dictionary(_index("properties_by_id").get(property_id, {}))

## Stable, read-only property catalog for adapters that must derive runtime
## state from the approved layout rather than carry a copied property-ID list.
func get_property_ids() -> Array[String]:
	var ids: Array[String] = []
	for raw_property_id in _index("properties_by_id"):
		ids.append(str(raw_property_id))
	ids.sort()
	return ids

## The graph validates this metadata with the geometry.  Save migration reads
## it through MapFLayoutVersionContract; consumers must not infer a layout
## version from the unchanged baseline id.
func get_layout_contract() -> Dictionary:
	return _duplicate_dictionary(_state.get("layout_contract", {}))

func get_property_at_landing(cell_id: String) -> Dictionary:
	var property_id := str(_index("property_id_by_landing_cell").get(cell_id, ""))
	return get_property(property_id)

func get_function(function_id: String) -> Dictionary:
	return _duplicate_dictionary(_index("functions_by_id").get(function_id, {}))

func get_function_ids() -> Array[String]:
	var ids: Array[String] = []
	for raw_function_id in _index("functions_by_id"):
		ids.append(str(raw_function_id))
	ids.sort()
	return ids

func get_function_at_landing(cell_id: String) -> Dictionary:
	var function_id := str(_index("function_id_by_landing_cell").get(cell_id, ""))
	return get_function(function_id)

func get_landing_kind(cell_id: String) -> String:
	if _index("property_id_by_landing_cell").has(cell_id):
		return "PROPERTY"
	if _index("function_id_by_landing_cell").has(cell_id):
		return "FUNCTION"
	if _index("walkable_by_id").has(cell_id):
		return "ROAD"
	return "UNKNOWN"

func _index(key: String) -> Dictionary:
	if not is_valid():
		return {}
	var value: Variant = _state.get(key, {})
	return value if value is Dictionary else {}

func _build_state(raw: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	if str(raw.get("baseline_id", "")) != EXPECTED_BASELINE_ID:
		errors.append("MAP_F_GRAPH_BASELINE_INVALID")
	if str(raw.get("version", "")) != EXPECTED_LAYOUT_VERSION:
		errors.append("MAP_F_GRAPH_LAYOUT_VERSION_INVALID")
	var grid: Dictionary = raw.get("grid", {})
	if int(grid.get("width", 0)) != EXPECTED_WIDTH or int(grid.get("height", 0)) != EXPECTED_HEIGHT or int(grid.get("cell_count", 0)) != EXPECTED_CELL_COUNT:
		errors.append("MAP_F_GRAPH_GRID_INVALID")

	var cells_by_id: Dictionary = {}
	var cells_by_coordinate: Dictionary = {}
	var walkable_by_id: Dictionary = {}
	var raw_cells: Variant = raw.get("cells", [])
	if not raw_cells is Array or raw_cells.size() != EXPECTED_CELL_COUNT:
		errors.append("MAP_F_GRAPH_CELLS_INVALID")
	else:
		for raw_cell in raw_cells:
			if not raw_cell is Dictionary:
				errors.append("MAP_F_GRAPH_CELL_NOT_DICTIONARY")
				continue
			var cell: Dictionary = raw_cell
			var cell_id := str(cell.get("cell_id", ""))
			var col := int(cell.get("col", -1))
			var row := int(cell.get("row", -1))
			if cell_id.is_empty() or cells_by_id.has(cell_id):
				errors.append("MAP_F_GRAPH_CELL_ID_DUPLICATE_OR_EMPTY " + cell_id)
				continue
			if col < 0 or col >= EXPECTED_WIDTH or row < 0 or row >= EXPECTED_HEIGHT:
				errors.append("MAP_F_GRAPH_CELL_COORDINATE_INVALID " + cell_id)
				continue
			var coordinate_key := "%d,%d" % [col, row]
			if cells_by_coordinate.has(coordinate_key):
				errors.append("MAP_F_GRAPH_CELL_COORDINATE_DUPLICATE " + coordinate_key)
				continue
			cells_by_id[cell_id] = cell.duplicate(true)
			cells_by_coordinate[coordinate_key] = cell_id
			if bool(cell.get("walkable", false)):
				walkable_by_id[cell_id] = true
	if walkable_by_id.size() != EXPECTED_WALKABLE_COUNT:
		errors.append("MAP_F_GRAPH_WALKABLE_COUNT_INVALID %d" % walkable_by_id.size())
	# Read these early so a property visual cell cannot silently consume a declared
	# turn-clearance cell. The detailed clearance structure is still validated below.
	var declared_corner_clearance_ids: Dictionary = {}
	var raw_declared_clearances: Variant = raw.get("corner_clearances", [])
	if raw_declared_clearances is Array:
		for raw_declared_clearance in raw_declared_clearances:
			if raw_declared_clearance is Dictionary:
				var declared_id := str(Dictionary(raw_declared_clearance).get("cell_id", ""))
				if not declared_id.is_empty(): declared_corner_clearance_ids[declared_id] = true

	var adjacency: Dictionary = {}
	for cell_id in walkable_by_id:
		adjacency[cell_id] = []
	var edge_keys: Dictionary = {}
	var raw_edges: Variant = raw.get("road_edges", [])
	if not raw_edges is Array or raw_edges.size() != EXPECTED_EDGE_COUNT:
		errors.append("MAP_F_GRAPH_EDGE_COUNT_INVALID")
	else:
		for raw_edge in raw_edges:
			if not raw_edge is Dictionary:
				errors.append("MAP_F_GRAPH_EDGE_NOT_DICTIONARY")
				continue
			var edge: Dictionary = raw_edge
			var a := str(edge.get("a_cell_id", ""))
			var b := str(edge.get("b_cell_id", ""))
			var edge_key := _edge_key(a, b)
			if a.is_empty() or b.is_empty() or a == b or edge_keys.has(edge_key):
				errors.append("MAP_F_GRAPH_EDGE_INVALID_OR_DUPLICATE " + edge_key)
				continue
			edge_keys[edge_key] = true
			if not walkable_by_id.has(a) or not walkable_by_id.has(b):
				errors.append("MAP_F_GRAPH_EDGE_ENDPOINT_NOT_WALKABLE " + edge_key)
				continue
			if not _cells_are_adjacent(cells_by_id[a], cells_by_id[b]):
				errors.append("MAP_F_GRAPH_EDGE_NOT_ORTHOGONAL " + edge_key)
				continue
			adjacency[a].append(b)
			adjacency[b].append(a)
	if edge_keys.size() != EXPECTED_EDGE_COUNT:
		errors.append("MAP_F_GRAPH_EDGE_UNIQUENESS_INVALID %d" % edge_keys.size())
	if not walkable_by_id.is_empty() and _reachable_count(adjacency, str(walkable_by_id.keys()[0])) != walkable_by_id.size():
		errors.append("MAP_F_GRAPH_ROAD_NETWORK_DISCONNECTED")

	var navigation_by_cell: Dictionary = {}
	var raw_navigation: Variant = raw.get("navigation", [])
	if not raw_navigation is Array or raw_navigation.size() != EXPECTED_WALKABLE_COUNT:
		errors.append("MAP_F_GRAPH_NAVIGATION_COUNT_INVALID")
	else:
		for raw_navigation_item in raw_navigation:
			if not raw_navigation_item is Dictionary:
				errors.append("MAP_F_GRAPH_NAVIGATION_NOT_DICTIONARY")
				continue
			var navigation: Dictionary = raw_navigation_item
			var cell_id := str(navigation.get("cell_id", ""))
			if not walkable_by_id.has(cell_id) or navigation_by_cell.has(cell_id):
				errors.append("MAP_F_GRAPH_NAVIGATION_CELL_INVALID " + cell_id)
				continue
			var mode := str(navigation.get("movement_mode", ""))
			if mode not in VALID_MOVEMENT_MODES:
				errors.append("MAP_F_GRAPH_NAVIGATION_MODE_INVALID " + cell_id)
				continue
			var allowed: Array[String] = _as_string_array(navigation.get("allowed_adjacent_cell_ids", []))
			if not _same_members(allowed, _as_string_array(adjacency.get(cell_id, []))):
				errors.append("MAP_F_GRAPH_NAVIGATION_ADJACENCY_MISMATCH " + cell_id)
				continue
			var next_by_previous_value: Variant = navigation.get("next_by_previous_cell_id", {})
			if not next_by_previous_value is Dictionary:
				errors.append("MAP_F_GRAPH_NAVIGATION_NEXT_MAP_INVALID " + cell_id)
				continue
			var next_by_previous: Dictionary = next_by_previous_value
			for previous_id in allowed:
				if not next_by_previous.has(previous_id):
					errors.append("MAP_F_GRAPH_NAVIGATION_PREVIOUS_MISSING %s<- %s" % [cell_id, previous_id])
					continue
				var next_cells: Array[String] = _as_string_array(next_by_previous.get(previous_id, []))
				if next_cells.is_empty() or previous_id in next_cells or not _subset_of(next_cells, allowed):
					errors.append("MAP_F_GRAPH_NAVIGATION_NEXT_INVALID %s<- %s" % [cell_id, previous_id])
					continue
				if mode == "FORCED" and next_cells.size() != 1:
					errors.append("MAP_F_GRAPH_FORCED_BRANCH_COUNT_INVALID " + cell_id)
				if mode == "CHOICE" and next_cells.size() < 2:
					errors.append("MAP_F_GRAPH_CHOICE_BRANCH_COUNT_INVALID " + cell_id)
			navigation_by_cell[cell_id] = navigation.duplicate(true)
	if navigation_by_cell.size() != walkable_by_id.size():
		errors.append("MAP_F_GRAPH_NAVIGATION_COVERAGE_INVALID %d" % navigation_by_cell.size())

	var properties_by_id: Dictionary = {}
	var property_id_by_landing_cell: Dictionary = {}
	var property_id_by_visual_cell: Dictionary = {}
	var raw_properties: Variant = raw.get("properties", [])
	var standard_count := 0
	var large_count := 0
	if not raw_properties is Array:
		errors.append("MAP_F_GRAPH_PROPERTIES_INVALID")
	else:
		for raw_property in raw_properties:
			if not raw_property is Dictionary:
				errors.append("MAP_F_GRAPH_PROPERTY_NOT_DICTIONARY")
				continue
			var property: Dictionary = raw_property
			var property_id := str(property.get("property_id", ""))
			var size := str(property.get("size", ""))
			if property_id.is_empty() or properties_by_id.has(property_id) or size not in ["STANDARD", "LARGE_TWO_TILE"]:
				errors.append("MAP_F_GRAPH_PROPERTY_ID_OR_SIZE_INVALID " + property_id)
				continue
			var landing_ids: Array[String] = _as_string_array(property.get("landing_cell_ids", []))
			var visual_ids: Array[String] = _as_string_array(property.get("visual_lot_cell_ids", []))
			# LARGE_TWO_TILE is a legacy transaction enum: it still means two road
			# landings, while R2 makes its visual lot a 2x2 four-cell footprint.
			var expected_landing_parts := 2 if size == "LARGE_TWO_TILE" else 1
			var expected_visual_parts := 4 if size == "LARGE_TWO_TILE" else 1
			if landing_ids.size() != expected_landing_parts or visual_ids.size() != expected_visual_parts:
				errors.append("MAP_F_GRAPH_PROPERTY_FOOTPRINT_INVALID " + property_id)
				continue
			for landing_id in landing_ids:
				if not walkable_by_id.has(landing_id) or property_id_by_landing_cell.has(landing_id) or str(cells_by_id[landing_id].get("property_id", "")) != property_id:
					errors.append("MAP_F_GRAPH_PROPERTY_LANDING_INVALID %s:%s" % [property_id, landing_id])
				else:
					property_id_by_landing_cell[landing_id] = property_id
			var presentation_value: Variant = property.get("presentation", {})
			if not presentation_value is Dictionary:
				errors.append("MAP_F_GRAPH_PROPERTY_PRESENTATION_INVALID " + property_id)
				continue
			var presentation: Dictionary = presentation_value
			var axis := str(presentation.get("road_axis", ""))
			var lot_side := str(presentation.get("lot_side", ""))
			var entrance_face := str(presentation.get("entrance_faces", ""))
			if axis not in VALID_AXES or lot_side not in VALID_FACES or entrance_face != _opposite_face(lot_side) or str(presentation.get("model_forward", "")) != "FACE_ADJACENT_ROAD" or str(presentation.get("footprint_rule", "")) != "VISUAL_LOT_CELLS_ONLY":
				errors.append("MAP_F_GRAPH_PROPERTY_PRESENTATION_CONTRACT_INVALID " + property_id)
			var expected_visual_kind := "LOT_LARGE_VISUAL" if size == "LARGE_TWO_TILE" else "LOT_STANDARD_VISUAL"
			for visual_id in visual_ids:
				if not cells_by_id.has(visual_id) or bool(cells_by_id[visual_id].get("walkable", false)) or str(cells_by_id[visual_id].get("visual_for", "")) != property_id or str(cells_by_id[visual_id].get("kind", "")) != expected_visual_kind or cells_by_id[visual_id].get("function_id", null) != null or cells_by_id[visual_id].get("property_id", null) != null or declared_corner_clearance_ids.has(visual_id):
					errors.append("MAP_F_GRAPH_PROPERTY_VISUAL_INVALID %s:%s" % [property_id, visual_id])
				elif property_id_by_visual_cell.has(visual_id):
					errors.append("MAP_F_GRAPH_PROPERTY_VISUAL_OVERLAP %s:%s" % [property_id, visual_id])
				else:
					property_id_by_visual_cell[visual_id] = property_id
			if size == "LARGE_TWO_TILE":
				if not _large_four_cell_footprint_valid(cells_by_id, landing_ids, visual_ids, axis, lot_side):
					errors.append("MAP_F_GRAPH_LARGE_FOUR_CELL_FOOTPRINT_INVALID " + property_id)
			elif not _visual_adjacent_to_any_landing(cells_by_id, visual_ids[0], landing_ids):
				errors.append("MAP_F_GRAPH_PROPERTY_VISUAL_INVALID %s:%s" % [property_id, visual_ids[0]])
			if str(property.get("purchase_state", "")) != "EMPTY_BUYABLE_LOT" or property.get("pre_purchase_building_type", "not-null") != null:
				errors.append("MAP_F_GRAPH_PROPERTY_PREPURCHASE_STATE_INVALID " + property_id)
			properties_by_id[property_id] = property.duplicate(true)
			if size == "STANDARD":
				standard_count += 1
			else:
				large_count += 1
	if standard_count != EXPECTED_STANDARD_LOT_COUNT or large_count != EXPECTED_LARGE_LOT_COUNT or properties_by_id.size() != EXPECTED_PROPERTY_COUNT:
		errors.append("MAP_F_GRAPH_PROPERTY_COUNTS_INVALID standard=%d large=%d" % [standard_count, large_count])
	var layout_contract := _validate_runtime_contract(raw.get("runtime_contract", {}), properties_by_id, standard_count, large_count, errors)

	var functions_by_id: Dictionary = {}
	var function_id_by_landing_cell: Dictionary = {}
	var raw_functions: Variant = raw.get("functions", [])
	var function_type_counts: Dictionary = {}
	if not raw_functions is Array or raw_functions.size() != EXPECTED_FUNCTION_COUNT:
		errors.append("MAP_F_GRAPH_FUNCTION_COUNT_INVALID")
	else:
		for raw_function in raw_functions:
			if not raw_function is Dictionary:
				errors.append("MAP_F_GRAPH_FUNCTION_NOT_DICTIONARY")
				continue
			var function_data: Dictionary = raw_function
			var function_id := str(function_data.get("function_id", ""))
			var function_type := str(function_data.get("type", ""))
			var landing_id := str(function_data.get("landing_cell_id", ""))
			if function_id.is_empty() or functions_by_id.has(function_id) or function_type not in VALID_FUNCTION_TYPES or not walkable_by_id.has(landing_id) or function_id_by_landing_cell.has(landing_id):
				errors.append("MAP_F_GRAPH_FUNCTION_ID_OR_LANDING_INVALID " + function_id)
				continue
			if str(cells_by_id[landing_id].get("function_id", "")) != function_id or bool(function_data.get("purchaseable", true)) or function_data.get("visual_cell_id", "not-null") != null or str(function_data.get("visual_treatment", "")) != "ROAD_GROUND_MARKER":
				errors.append("MAP_F_GRAPH_FUNCTION_CONTRACT_INVALID " + function_id)
			function_id_by_landing_cell[landing_id] = function_id
			functions_by_id[function_id] = function_data.duplicate(true)
			function_type_counts[function_type] = int(function_type_counts.get(function_type, 0)) + 1
	if functions_by_id.size() != EXPECTED_FUNCTION_COUNT or int(function_type_counts.get("START", 0)) != 2 or int(function_type_counts.get("CARD_SHOP", 0)) != 2 or int(function_type_counts.get("BANK", 0)) != 2 or int(function_type_counts.get("MAGIC_HOUSE", 0)) != 2 or int(function_type_counts.get("RANDOM_EVENT", 0)) != 4:
		errors.append("MAP_F_GRAPH_FUNCTION_BREAKDOWN_INVALID")
	for landing_id in property_id_by_landing_cell:
		if function_id_by_landing_cell.has(landing_id):
			errors.append("MAP_F_GRAPH_PROPERTY_FUNCTION_LANDING_COLLISION " + landing_id)

	var corner_clearances: Dictionary = {}
	var raw_clearances: Variant = raw.get("corner_clearances", [])
	if not raw_clearances is Array or raw_clearances.size() != EXPECTED_CORNER_CLEARANCE_COUNT:
		errors.append("MAP_F_GRAPH_CORNER_CLEARANCE_COUNT_INVALID")
	else:
		for raw_clearance in raw_clearances:
			if not raw_clearance is Dictionary:
				errors.append("MAP_F_GRAPH_CORNER_CLEARANCE_NOT_DICTIONARY")
				continue
			var clearance: Dictionary = raw_clearance
			var clearance_id := str(clearance.get("cell_id", ""))
			var turn_id := str(clearance.get("turn_cell_id", ""))
			var adjacent_ids: Array[String] = _as_string_array(clearance.get("adjacent_path_cell_ids", []))
			if clearance_id.is_empty() or corner_clearances.has(clearance_id) or not cells_by_id.has(clearance_id) or bool(cells_by_id[clearance_id].get("walkable", false)) or not walkable_by_id.has(turn_id) or adjacent_ids.size() != 2:
				errors.append("MAP_F_GRAPH_CORNER_CLEARANCE_INVALID " + clearance_id)
				continue
			for adjacent_id in adjacent_ids:
				if not walkable_by_id.has(adjacent_id):
					errors.append("MAP_F_GRAPH_CORNER_CLEARANCE_ADJACENT_INVALID %s:%s" % [clearance_id, adjacent_id])
			corner_clearances[clearance_id] = clearance.duplicate(true)
	if corner_clearances.size() != EXPECTED_CORNER_CLEARANCE_COUNT:
		errors.append("MAP_F_GRAPH_CORNER_CLEARANCE_UNIQUENESS_INVALID %d" % corner_clearances.size())

	_validate_route_segments(raw.get("route_segments", []), walkable_by_id, adjacency, errors)
	if not errors.is_empty():
		return {"errors": errors, "state": {}}
	return {
		"errors": [],
		"state": {
			"layout_contract": layout_contract,
			"cells_by_id": cells_by_id,
			"walkable_by_id": walkable_by_id,
			"adjacency": adjacency,
			"navigation_by_cell": navigation_by_cell,
			"properties_by_id": properties_by_id,
			"property_id_by_landing_cell": property_id_by_landing_cell,
			"functions_by_id": functions_by_id,
			"function_id_by_landing_cell": function_id_by_landing_cell,
			"corner_clearances": corner_clearances,
			"summary": {
				"baseline_id": EXPECTED_BASELINE_ID,
				"layout_version": EXPECTED_LAYOUT_VERSION,
				"runtime_contract_id": EXPECTED_RUNTIME_CONTRACT_ID,
				"cells": cells_by_id.size(),
				"walkable_cells": walkable_by_id.size(),
				"road_edges": edge_keys.size(),
				"junctions": _count_junctions(adjacency),
				"standard_lots": standard_count,
				"large_lots": large_count,
				"functions": functions_by_id.size(),
				"corner_clearances": corner_clearances.size(),
				"runtime_scope": "TOPOLOGY_DATA_ONLY",
			}
		}
	}

func _validate_runtime_contract(raw_contract: Variant, properties_by_id: Dictionary, standard_count: int, large_count: int, errors: Array[String]) -> Dictionary:
	if not raw_contract is Dictionary:
		errors.append("MAP_F_GRAPH_RUNTIME_CONTRACT_INVALID")
		return {}
	var contract: Dictionary = raw_contract
	var counts_value: Variant = contract.get("property_counts", {})
	var migration_value: Variant = contract.get("legacy_save_migration", {})
	if not counts_value is Dictionary or not migration_value is Dictionary:
		errors.append("MAP_F_GRAPH_RUNTIME_CONTRACT_INVALID")
		return {}
	var counts: Dictionary = counts_value
	var migration: Dictionary = migration_value
	if str(contract.get("schema", "")) != "map-f-runtime-contract/1" or str(contract.get("contract_id", "")) != EXPECTED_RUNTIME_CONTRACT_ID or str(contract.get("layout_version", "")) != EXPECTED_LAYOUT_VERSION or int(counts.get("standard", -1)) != EXPECTED_STANDARD_LOT_COUNT or int(counts.get("large", -1)) != EXPECTED_LARGE_LOT_COUNT or int(counts.get("total", -1)) != EXPECTED_PROPERTY_COUNT or str(migration.get("from_layout_version", "")) != "3.2.0" or str(migration.get("identity_manifest", "")) != "map_f-v3-legacy-property-ids.json" or int(migration.get("legacy_property_count", -1)) != 83 or int(migration.get("added_neutral_property_count", -1)) != 158 or str(migration.get("policy", "")) != "PRESERVE_LEGACY_PROPERTIES_ADD_NEUTRAL_LOTS":
		errors.append("MAP_F_GRAPH_RUNTIME_CONTRACT_INVALID")
		return {}
	if standard_count != EXPECTED_STANDARD_LOT_COUNT or large_count != EXPECTED_LARGE_LOT_COUNT or properties_by_id.size() != EXPECTED_PROPERTY_COUNT:
		errors.append("MAP_F_GRAPH_RUNTIME_CONTRACT_PROPERTY_COUNT_INVALID")
		return {}
	return contract.duplicate(true)

func _validate_route_segments(raw_segments: Variant, walkable_by_id: Dictionary, adjacency: Dictionary, errors: Array[String]) -> void:
	if not raw_segments is Array or raw_segments.is_empty():
		errors.append("MAP_F_GRAPH_ROUTE_SEGMENTS_INVALID")
		return
	var route_ids: Dictionary = {}
	for raw_segment in raw_segments:
		if not raw_segment is Dictionary:
			errors.append("MAP_F_GRAPH_ROUTE_SEGMENT_NOT_DICTIONARY")
			continue
		var segment: Dictionary = raw_segment
		var route_id := str(segment.get("route_id", ""))
		var cell_ids: Array[String] = _as_string_array(segment.get("cell_ids", []))
		if route_id.is_empty() or route_ids.has(route_id) or cell_ids.size() < 2:
			errors.append("MAP_F_GRAPH_ROUTE_SEGMENT_ID_INVALID " + route_id)
			continue
		route_ids[route_id] = true
		for index in range(cell_ids.size() - 1):
			var a := cell_ids[index]
			var b := cell_ids[index + 1]
			if not walkable_by_id.has(a) or not walkable_by_id.has(b) or b not in _as_string_array(adjacency.get(a, [])):
				errors.append("MAP_F_GRAPH_ROUTE_SEGMENT_EDGE_INVALID %s:%s>%s" % [route_id, a, b])
		if bool(segment.get("closed", false)):
			var first := cell_ids[0]
			var last := cell_ids[cell_ids.size() - 1]
			if first not in _as_string_array(adjacency.get(last, [])):
				errors.append("MAP_F_GRAPH_ROUTE_SEGMENT_CLOSURE_INVALID " + route_id)

func _reachable_count(adjacency: Dictionary, start_id: String) -> int:
	if not adjacency.has(start_id):
		return 0
	var visited: Dictionary = {start_id: true}
	var queue: Array[String] = [start_id]
	while not queue.is_empty():
		var current: String = str(queue.pop_front())
		for neighbor in _as_string_array(adjacency.get(current, [])):
			if not visited.has(neighbor):
				visited[neighbor] = true
				queue.append(neighbor)
	return visited.size()

func _count_junctions(adjacency: Dictionary) -> int:
	var result := 0
	for cell_id in adjacency:
		if _as_string_array(adjacency[cell_id]).size() >= 3:
			result += 1
	return result

func _cells_are_adjacent(a: Dictionary, b: Dictionary) -> bool:
	return abs(int(a.get("col", -999)) - int(b.get("col", -999))) + abs(int(a.get("row", -999)) - int(b.get("row", -999))) == 1

func _visual_adjacent_to_any_landing(cells_by_id: Dictionary, visual_id: String, landing_ids: Array[String]) -> bool:
	if not cells_by_id.has(visual_id):
		return false
	for landing_id in landing_ids:
		if cells_by_id.has(landing_id) and _cells_are_adjacent(cells_by_id[visual_id], cells_by_id[landing_id]):
			return true
	return false

func _large_four_cell_footprint_valid(cells_by_id: Dictionary, landing_ids: Array[String], visual_ids: Array[String], axis: String, lot_side: String) -> bool:
	if landing_ids.size() != 2 or visual_ids.size() != 4 or visual_ids.has(""):
		return false
	var unique_visual_ids: Dictionary = {}
	for visual_id in visual_ids:
		if not cells_by_id.has(visual_id) or unique_visual_ids.has(visual_id): return false
		unique_visual_ids[visual_id] = true
	for landing_id in landing_ids:
		if not cells_by_id.has(landing_id) or unique_visual_ids.has(landing_id): return false
	var delta := _face_delta(lot_side)
	if delta == Vector2i.ZERO: return false
	var front_a: Dictionary = cells_by_id[visual_ids[0]]
	var front_b: Dictionary = cells_by_id[visual_ids[1]]
	if axis == "HORIZONTAL":
		if int(front_a.get("row", -999)) != int(front_b.get("row", -999)) or abs(int(front_a.get("col", -999)) - int(front_b.get("col", -999))) != 1: return false
	elif axis == "VERTICAL":
		if int(front_a.get("col", -999)) != int(front_b.get("col", -999)) or abs(int(front_a.get("row", -999)) - int(front_b.get("row", -999))) != 1: return false
	else:
		return false
	for index in range(2):
		var landing: Dictionary = cells_by_id[landing_ids[index]]
		var front: Dictionary = cells_by_id[visual_ids[index]]
		var rear: Dictionary = cells_by_id[visual_ids[index + 2]]
		if not _matches_offset(landing, front, delta) or not _matches_offset(front, rear, delta): return false
	return true

func _face_delta(face: String) -> Vector2i:
	match face:
		"NORTH": return Vector2i(0, -1)
		"SOUTH": return Vector2i(0, 1)
		"WEST": return Vector2i(-1, 0)
		"EAST": return Vector2i(1, 0)
	return Vector2i.ZERO

func _matches_offset(from_cell: Dictionary, to_cell: Dictionary, delta: Vector2i) -> bool:
	return int(to_cell.get("col", -999)) - int(from_cell.get("col", -999)) == delta.x \
		and int(to_cell.get("row", -999)) - int(from_cell.get("row", -999)) == delta.y

func _edge_key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

func _opposite_face(face: String) -> String:
	match face:
		"NORTH": return "SOUTH"
		"SOUTH": return "NORTH"
		"EAST": return "WEST"
		"WEST": return "EAST"
		_: return ""

func _same_members(left: Array[String], right: Array[String]) -> bool:
	return left.size() == right.size() and _subset_of(left, right) and _subset_of(right, left)

func _subset_of(candidate: Array[String], allowed: Array[String]) -> bool:
	for item in candidate:
		if item not in allowed:
			return false
	return true

func _as_string_array(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	if not raw is Array:
		return result
	for value in raw:
		if not value is String:
			return []
		result.append(str(value))
	return result

func _duplicate_dictionary(raw: Variant) -> Dictionary:
	return Dictionary(raw).duplicate(true) if raw is Dictionary else {}
