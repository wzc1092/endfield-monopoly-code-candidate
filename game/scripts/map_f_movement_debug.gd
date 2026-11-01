extends Node3D

## Debug-only visual bridge between the Map F static visual scene and the
## isolated topology/movement transaction. The pawn is a neutral test marker,
## not a character asset or a gameplay participant.

const VisualScene = preload("res://map_f_visual.tscn")
const MapFGraph = preload("res://scripts/map_f_runtime_graph.gd")
const MapFMovement = preload("res://scripts/map_f_movement_transaction.gd")
const MAP_F_PATH := "res://data/map-f-v3.json"

var _visual: Node3D
var _graph
var _movement
var _pawn: Node3D
var _highlight_root: Node3D
var _hud_label: Label
var _fixture_id := ""

func _ready() -> void:
	_visual = VisualScene.instantiate()
	_visual.name = "MapFStaticVisual"
	add_child(_visual)
	_visual.set_camera_mode("LEFT")
	var static_label: Label = _visual.get_node_or_null("PrototypeHud/ScopeLabel")
	if static_label != null:
		static_label.text = "地图 F 移动可视化桥接｜1 总览  2 左区  3 中区  4 右区\n测试棋子／候选环仅验证坐标与岔路事务；不接骰子、购买、功能、AI 或结算。"
	_graph = MapFGraph.new()
	if not _graph.load_from_path(MAP_F_PATH):
		push_error("MAP_RT03_GRAPH_LOAD_FAILED " + "; ".join(_graph.get_errors()))
		return
	_build_debug_nodes()
	set_demo_fixture("BRANCH_WAIT")

func _build_debug_nodes() -> void:
	_highlight_root = Node3D.new()
	_highlight_root.name = "DebugHighlights"
	_highlight_root.set_meta("debug_only", true)
	add_child(_highlight_root)
	_pawn = Node3D.new()
	_pawn.name = "DebugPawn_NotCharacterAsset"
	_pawn.set_meta("debug_only", true)
	_pawn.set_meta("art_scope", "neutral movement QA marker; not a character asset")
	add_child(_pawn)
	var base := MeshInstance3D.new()
	base.name = "PawnBase"
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.26
	base_mesh.bottom_radius = 0.31
	base_mesh.height = 0.14
	base.mesh = base_mesh
	base.position.y = 0.10
	base.material_override = _material(Color("ffcb69"), 0.18)
	_pawn.add_child(base)
	var core := MeshInstance3D.new()
	core.name = "PawnCore"
	var core_mesh := CylinderMesh.new()
	core_mesh.top_radius = 0.16
	core_mesh.bottom_radius = 0.20
	core_mesh.height = 0.34
	core.mesh = core_mesh
	core.position.y = 0.31
	core.material_override = _material(Color("f4f8fa"), 0.06)
	_pawn.add_child(core)
	var arrow := MeshInstance3D.new()
	arrow.name = "PawnDirectionArrow"
	var arrow_mesh := PrismMesh.new()
	arrow_mesh.left_to_right = 0.30
	arrow_mesh.size = Vector3(0.18, 0.13, 0.33)
	arrow.mesh = arrow_mesh
	arrow.position = Vector3(0.0, 0.54, -0.05)
	arrow.rotation.y = PI
	arrow.material_override = _material(Color("ff865f"), 0.10)
	_pawn.add_child(arrow)
	var layer := CanvasLayer.new()
	layer.name = "MovementDebugHud"
	add_child(layer)
	_hud_label = Label.new()
	_hud_label.name = "MovementStateLabel"
	_hud_label.position = Vector2(18, 760)
	_hud_label.add_theme_font_size_override("font_size", 16)
	layer.add_child(_hud_label)

func set_demo_fixture(fixture_id: String) -> bool:
	if _graph == null or not _graph.is_valid():
		return false
	var movement = MapFMovement.new(_graph)
	var started := false
	match fixture_id:
		"BRANCH_WAIT":
			started = movement.begin("F3-C04-R10", "F3-C03-R10", 2)
		"PROPERTY_LANDING":
			started = movement.begin("F3-C04-R04", "F3-C04-R05", 1)
		"START_FUNCTION_QUERY":
			started = movement.begin("F3-C04-R04", "F3-C04-R05", 0)
		_:
			return false
	if not started:
		push_error("MAP_RT03_FIXTURE_START_FAILED " + fixture_id + " " + movement.get_last_error())
		return false
	_movement = movement
	_fixture_id = fixture_id
	_refresh_debug_visuals()
	return true

func choose_pending_route_by_index(index: int) -> bool:
	if _movement == null:
		return false
	var options: Array[String] = _movement.get_route_options()
	if index < 0 or index >= options.size():
		return false
	if not _movement.choose_route(options[index]):
		return false
	_refresh_debug_visuals()
	return true

func get_debug_summary() -> Dictionary:
	return {
		"fixture_id": _fixture_id,
		"graph_valid": _graph != null and _graph.is_valid(),
		"movement": _movement.snapshot() if _movement != null else {},
		"route_option_count": _movement.get_route_options().size() if _movement != null else 0,
		"landing": _movement.get_landing() if _movement != null else {},
		"debug_pawn_present": _pawn != null,
	}

func _refresh_debug_visuals() -> void:
	if _movement == null or _visual == null or _pawn == null:
		return
	for child in _highlight_root.get_children():
		child.queue_free()
	var state: Dictionary = _movement.snapshot()
	var current_cell_id := str(state.get("current_cell_id", ""))
	_pawn.position = _visual.get_world_position_for_cell_id(current_cell_id) + Vector3(0.0, 0.20, 0.0)
	_add_disc("CurrentCell", current_cell_id, Color("ffbc52"), 0.38, 0.075, 0.12)
	var options: Array[String] = _movement.get_route_options()
	for index in range(options.size()):
		_add_disc("RouteCandidate_%d" % index, options[index], Color("4ee6d3"), 0.31, 0.055, 0.13)
	var landing: Dictionary = _movement.get_landing()
	var suffix := "等待选择"
	if not landing.is_empty():
		suffix = "最终落点=" + str(landing.get("kind", "UNKNOWN"))
	_hud_label.text = "测试场景：%s ｜ 当前=%s ｜ 剩余=%d ｜ 候选=%s ｜ %s\nR 重置岔路样例；Q/E 选择第1/2候选。棋子与候选环均为调试标记，非正式角色或玩法 UI。" % [_fixture_id, current_cell_id, int(state.get("remaining_steps", 0)), ", ".join(options), suffix]

func _add_disc(name_value: String, cell_id: String, color: Color, radius: float, height: float, y: float) -> void:
	var marker := MeshInstance3D.new()
	marker.name = name_value
	marker.set_meta("cell_id", cell_id)
	marker.set_meta("debug_only", true)
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 32
	marker.mesh = mesh
	marker.position = _visual.get_world_position_for_cell_id(cell_id) + Vector3(0.0, y, 0.0)
	marker.material_override = _material(color, 0.22)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_highlight_root.add_child(marker)

func _material(color: Color, emission_strength: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.32
	material.metallic = 0.08
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = emission_strength
	return material

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_R: set_demo_fixture("BRANCH_WAIT")
		KEY_Q: choose_pending_route_by_index(0)
		KEY_E: choose_pending_route_by_index(1)
		KEY_P: set_demo_fixture("PROPERTY_LANDING")
		KEY_F: set_demo_fixture("START_FUNCTION_QUERY")
