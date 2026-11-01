extends Node3D

## ART-03 only visualizes the approved map-F data. It deliberately does not
## create a GameState, buy properties, trigger functions, or replace main.tscn.

const OriginalEnvironment=preload("res://scripts/map_f_original_environment.gd")
const OriginalRoad=preload("res://scripts/map_f_original_runtime_roads.gd")
const LAYOUT_PATH := "res://data/map-f-v3.json"
const FOUNDATION_KIT: PackedScene = preload("res://assets/map_f/map_f_foundation_kit.glb")
const BOARD_PROP_KIT: PackedScene = preload("res://assets/map_f_board_prop_kit/map_f_board_prop_kit.glb")
const TERRAIN_CLUSTER_KIT: PackedScene = preload("res://assets/map_f_terrain_cluster_kit/map_f_terrain_cluster_kit.glb")
const GROUND_ACCENT_KIT: PackedScene = preload("res://assets/map_f_ground_accents_v5/ground_accents.glb")
const COMPOSED_LANDSCAPE_KIT: PackedScene = preload("res://assets/map_f_landscape_v9/landscape.glb")
const GROUND_PATTERN: Shader = preload("res://shaders/map_f_ground_pattern.gdshader")
const REGIONAL_GROUND: Shader = preload("res://shaders/map_f_regional_ground.gdshader")
const GroundDistance = preload("res://scripts/map_f_ground_distance.gd")
const LotBatches=preload("res://scripts/map_f_original_lot_frames.gd")
const RoadBatches = preload("res://scripts/map_f_road_batches.gd")
const ROAD_SURFACE: Shader = preload("res://shaders/map_f_road_surface.gdshader")
const SCENIC_WATER: Shader = preload("res://shaders/map_f_scenic_water.gdshader")
const SCENIC_CUTAWAY: Shader = preload("res://shaders/map_f_scenic_cutaway.gdshader")
const VALLEY_SCENERY_SCENE: PackedScene = preload("res://assets/region_site_kit/valley_energy_site_kit.glb")
const WULING_SCENERY_SCENE: PackedScene = preload("res://assets/region_site_kit/wuling_research_site_kit.glb")
const GROUND_TILE_TYPES := ["CARD_SHOP", "BANK", "MAGIC_HOUSE", "RANDOM_EVENT", "START"]
const GROUND_TILE_TEXTURES := {
	"CARD_SHOP":preload("res://assets/asset9_ground/card_shop.svg"),
	"BANK":preload("res://assets/asset9_ground/bank.svg"),
	"MAGIC_HOUSE":preload("res://assets/asset9_ground/magic_house.svg"),
	"RANDOM_EVENT":preload("res://assets/asset9_ground/random_event.svg"),
	"START":preload("res://assets/asset9_ground/start.svg"),
}

const CELL_SIZE := 1.25
const OWNER_COLORS := [Color("f3bd60"), Color("65bfdc"), Color("c394dc"), Color("84c2a6")]
const TERRAIN_MARGIN := 5.0
const FUNCTION_MARKER_SCALE := CELL_SIZE / 2.1
const SCENERY_SPECS := [
	{
		"key": "VALLEY_SCENERY",
		"node_name": "ValleyEnergyBackground",
		"scene": VALLEY_SCENERY_SCENE,
		"asset": "res://assets/region_site_kit/valley_energy_site_kit.glb",
		"position": Vector3(-36.0, 0.0, 8.0),
		"scale": 0.65,
	},
	{
		"key": "WULING_SCENERY",
		"node_name": "WulingResearchBackground",
		"scene": WULING_SCENERY_SCENE,
		"asset": "res://assets/region_site_kit/wuling_research_site_kit.glb",
		"position": Vector3(36.0, 0.0, -8.0),
		"scale": 0.65,
	},
]

var _lot_owner_materials:Dictionary={}
var _lot_render_batches:Node3D
var _layout: Dictionary = {}
var _cells_by_id: Dictionary = {}
var _road_connections: Dictionary = {}
var _build_summary: Dictionary = {}
var _lot_metadata: Dictionary = {}
var _camera: Camera3D
var _camera_modes: Dictionary = {}
var _materials: Dictionary = {}
var _road_materials: Dictionary = {}
var _scenic_meshes: Array[MeshInstance3D] = []
var _focused_cell := ""
var _ground_mask: Dictionary = {}
var _road_batches: Dictionary = {}
var _owner_colors: Dictionary = {}
var _shown_lot_states: Dictionary = {}

func _ready() -> void:
	_layout = _load_layout()
	if _layout.is_empty():
		return
	_build_materials()
	_build_environment()
	_build_board()
	_lot_render_batches=LotBatches.new();_lot_render_batches.name="LotRenderBatches";add_child(_lot_render_batches);_lot_render_batches.build(self)
	set_meta("event_lot_batches",true)
	# The production bridge supplies the new complete-object scenery layer.
	# Older art scenes remain available through an explicit project setting.
	var legacy_scenery := bool(ProjectSettings.get_setting("production/use_legacy_scenery", false))
	if legacy_scenery:
		_build_gate_reference()
		_build_scenery()
		_build_landscape()
		_build_ground_details()
		_cache_scenic_meshes(get_node("LandscapeClusters"))
		_cache_scenic_meshes(get_node("GroundAccents"))
	_build_camera()
	if legacy_scenery:
		var original_environment:=OriginalEnvironment.new();original_environment.name="OriginalRichmanEnvironment";add_child(original_environment);original_environment.build(self)
	var original_road:=OriginalRoad.new();original_road.name="OriginalRuntimeRoad";add_child(original_road);original_road.build(self)
	# Embedded viewports may initially be only 2x2 while their Control lays out.
	# Recompute screen-space cutouts after resize, without polling every frame.
	_camera.get_viewport().size_changed.connect(_update_scenic_cutaway, CONNECT_DEFERRED)
	_build_hud()
	set_camera_mode("OVERVIEW")

func _load_layout() -> Dictionary:
	if not FileAccess.file_exists(LAYOUT_PATH):
		push_error("ART03_MAP_F_LAYOUT_MISSING %s" % LAYOUT_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	if not (parsed is Dictionary):
		push_error("ART03_MAP_F_LAYOUT_INVALID_JSON")
		return {}
	var layout: Dictionary = parsed
	if str(layout.get("baseline_id", "")) != "MAP-F-V3-COMPLETE-BOARD":
		push_error("ART03_MAP_F_LAYOUT_WRONG_BASELINE")
		return {}
	for cell_value in layout.get("cells", []):
		var cell: Dictionary = cell_value
		_cells_by_id[str(cell.get("cell_id", ""))] = cell
	for navigation in layout.get("navigation", []):
		_road_connections[str(navigation.get("cell_id", ""))] = navigation.get("allowed_adjacent_cell_ids", []).duplicate()
	return layout

func _make_material(color: Color, roughness: float = 0.68, emission: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.04
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	return material

func _empty_lawn_texture() -> ImageTexture:
	# One shared painted surface adds a readable parcel edge and quiet mowing
	# grain without placing any object on an unbuilt property or adding draw calls.
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			var edge := mini(mini(x, 127 - x), mini(y, 127 - y))
			var band := int(floori(float(x + y) / 14.0)) % 2
			var grain := float((x * 37 + y * 61 + x * y * 7) % 17) / 16.0
			var shade := 0.93 + (0.045 if band == 0 else -0.025) + (grain - 0.5) * 0.035
			if edge < 4:
				shade = 0.72
			elif edge < 7:
				shade = 0.99
			elif edge < 11:
				shade = 0.80
			image.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _build_materials() -> void:
	_materials = {
		"terrain_valley": _make_material(Color("726951"), 0.88),
		"terrain_wuling": _make_material(Color("536d5d"), 0.88),
		"road": _make_material(Color("b6ae95"), 0.82),
		"road_edge": _make_material(Color("637174"), 0.82),
		"road_bed": _make_material(Color("3c4748"), 0.92),
		"standard_valley": _make_material(Color("a19b89"), 0.74),
		"standard_wuling": _make_material(Color("9fa393"), 0.74),
		"large": _make_material(Color("b96654"), 0.68),
		"unbuilt_lawn": _make_material(Color("547643"), 0.90),
		"lot_front": _make_material(Color("e7e4cf"), 0.42, 0.12),
		"CARD_SHOP": _make_material(Color("4d90cf"), 0.48, 0.10),
		"BANK": _make_material(Color("4cae84"), 0.48, 0.10),
		"MAGIC_HOUSE": _make_material(Color("a66bbb"), 0.48, 0.10),
		"RANDOM_EVENT": _make_material(Color("d66e63"), 0.48, 0.10),
		"START": _make_material(Color("d9ae43"), 0.45, 0.10),
		"marker_detail": _make_material(Color("eff4f1"), 0.35, 0.10),
		"gate_pedestal": _make_material(Color("274a56"), 0.70),
	}
	var lawn := _materials["unbuilt_lawn"] as StandardMaterial3D
	lawn.albedo_texture = _empty_lawn_texture()
	lawn.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func _ground_material(base_color: Color, dark_color: Color, paving: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GROUND_PATTERN
	material.set_shader_parameter("base_color", base_color)
	material.set_shader_parameter("dark_color", dark_color)
	material.set_shader_parameter("paving_strength", paving)
	material.set_shader_parameter("grain_strength", 0.008)
	material.set_shader_parameter("patch_scale", 0.12)
	material.set_shader_parameter("seed", 17.0)
	return material

func _build_environment() -> void:
	_ground_mask = GroundDistance.build(_layout, CELL_SIZE, TERRAIN_MARGIN)
	var regional_material := ShaderMaterial.new()
	regional_material.shader = REGIONAL_GROUND
	regional_material.set_shader_parameter("ground_distance_mask", _ground_mask.texture)
	regional_material.set_shader_parameter("mask_world_min", _ground_mask.world_min)
	regional_material.set_shader_parameter("mask_world_size", _ground_mask.world_size)
	_materials["terrain_valley"] = regional_material
	_materials["terrain_wuling"] = regional_material
	var water_material := ShaderMaterial.new()
	water_material.shader = SCENIC_WATER
	_materials["scenic_water"] = water_material
	# A broad exterior sea needs a quieter response than small court basins.
	var sea_material := water_material.duplicate() as ShaderMaterial
	sea_material.set_shader_parameter("base_color", Color("437d80"))
	sea_material.set_shader_parameter("deep_color", Color("315f6a"))
	sea_material.set_shader_parameter("broad_scale", .28)
	sea_material.set_shader_parameter("ripple_strength", .12)
	sea_material.set_shader_parameter("roughness_value", .44)
	sea_material.set_shader_parameter("specular_value", .38)
	sea_material.set_shader_parameter("normal_strength", .075)
	_materials["surrounding_water"] = sea_material
	var environment := WorldEnvironment.new()
	environment.name = "Environment"
	var data := Environment.new()
	data.background_mode = Environment.BG_COLOR
	data.background_color = Color("426774")
	# A sky gradient provides directional ambient and material reflections even
	# with the existing solid background. Keep UI outside the 3D tonemapper.
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("839daa")
	sky_material.sky_horizon_color = Color("d6d8ca")
	sky_material.ground_horizon_color = Color("a8afa1")
	sky_material.ground_bottom_color = Color("4d594f")
	sky_material.sky_curve = 0.30
	sky_material.ground_curve = 0.18
	var sky := Sky.new()
	sky.sky_material = sky_material
	data.sky = sky
	data.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	data.ambient_light_color = Color("d6dfde")
	data.ambient_light_energy = 0.48
	data.ambient_light_sky_contribution = 0.70
	data.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	data.tonemap_mode = Environment.TONE_MAPPER_ACES
	data.tonemap_exposure = 0.58
	data.ssao_enabled = true
	data.ssao_radius = 0.45
	data.ssao_intensity = 0.65
	environment.environment = data
	add_child(environment)
	var light := DirectionalLight3D.new()
	light.name = "KeyLight"
	light.rotation_degrees = Vector3(-58.0, -28.0, 0.0)
	light.light_energy = 0.85
	light.light_color = Color("fff4df")
	light.shadow_enabled = true
	add_child(light)
	var rim := DirectionalLight3D.new()
	rim.name = "CoolCharacterFill"
	rim.rotation_degrees = Vector3(-28.0, 142.0, 0.0)
	rim.light_color = Color("b7d5ed")
	rim.light_energy = 0.10
	rim.shadow_enabled = false
	add_child(rim)
	var fill := OmniLight3D.new()
	fill.name = "WarmFill"
	fill.position = Vector3(0.0, 18.0, 4.0)
	fill.light_color = Color("ffb37e")
	fill.light_energy = 0.06
	fill.omni_range = 80.0
	add_child(fill)

func _build_board() -> void:
	var grid: Dictionary = _layout.get("grid", {})
	var width := int(grid.get("width", 0))
	var height := int(grid.get("height", 0))
	if width <= 0 or height <= 0:
		push_error("ART03_MAP_F_GRID_INVALID")
		return
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	add_child(terrain)
	var terrain_width := float(width) * CELL_SIZE + TERRAIN_MARGIN * 2.0
	var terrain_depth := float(height) * CELL_SIZE + TERRAIN_MARGIN * 2.0
	_add_box(terrain, "ValleyTerrain", Vector3(terrain_width * 0.5, 0.18, terrain_depth), Vector3(-terrain_width * 0.25, -0.18, 0.0), _materials["terrain_valley"])
	_add_box(terrain, "WulingTerrain", Vector3(terrain_width * 0.5, 0.18, terrain_depth), Vector3(terrain_width * 0.25, -0.18, 0.0), _materials["terrain_wuling"])
	_add_box(terrain, "IslandFoundation", Vector3(terrain_width, 1.60, terrain_depth), Vector3(0, -.92, 0), _make_material(Color("686f60")))
	_add_box(terrain, "SurroundingWater", Vector3(240, .1, 180), Vector3(0, -2.05, 0), _materials["surrounding_water"])

	var roads := Node3D.new()
	roads.name = "Roads"
	add_child(roads)
	var road_count := 0
	for cell_value in _layout.get("cells", []):
		var cell: Dictionary = cell_value
		if bool(cell.get("walkable", false)):
			_add_road_cell(roads, cell)
			road_count += 1
	_road_batches = RoadBatches.build(roads, self)

	var lots := Node3D.new()
	lots.name = "Lots"
	add_child(lots)
	var standard_count := 0
	var large_count := 0
	for property_value in _layout.get("properties", []):
		var property: Dictionary = property_value
		if _add_property_lot(lots, property):
			if str(property.get("size", "")) == "LARGE_TWO_TILE":
				large_count += 1
			else:
				standard_count += 1

	var functions := Node3D.new()
	functions.name = "Functions"
	add_child(functions)
	var function_counts: Dictionary = {}
	var function_asset_counts: Dictionary = {}
	for function_value in _layout.get("functions", []):
		var function_data: Dictionary = function_value
		if _add_function_marker(functions, function_data):
			var function_type := str(function_data.get("type", ""))
			function_counts[function_type] = int(function_counts.get(function_type, 0)) + 1
			if function_type in GROUND_TILE_TYPES: function_asset_counts[function_type] = int(function_asset_counts.get(function_type, 0)) + 1

	_build_summary = {
		"baseline_id": str(_layout.get("baseline_id", "")),
		"road_cells": road_count,
		"road_source_meshes": _road_batches.source_count,
		"road_render_batches": _road_batches.batch_count,
		"standard_lots": standard_count,
		"large_lots": large_count,
		"function_count": int(_layout.get("functions", []).size()),
		"function_types": function_counts,
		"ground_tile_marker_types": function_asset_counts,
		"corner_clearances": int(_layout.get("corner_clearances", []).size()),
		"cell_size": CELL_SIZE,
		"scenery_count": SCENERY_SPECS.size(),
		"runtime_scope": "STATIC_VISUAL_ONLY",
		"regional_ground_mask_size": [_ground_mask.size.x, _ground_mask.size.y],
		"regional_ground_protected_cells": _ground_mask.occupied.size(),
		"regional_ground_nonzero_samples": _ground_mask.nonzero_samples,
	}

func _world_for_cell(cell: Dictionary) -> Vector3:
	var grid: Dictionary = _layout.get("grid", {})
	var width := int(grid.get("width", 0))
	var height := int(grid.get("height", 0))
	return Vector3((float(cell.get("col", 0)) - (float(width) - 1.0) * 0.5) * CELL_SIZE, 0.0, (float(cell.get("row", 0)) - (float(height) - 1.0) * 0.5) * CELL_SIZE)

func _cell_for_id(cell_id: String) -> Dictionary:
	return _cells_by_id.get(cell_id, {})

func _add_box(parent: Node3D, name: String, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = position
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(node)
	return node

func _add_cylinder(parent: Node3D, name: String, radius: float, height: float, position: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 28
	node.mesh = mesh
	node.position = position
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(node)
	return node

func _add_road_cell(parent: Node3D, cell: Dictionary) -> void:
	var road := _add_box(parent, "Road_" + str(cell.get("cell_id", "")), Vector3(CELL_SIZE * 0.97, 0.11, CELL_SIZE * 0.97), _world_for_cell(cell) + Vector3(0.0, 0.05, 0.0), _road_surface_for(cell))
	road.set_meta("cell_id", str(cell.get("cell_id", "")))
	_add_box(road,"ContinuousRoadBed",Vector3(CELL_SIZE,.07,CELL_SIZE),Vector3(0,-.025,0),_materials["road_bed"])
	# Mark only exterior edges; adjacent road tiles remain one continuous lane.
	for direction in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var neighbor_id := "F3-C%02d-R%02d" % [int(cell.col)+direction.x,int(cell.row)+direction.y]
		if bool(_cell_for_id(neighbor_id).get("walkable",false)): continue
		var edge_size := Vector3(.032,.018,CELL_SIZE*.82) if direction.x!=0 else Vector3(CELL_SIZE*.82,.018,.032)
		var edge_position := Vector3(direction.x*CELL_SIZE*.41,.065,direction.y*CELL_SIZE*.41)
		var curb := _add_box(road,"RoadEdge",edge_size,edge_position,_materials["road_edge"])
		curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _road_surface_for(cell: Dictionary) -> ShaderMaterial:
	var connections := Vector4.ZERO
	var directions := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for index in range(directions.size()):
		var direction: Vector2i = directions[index]
		var neighbor_id := "F3-C%02d-R%02d" % [int(cell.col) + direction.x, int(cell.row) + direction.y]
		connections[index] = 1.0 if neighbor_id in _road_connections.get(str(cell.cell_id), []) else 0.0
	var valley := _world_for_cell(cell).x < 0.0
	var key := str(connections) + str(valley)
	if _road_materials.has(key):
		return _road_materials[key] as ShaderMaterial
	var material := ShaderMaterial.new()
	material.shader = ROAD_SURFACE
	material.set_shader_parameter("stone_color", Color("92877b") if valley else Color("86938c"))
	material.set_shader_parameter("edge_color", Color("575552") if valley else Color("4f5e59"))
	material.set_shader_parameter("marking_color", Color("aca69a") if valley else Color("a9b9ad"))
	material.set_shader_parameter("exits", connections)
	_road_materials[key] = material
	return material

func _add_property_lot(parent: Node3D, property: Dictionary) -> bool:
	var property_id := str(property.get("property_id", ""))
	var visual_ids: Array = property.get("visual_lot_cell_ids", [])
	if property_id.is_empty() or visual_ids.is_empty():
		push_error("ART03_PROPERTY_MISSING_VISUAL_LOT " + property_id)
		return false
	var is_large := str(property.get("size", "")) == "LARGE_TWO_TILE"
	# The enum is retained for transaction compatibility. R2 large lots have a
	# two-cell road-facing row and a second rear row, never a 2x1 visual lot.
	if is_large and visual_ids.size() != 4:
		push_error("ASSET6_R2_LARGE_PROPERTY_FOOTPRINT_INVALID " + property_id)
		return false
	var center := Vector3.ZERO
	for visual_id_value in visual_ids:
		var visual_cell := _cell_for_id(str(visual_id_value))
		if visual_cell.is_empty():
			push_error("ART03_PROPERTY_UNKNOWN_VISUAL_CELL " + property_id)
			return false
		center += _world_for_cell(visual_cell)
	center /= float(visual_ids.size())
	var presentation: Dictionary = property.get("presentation", {})
	var axis := str(presentation.get("road_axis", ""))
	var lot_root := Node3D.new()
	lot_root.name = "Lot_" + property_id
	lot_root.position = center
	lot_root.set_meta("property_id", property_id)
	lot_root.set_meta("lot_side", str(presentation.get("lot_side", "")))
	lot_root.set_meta("entrance_faces", str(presentation.get("entrance_faces", "")))
	lot_root.set_meta("road_axis", axis)
	lot_root.set_meta("r2_footprint_cells", Vector2i(2, 2) if is_large else Vector2i(1, 1))
	parent.add_child(lot_root)
	var lot_size := Vector3(CELL_SIZE * 0.76, 0.10, CELL_SIZE * 0.76)
	if is_large:
		# This is a 2x2 base, not a stretched legacy model. Candidate building
		# fitting below remains uniform XZ scaling via FootprintFit.fit_xz().
		lot_size = Vector3(CELL_SIZE * 1.76, 0.10, CELL_SIZE * 1.76)
	# R3: every unbuilt lot starts as plain lawn. Ownership colours are applied
	# only after construction, so an owned empty lot remains visibly empty.
	_add_box(lot_root, "EmptyLotBase", lot_size, Vector3(0.0, 0.05, 0.0), _materials["unbuilt_lawn"])
	var face := str(presentation.get("entrance_faces", ""))
	var face_vector := _face_vector(face)
	var edge_distance: float = (lot_size.z if absf(face_vector.z)>0 else lot_size.x) * 0.34
	var strip_size := Vector3(lot_size.x * 0.42, 0.035, 0.10) if abs(face_vector.z) > 0.0 else Vector3(0.10, 0.035, lot_size.z * 0.42)
	var strip := _add_box(lot_root, "RoadFacingEmptyLotMarker", strip_size, face_vector * edge_distance + Vector3(0.0, 0.12, 0.0), _materials["lot_front"])
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# R3 allows purchase/ownership indicators without prebuilding the empty land.
	# A small road-facing for-sale placard is legible nearby; it is not a house.
	var sign := Node3D.new()
	sign.name = "AvailableLotSign"
	sign.position = face_vector * edge_distance
	lot_root.add_child(sign)
	var post := _add_box(sign, "Stake", Vector3(0.045, 0.30, 0.045), Vector3(0, 0.25, 0), _materials["lot_front"])
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	post.visibility_range_end = 32.0
	if not _materials.has("sale_board"):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("fff4d6")
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials["sale_board"] = material
	var panel := MeshInstance3D.new()
	panel.name = "SaleBoard"
	var panel_mesh := QuadMesh.new()
	panel_mesh.size = Vector2(0.56, 0.27)
	panel.mesh = panel_mesh
	panel.material_override = _materials["sale_board"]
	panel.position.y = 0.48
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.visibility_range_end = 13.0
	panel.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	panel.visibility_range_end_margin = 3.0
	sign.add_child(panel)
	var placard := Label3D.new()
	placard.name = "ForSale"
	placard.text = "待售"
	placard.font_size = 42
	placard.pixel_size = 0.0048
	placard.modulate = Color("835b2e")
	placard.outline_modulate = Color("fff4d6")
	placard.outline_size = 1
	# The supported board cameras look from positive Z. Tiny separation keeps
	# the text ahead of its billboard card without disabling depth occlusion.
	placard.position = Vector3(0.0, 0.48, 0.012)
	placard.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	placard.no_depth_test = false
	placard.visibility_range_end = 13.0
	placard.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	placard.visibility_range_end_margin = 3.0
	sign.add_child(placard)
	_lot_metadata[property_id] = {
		"size": str(property.get("size", "")),
		"zone": str(property.get("zone", "")),
		"visual_lot_cell_ids": visual_ids.duplicate(),
		"road_axis": axis,
		"lot_side": str(presentation.get("lot_side", "")),
		"entrance_faces": face,
		"center": [center.x, center.y, center.z],
		"footprint_size": [lot_size.x, lot_size.z],
		"footprint_cells": [2, 2] if is_large else [1, 1],
		"fit_policy": "UNIFORM_XZ_SCALE_R2" if is_large else "UNIFORM_XZ_SCALE",
	}
	var owner_label := Label3D.new()
	owner_label.name = "OwnerLevel"
	owner_label.position = Vector3(0, 1.5, 0)
	owner_label.font_size = 32
	owner_label.pixel_size = .01
	owner_label.outline_size = 8
	owner_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	owner_label.visibility_range_end = 28
	owner_label.hide()
	lot_root.add_child(owner_label)
	return true

func _instance_board_prop(root_name: String) -> Node3D:
	var kit := BOARD_PROP_KIT.instantiate()
	var source := kit.find_child(root_name, true, false)
	if source == null or not source is Node3D:
		kit.free()
		push_error("MAP_F_BOARD_PROP_ROOT_MISSING " + root_name)
		return null
	var duplicate := (source as Node3D).duplicate()
	kit.free()
	return duplicate as Node3D
func _face_vector(face: String) -> Vector3:
	match face:
		"NORTH": return Vector3(0.0, 0.0, -1.0)
		"SOUTH": return Vector3(0.0, 0.0, 1.0)
		"WEST": return Vector3(-1.0, 0.0, 0.0)
		"EAST": return Vector3(1.0, 0.0, 0.0)
		_: return Vector3.ZERO

func _ground_tile_material(function_type: String) -> StandardMaterial3D:
	var key := "ground_tile_" + function_type
	if _materials.has(key):
		return _materials[key] as StandardMaterial3D
	# Imported Texture2D resources preserve Godot's exported resource remapping.
	var material := StandardMaterial3D.new()
	material.albedo_texture = GROUND_TILE_TEXTURES[function_type]
	material.roughness = 0.78
	if function_type == "MAGIC_HOUSE":
		material.emission_enabled = true
		material.emission = Color.WHITE
		material.emission_texture = preload("res://assets/asset9_ground/magic_house_emission.svg")
		# Black mask pixels must emit nothing; ADD turns the entire tile white.
		material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		material.emission_energy_multiplier = 1.35
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials[key] = material
	return material

func _add_function_marker(parent: Node3D, function_data: Dictionary) -> bool:
	var function_id := str(function_data.get("function_id", ""))
	var function_type := str(function_data.get("type", ""))
	var landing_cell_id := str(function_data.get("landing_cell_id", ""))
	var landing_cell := _cell_for_id(landing_cell_id)
	if function_id.is_empty() or function_type not in GROUND_TILE_TYPES or landing_cell.is_empty():
		push_error("ART03_FUNCTION_INVALID " + function_id)
		return false
	var material := _ground_tile_material(function_type)
	if material == null:
		return false
	var marker := Node3D.new()
	marker.name = "Function_" + function_id
	marker.position = _world_for_cell(landing_cell)
	marker.set_meta("function_id", function_id)
	marker.set_meta("function_type", function_type)
	marker.set_meta("landing_cell_id", landing_cell_id)
	marker.set_meta("road_ground_only", true)
	parent.add_child(marker)
	# A flat printed surface on the existing road, not a building or new tile.
	var tile := MeshInstance3D.new()
	tile.name = "GroundFunctionTile"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * CELL_SIZE * 0.97
	tile.mesh = plane
	tile.position.y = 0.118
	tile.material_override = material
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.set_meta("asset_source", "REFERENCE_DRIVEN_EDITABLE_GROUND_GRAPHIC")
	tile.set_meta("artwork_path", "res://assets/asset9_ground/" + function_type.to_lower() + ".svg")
	marker.add_child(tile)
	var caption := Label3D.new()
	caption.name = "GroundFunctionCaption"
	caption.text = str({"CARD_SHOP":"卡店", "BANK":"银行", "MAGIC_HOUSE":"魔法屋", "RANDOM_EVENT":"事件", "START":"起点"}.get(function_type, ""))
	caption.font_size = 26
	caption.pixel_size = 0.01
	caption.position = Vector3(0, 0.65, 0)
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.outline_size = 8
	caption.visibility_range_end = 30
	marker.add_child(caption)
	return true

func _build_gate_reference() -> void:
	var assets := Node3D.new()
	assets.name = "ReferenceDrivenAssets"
	add_child(assets)
	var loaded := FOUNDATION_KIT.instantiate()
	var gate_source := loaded.find_child("VLY_GATE_V2_ROOT", true, false)
	if gate_source == null:
		push_error("ART03_GATE_ROOT_MISSING")
		loaded.free()
		return
	var gate_copy := gate_source.duplicate()
	loaded.free()
	if not (gate_copy is Node3D):
		push_error("ART03_GATE_ROOT_NOT_NODE3D")
		gate_copy.free()
		return
	var grid: Dictionary = _layout.get("grid", {})
	var width := float(grid.get("width", 0)) * CELL_SIZE
	var depth := float(grid.get("height", 0)) * CELL_SIZE
	var pedestal := Node3D.new()
	pedestal.name = "GateReferencePedestal"
	pedestal.position = Vector3(-width * 0.5 - 2.5, 0.0, -depth * 0.5 + 4.0)
	pedestal.set_meta("non_playable_reference_display", true)
	assets.add_child(pedestal)
	_add_box(pedestal, "PedestalBase", Vector3(CELL_SIZE * 3.1, 0.20, CELL_SIZE * 1.4), Vector3(0.0, -0.02, 0.0), _materials["gate_pedestal"])
	var gate: Node3D = gate_copy as Node3D
	gate.name = "ValleyGateV2Sample"
	gate.position = Vector3(0.0, 0.10, 0.0)
	gate.scale = Vector3.ONE * (CELL_SIZE / 4.0)
	gate.rotation.y = PI
	gate.set_meta("source_asset", "assets/models/map_f_foundation_kit/valley_gate_v2.glb")
	gate.set_meta("scope", "non_playable reference-driven art display only")
	pedestal.add_child(gate)

func _build_scenery() -> void:
	var scenery := Node3D.new()
	scenery.name = "ScenicBackground"
	scenery.set_meta("scope", "DEVELOPMENT_SCENERY_ONLY_NO_GAMEPLAY_MUTATION")
	add_child(scenery)
	for spec_value in SCENERY_SPECS:
		var spec: Dictionary = spec_value
		var scene: PackedScene = spec.get("scene")
		if scene == null:
			push_error("ART20_SCENERY_SCENE_MISSING " + str(spec.get("key", "")))
			continue
		var holder := Node3D.new()
		holder.name = str(spec.get("node_name", "Scenery"))
		holder.position = spec.get("position", Vector3.ZERO)
		holder.scale = Vector3.ONE * float(spec.get("scale", 1.0))
		holder.set_meta("scenery_key", str(spec.get("key", "")))
		holder.set_meta("source_asset", str(spec.get("asset", "")))
		holder.set_meta("scope", "DEVELOPMENT_SCENERY_ONLY_NO_GAMEPLAY_MUTATION")
		scenery.add_child(holder)
		var imported := scene.instantiate()
		if not imported is Node3D:
			push_error("ART20_SCENERY_NOT_NODE3D " + str(spec.get("key", "")))
			imported.free()
			holder.queue_free()
			continue
		imported.name = "ImportedScenery"
		holder.add_child(imported)

func _build_landscape() -> void:
	var scenery := Node3D.new()
	scenery.name = "LandscapeClusters"
	add_child(scenery)
	# Occupancy is read from the approved grid. Landscape never creates a
	# walkable node or occupies roads, lots, or corner clearance cells.
	var occupied: Dictionary = {}
	for cell_value in _layout.get("cells", []):
		var cell: Dictionary = cell_value
		if str(cell.get("kind", "")) != "OPEN_TERRAIN":
			occupied[Vector2i(int(cell.col), int(cell.row))] = true
	var kit := TERRAIN_CLUSTER_KIT.instantiate()
	var composed_kit := COMPOSED_LANDSCAPE_KIT.instantiate()
	var count := 0
	var landmark_count := 0
	# Select open district interiors from today's occupancy, not seven stale
	# anchors which can disappear when ordinary lots are added along a street.
	var court_centers := preload("res://scripts/map_f_district_layout.gd").select_courts(Array(_layout.get("cells", [])))
	var court_counts := [0, 0]
	for center in court_centers:
		var clear := true
		for dy in range(-2,3):
			for dx in range(-2,3):
				if occupied.has(center+Vector2i(dx,dy)): clear=false
		if not clear: continue
		var region := 0 if center.x < 27 else 1
		var alternate := int(court_counts[region]) % 2 == 1
		var key := "V9_VALLEY_PIPE_COURT_ROOT" if alternate else "V9_VALLEY_GROVE_ROOT"
		if region == 1:
			key = "V9_WULING_PLANTED_COURT_ROOT" if alternate else "V9_WULING_WATER_COURT_ROOT"
		var source := composed_kit.find_child(key,true,false) as Node3D
		if source == null: continue
		court_counts[region] += 1
		var landmark := source.duplicate() as Node3D
		landmark.name="Landmark_%02d_%02d" % [center.x,center.y]
		landmark.position=_world_for_cell({"col":center.x,"row":center.y})
		landmark.scale=Vector3.ONE
		landmark.rotation.y=PI*.5 if center.y%2==0 else 0.0
		landmark.set_meta("scenic_only",true)
		landmark.set_meta("clearance_radius_cells",2)
		landmark.set_meta("source_module",key)
		landmark.set_meta("grid_center",center)
		# The original display slab floated above the board. Bury its thickness
		# so its upper face remains 2 cm above the actual terrain, preserving
		# all source meshes and their relative transforms.
		landmark.position.y = _court_grounding_offset(landmark)
		_apply_scenic_water(landmark)
		_blend_scenic_ground(landmark)
		scenery.add_child(landmark)
		for dy in range(-2,3):
			for dx in range(-2,3): occupied[center+Vector2i(dx,dy)]=true
		landmark_count+=1
	for row in range(1, 32, 3):
		for col in range(1, 54, 3):
			var clear := true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if occupied.has(Vector2i(col + dx, row + dy)): clear = false
			if not clear: continue
			if (col * 7 + row * 5) % 6 == 0: continue
			var root_name := "MAPF_VALLEY_CLUSTER_ROOT" if col < 27 else "MAPF_WULING_CLUSTER_ROOT"
			if (col + row) % 7 == 0: root_name = "MAPF_INDUSTRIAL_CLUSTER_ROOT"
			if (col + row) % 11 == 0: root_name = "MAPF_WATER_EDGE_CLUSTER_ROOT"
			var source := kit.find_child(root_name, true, false) as Node3D
			if source == null: continue
			var instance := source.duplicate() as Node3D
			instance.name = "Landscape_%02d_%02d" % [col, row]
			instance.position = _world_for_cell({"col":col,"row":row})
			instance.rotation.y = float((col * 13 + row * 7) % 4) * PI * 0.5
			instance.scale = Vector3.ONE * (.76 + float((col + row) % 4) * .07)
			instance.set_meta("scenic_only", true)
			scenery.add_child(instance)
			count += 1
	kit.free()
	composed_kit.free()
	_build_summary["landscape_clusters"] = count
	_build_summary["landscape_landmarks"] = landmark_count
	_build_summary["composed_landscape_source"] = "M09/M10/M16 Blender VISUAL-09"
	_build_summary["landscape_occupied_cells"] = 0
	_build_summary["asset7_environment"] = preload("res://scripts/map_f_environment_dressing.gd").build(self, scenery)

func _court_grounding_offset(node: Node3D) -> float:
	var paving_top := _court_paving_top(node, Transform3D.IDENTITY)
	return -.07 - paving_top if is_finite(paving_top) else 0.0

func _court_paving_top(node: Node, relative: Transform3D) -> float:
	var top := -INF
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		for surface in range(mesh.mesh.get_surface_count()):
			var material := mesh.get_active_material(surface)
			if material != null and material.resource_name == "M16 dark paving":
				top = (relative * mesh.get_aabb()).end.y
	for child in node.get_children():
		var child_transform := relative
		if child is Node3D: child_transform *= child.transform
		top = maxf(top, _court_paving_top(child, child_transform))
	return top

func _blend_scenic_ground(node: Node) -> void:
	# The source grove's soil skirt should meet the board ground instead of
	# looking like a yellow display disc. Keep rocks, trunks and foliage intact.
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		for surface in range(mesh.mesh.get_surface_count()):
			var material := mesh.get_active_material(surface)
			if material != null and material.resource_name in ["M09 dry ground cover", "M09 warm earth", "M16 dark paving"]:
				mesh.set_surface_override_material(surface, _materials["terrain_valley"])
	for child in node.get_children():
		_blend_scenic_ground(child)

func _apply_scenic_water(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		if mesh.mesh != null:
			for surface in range(mesh.mesh.get_surface_count()):
				var source := mesh.mesh.surface_get_material(surface)
				if source != null and source.resource_name.to_lower().contains("water"):
					mesh.set_surface_override_material(surface, _materials["scenic_water"])
					_build_summary["scenic_water_surfaces"] = int(_build_summary.get("scenic_water_surfaces",0))+1
	for child in node.get_children(): _apply_scenic_water(child)

func _build_ground_details() -> void:
	# Scenic dressing reads the frozen occupancy; it never edits the road graph.
	var accents := Node3D.new()
	accents.name = "GroundAccents"
	add_child(accents)
	var blocked: Array[Rect2] = []
	for item in _layout.get("cells", []):
		if str(item.kind) == "OPEN_TERRAIN": continue
		var position_3d := _world_for_cell(item)
		blocked.append(Rect2(Vector2(position_3d.x, position_3d.z)-Vector2.ONE*.65, Vector2.ONE*1.30))
	# Keep generous court envelopes, but use the catalog footprint for tiny
	# street assets instead of reserving a three-metre square for each planter.
	for child in get_node("LandscapeClusters").get_children():
		if child.has_meta("asset7_environment"):
			var bounds: AABB = child.global_transform * preload("res://scripts/map_f_street_gardens.gd").local_bounds(child)
			blocked.append(Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z)).grow(.18))
			continue
		var radius := 3.08 if str(child.name).begins_with("Landmark") else 1.5
		blocked.append(Rect2(Vector2(child.position.x,child.position.z)-Vector2.ONE*radius, Vector2.ONE*radius*2.0))
	var kit := GROUND_ACCENT_KIT.instantiate()
	var basin_count := 0
	for row in range(6, 28, 5):
		for col in range(30, 52, 6):
			if basin_count >= 3: break
			var position_3d := _world_for_cell({"col":col,"row":row})
			var rect := Rect2(Vector2(position_3d.x,position_3d.z)-Vector2(1.4,1.2), Vector2(2.8,2.4))
			if not _ground_rect_clear(rect, blocked): continue
			var source := kit.find_child("V5_SHALLOW_BASIN_ROOT", true, false) as Node3D
			var copy := source.duplicate() as Node3D
			copy.name = "Basin_%02d_%02d" % [col,row]
			copy.position = position_3d
			copy.set_meta("scenic_only",true)
			_apply_scenic_water(copy)
			accents.add_child(copy)
			blocked.append(rect.grow(.3))
			basin_count += 1
	_build_summary["street_gardens"] = preload("res://scripts/map_f_street_gardens.gd").build(self,accents,blocked)
	_build_summary["street_borders"] = preload("res://scripts/map_f_street_borders.gd").build(self,accents,blocked)
	# Keep the approved continuous borders, then claim remaining open land for
	# the new larger district silhouettes before small street scenes.
	_build_summary["district_landmarks"] = preload("res://scripts/map_f_district_landmarks.gd").build(self,accents,blocked)
	_build_summary["street_scenes"] = preload("res://scripts/map_f_street_scenes.gd").build(self,accents,blocked)
	var detail_count := 0
	for row in range(1,31,2):
		for col in range(1,53,2):
			if (col*7+row*11)%5==0: continue
			var position_3d := _world_for_cell({"col":col,"row":row})
			var rect := Rect2(Vector2(position_3d.x,position_3d.z)-Vector2.ONE*.67,Vector2.ONE*1.34)
			if not _ground_rect_clear(rect,blocked): continue
			var key := "V5_VALLEY_SCRUB_ROOT" if col<27 else "V5_WULING_SHRUB_ROOT"
			var source := kit.find_child(key,true,false) as Node3D
			var copy := source.duplicate() as Node3D
			copy.name = "Scrub_%02d_%02d" % [col,row]
			copy.position = position_3d
			copy.rotation.y = float((col*3+row)%4)*PI*.5
			copy.set_meta("scenic_only",true)
			accents.add_child(copy)
			blocked.append(rect)
			detail_count += 1
	var edge := Node3D.new()
	edge.name = "TerrainEdge"
	add_child(edge)
	var width := float(_layout.grid.width)*CELL_SIZE+TERRAIN_MARGIN*2.0
	var depth := float(_layout.grid.height)*CELL_SIZE+TERRAIN_MARGIN*2.0
	var source := kit.find_child("V5_CLIFF_EDGE_ROOT",true,false) as Node3D
	for side in range(4):
		var length := width if side<2 else depth
		var count := ceili(length/4.0)
		for index in range(count):
			var t := -length*.5+(float(index)+.5)*length/float(count)
			var copy := source.duplicate() as Node3D
			copy.name = "Cliff_%d_%02d" % [side,index]
			copy.position = Vector3(t,0,(-1.0 if side==0 else 1.0)*depth*.5) if side<2 else Vector3((-1.0 if side==2 else 1.0)*width*.5,0,t)
			copy.rotation.y = 0.0 if side<2 else PI*.5
			copy.scale.x = length/float(count)/4.0
			copy.set_meta("scenic_only",true)
			edge.add_child(copy)
	kit.free()
	_build_summary["ground_accents"] = detail_count
	_build_summary["scenic_basins"] = basin_count
	_build_summary["cliff_segments"] = edge.get_child_count()

func _ground_rect_clear(rect: Rect2, blocked: Array[Rect2]) -> bool:
	for other in blocked:
		if rect.intersects(other): return false
	return true

func update_lot_states(properties: Dictionary) -> void:
	_shown_lot_states = properties.duplicate(true)
	for property_id in _lot_metadata:
		var lot := get_node_or_null("Lots/Lot_" + str(property_id))
		if lot == null: continue
		var state: Dictionary = properties.get(property_id, {})
		var building: Dictionary = state.get("building_state", {})
		var built := int(building.get("level", 0)) > 0
		var sign := lot.get_node_or_null("AvailableLotSign") as Node3D
		if sign != null:
			sign.visible = not built
			var sale_label := sign.get_node_or_null("ForSale") as Label3D
			if sale_label != null: sale_label.text = "待售" if int(state.get("owner_id", -1)) < 0 else "空地"
		var owner := int(state.get("owner_id", -1))
		var base := lot.get_node_or_null("EmptyLotBase") as MeshInstance3D
		if base != null:
			if not built:
				base.material_override = _materials["unbuilt_lawn"]
			elif owner >= 0:
				base.material_override = _lot_owner_material(_owner_color(owner))
			else:
				# Bankruptcy can leave a real building with no owner. Keep its
				# neutral lot treatment rather than turning it back into empty lawn.
				base.material_override = _lot_owner_material(Color("9baba9"))
		var label := lot.get_node_or_null("OwnerLevel") as Label3D
		if label != null:
			label.visible = built
			# Two short lines stay narrower than a single lot at the street camera.
			label.text = ("%d号\n%d级" % [owner+1, int(building.get("level", 0))]) if owner >= 0 else ("无主\n%d级" % int(building.get("level", 0)))
			label.modulate = _owner_color(owner) if owner >= 0 else Color("dddddd")

	if _lot_render_batches!=null:_lot_render_batches.sync()

func _lot_owner_material(color:Color) -> StandardMaterial3D:
	if not _lot_owner_materials.has(color):_lot_owner_materials[color]=_make_material(color)
	return _lot_owner_materials[color]

func set_owner_colors(colors: Dictionary) -> void:
	if _owner_colors == colors: return
	_owner_colors = colors.duplicate(true)
	if not _shown_lot_states.is_empty():
		update_lot_states(_shown_lot_states)

func _owner_color(owner: int) -> Color:
	var fallback: Color = OWNER_COLORS[posmod(owner, OWNER_COLORS.size())]
	return Color.from_string(str(_owner_colors.get(owner, "")), fallback)

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "MapCamera"
	_camera.fov = 48.0
	_camera.current = true
	add_child(_camera)
	var grid: Dictionary = _layout.get("grid", {})
	var width := float(grid.get("width", 0)) * CELL_SIZE
	var depth := float(grid.get("height", 0)) * CELL_SIZE
	_camera_modes = {
		"OVERVIEW": {"position": Vector3(0.0, width * .76, depth * .78), "target": Vector3.ZERO},
		# These are review cameras, not arbitrary map quadrants: LEFT frames the
		# three active left-side double lots, CENTER frames the central junctions,
		# and RIGHT frames the Wuling research lot.  They keep a road run in view
		# while making the candidate building footprint legible at 1280x820.
		"LEFT": {"position": Vector3(-25.0, 16.0, -1.0), "target": Vector3(-25.0, 0.0, -13.0)},
		"CENTER": {"position": Vector3(0.0, 17.0, 4.0), "target": Vector3(0.0, 0.0, -7.0)},
		"RIGHT": {"position": Vector3(22.0, 16.0, -2.0), "target": Vector3(22.0, 0.0, -14.0)},
		"SCENERY_VALLEY": {"position": Vector3(-36.0, 8.0, 25.0), "target": Vector3(-36.0, 0.0, 8.0)},
		"SCENERY_WULING": {"position": Vector3(36.0, 8.0, 9.0), "target": Vector3(36.0, 0.0, -8.0)},
	}

func focus_cell(cell_id: String) -> bool:
	if _camera == null or not _cells_by_id.has(cell_id):
		return false
	var target := _world_for_cell(_cell_for_id(cell_id))
	_camera.fov = 40.0
	_camera.h_offset = 0.0
	_camera.position = target + Vector3(8.0, 13.0, 12.0)
	_camera.look_at(target + Vector3(0.0, 0.15, 0.0), Vector3.UP)
	_focused_cell = cell_id
	_set_environment_lod(false)
	_update_scenic_cutaway()
	return true
func set_interaction_focus(enabled: bool) -> void:
	# Presentation only: keep the actor in the clear left half of a side sheet.
	# Never move a pawn or change the selected cell to make room for the UI.
	if _camera != null:
		_camera.h_offset = 4.0 if enabled else 0.0
		_update_scenic_cutaway()

func _cache_scenic_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		_scenic_meshes.append(mesh)
		var originals: Array = []
		var cutaways: Array = []
		for surface in range(mesh.mesh.get_surface_count()):
			originals.append(mesh.get_surface_override_material(surface))
			var source := mesh.get_active_material(surface)
			var replacement: ShaderMaterial = null
			if source is StandardMaterial3D:
				replacement = ShaderMaterial.new()
				replacement.shader = SCENIC_CUTAWAY
				replacement.set_shader_parameter("tint",source.albedo_color)
				replacement.set_shader_parameter("roughness_value",source.roughness)
				replacement.set_shader_parameter("metallic_value",source.metallic)
			cutaways.append(replacement)
		mesh.set_meta("original_overrides",originals)
		mesh.set_meta("cutaway_materials",cutaways)
	for child in node.get_children(): _cache_scenic_meshes(child)

func _update_scenic_cutaway() -> void:
	# Only decorative vegetation/rock meshes can be cut away. Roads, lots,
	# ownership, functional buildings and characters never enter this cache.
	if _camera == null: return
	var viewport_size := _camera.get_viewport().get_visible_rect().size
	var active := not _focused_cell.is_empty() and viewport_size.x >= 32 and viewport_size.y >= 32
	var target := _world_for_cell(_cell_for_id(_focused_cell)) if active else Vector3.ZERO
	var eye := _camera.global_position + _camera.global_basis.x * _camera.h_offset
	viewport_size = viewport_size.max(Vector2.ONE)
	var focus_uv := _camera.unproject_position(target+Vector3(0,.78,0))/viewport_size if active else Vector2(-2,-2)
	# A service icon should be readable when approaching it too. Protect the
	# nearest function within two cells, independently from the pawn window.
	var ground_focus := false
	var ground_cell := ""
	var ground_center := target
	var nearest_distance_squared := pow(CELL_SIZE * 2.0, 2.0) + 0.0001
	if active:
		for function_data in _layout.get("functions", []):
			var cell_id := str(function_data.get("landing_cell_id", ""))
			var position := _world_for_cell(_cell_for_id(cell_id))
			var distance_squared := position.distance_squared_to(target)
			if distance_squared < nearest_distance_squared:
				ground_focus = true
				ground_cell = cell_id
				ground_center = position
				nearest_distance_squared = distance_squared
	var ground_target := ground_center + Vector3(0, 0.12, 0)
	var ground_uv := _camera.unproject_position(ground_target) / viewport_size if ground_focus else Vector2(-2, -2)
	var ground_radius := Vector2.ZERO
	if ground_focus:
		for offset in [Vector3(-0.6,0,-0.6), Vector3(0.6,0,-0.6), Vector3(-0.6,0,0.6), Vector3(0.6,0,0.6)]:
			var projected_offset: Vector2 = (_camera.unproject_position(ground_target + offset) / viewport_size - ground_uv).abs()
			ground_radius = ground_radius.max(projected_offset)
		ground_radius += Vector2(3,3) / viewport_size
	var hidden := 0
	for mesh in _scenic_meshes:
		var blocks := false
		if active:
			var bounds: AABB = mesh.global_transform * mesh.get_aabb()
			# A small body envelope protects the same-cell display offset too.
			bounds = bounds.grow(.22)
			blocks = bounds.intersects_segment(eye,target+Vector3(0,.55,0)) != null or bounds.intersects_segment(eye,target+Vector3(0,1.15,0)) != null
			if ground_focus:
				# A leaf can cover a star point while missing its centre ray.
				for offset in [Vector3.ZERO, Vector3(-0.6,0,-0.6), Vector3(0.6,0,-0.6), Vector3(-0.6,0,0.6), Vector3(0.6,0,0.6)]:
					if bounds.intersects_segment(eye, ground_target+offset) != null:
						blocks = true
						break
		# Never remove an entire joined tree canopy: cut only a small ellipse
		# in front of the pawn. The rest of that mesh keeps normal depth/shading.
		var originals: Array = mesh.get_meta("original_overrides")
		var cutaways: Array = mesh.get_meta("cutaway_materials")
		for surface in range(originals.size()):
			var material: ShaderMaterial = cutaways[surface]
			if blocks and material != null:
				material.set_shader_parameter("focus_uv",focus_uv)
				material.set_shader_parameter("radius_uv",Vector2(30,43)/viewport_size)
				material.set_shader_parameter("eye_position",eye)
				material.set_shader_parameter("actor_distance",eye.distance_to(target+Vector3(0,.78,0)))
				material.set_shader_parameter("ground_focus_uv",ground_uv)
				material.set_shader_parameter("ground_radius_uv",ground_radius)
				material.set_shader_parameter("ground_distance",eye.distance_to(ground_target) if ground_focus else 0.0)
				mesh.set_surface_override_material(surface,material)
			else: mesh.set_surface_override_material(surface,originals[surface])
		if blocks: hidden += 1
	_build_summary["cutaway_scenic_meshes"] = hidden
	_build_summary["protected_function_cell"] = ground_cell

func set_camera_mode(mode: String) -> bool:
	if not _camera_modes.has(mode) or _camera == null:
		return false
	var spec: Dictionary = _camera_modes[mode]
	_camera.h_offset = 0.0
	_camera.fov = 48.0
	_camera.position = spec["position"]
	_camera.look_at(spec["target"], Vector3.UP)
	_focused_cell = ""
	_set_environment_lod(mode == "OVERVIEW")
	_update_scenic_cutaway()
	return true

func _set_environment_lod(far: bool) -> void:
	var host := get_node_or_null("LandscapeClusters")
	if host == null: return
	for module in host.get_children():
		if not module.has_meta("asset7_environment"): continue
		var near_model := module.get_node_or_null("LOD0") as Node3D
		var far_model := module.get_node_or_null("LOD1") as Node3D
		if near_model != null: near_model.visible = not far or far_model == null
		if far_model != null: far_model.visible = far
	_build_summary["asset7_environment_lod"] = "lod1" if far else "lod0"
	var accents := get_node_or_null("GroundAccents") as Node3D
	if accents != null:
		preload("res://scripts/map_f_street_gardens.gd").set_lod(accents,far)
		preload("res://scripts/map_f_street_borders.gd").set_lod(accents,far)
		preload("res://scripts/map_f_street_scenes.gd").set_lod(accents,far)
		preload("res://scripts/map_f_district_landmarks.gd").set_lod(accents,far)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "PrototypeHud"
	add_child(layer)
	var label := Label.new()
	label.name = "ScopeLabel"
	label.position = Vector2(18, 16)
	label.add_theme_font_size_override("font_size", 18)
	label.text = "地图 F 静态视觉原型｜1 总览  2 左区  3 中区  4 右区\n仅验证布局、朝向、脚印与镜头；不接入购买、事件、AI 或结算。"
	layer.add_child(label)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: set_camera_mode("OVERVIEW")
			KEY_2: set_camera_mode("LEFT")
			KEY_3: set_camera_mode("CENTER")
			KEY_4: set_camera_mode("RIGHT")

func get_build_summary() -> Dictionary:
	return _build_summary.duplicate(true)

func get_lot_metadata(property_id: String) -> Dictionary:
	return _lot_metadata.get(property_id, {}).duplicate(true)
func get_world_position_for_cell_id(cell_id: String) -> Vector3:
	var cell := _cell_for_id(cell_id)
	return _world_for_cell(cell) if not cell.is_empty() else Vector3.ZERO


