extends Node3D

## ART-09 presents one static, project-authored GLB in an independent scene.
## It does not create a player controller, board data, game state or animation.

const SAMPLE_SCENE: PackedScene = preload("res://assets/typhoeus_chibi/typhoeus-chibi-work-sample.glb")
const EXPECTED_ROOT := "TY_CHIBI_SAMPLE_ROOT"
const SCOPE := "STATIC_CHARACTER_GODOT_IMPORT_STAGING_ONLY"
const TARGET_VISUAL_HEIGHT := 3.85

var _holder: Node3D
var _imported: Node
var _camera: Camera3D
var _errors: Array[String] = []
var _summary: Dictionary = {}
var _stage_ready := false
var _applied_scale := 0.0

func _ready() -> void:
	_build_environment()
	_build_stage()
	_import_sample()
	await get_tree().process_frame
	_normalize_sample()
	await get_tree().process_frame
	_build_camera()
	_build_hud()
	_summary = _build_summary()
	_validate_static_import()
	_summary = _build_summary()
	_stage_ready = _errors.is_empty()

func _build_environment() -> void:
	var environment := WorldEnvironment.new()
	environment.name = "StagingEnvironment"
	var data := Environment.new()
	data.background_mode = Environment.BG_COLOR
	data.background_color = Color("11121d")
	data.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	data.ambient_light_color = Color("d7cce9")
	data.ambient_light_energy = 0.28
	data.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	data.tonemap_exposure = 0.48
	environment.environment = data
	add_child(environment)
	var key := DirectionalLight3D.new()
	key.name = "StagingKey"
	key.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	key.light_color = Color("d9c8ff")
	key.light_energy = 0.82
	key.shadow_enabled = true
	add_child(key)
	var fill := OmniLight3D.new()
	fill.name = "StagingFill"
	fill.position = Vector3(3.6, 3.8, 4.2)
	fill.light_color = Color("72d7f0")
	fill.light_energy = 1.25
	fill.omni_range = 12.0
	add_child(fill)

func _make_material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.12
	material.roughness = roughness
	return material

func _build_stage() -> void:
	var floor := MeshInstance3D.new()
	floor.name = "NeutralStagingBase"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(5.8, 0.20, 4.8)
	floor.mesh = mesh
	floor.position = Vector3(0.0, -0.10, 0.0)
	floor.material_override = _make_material(Color("283247"), 0.76)
	add_child(floor)
	var accent := MeshInstance3D.new()
	accent.name = "ScopeAccent"
	var accent_mesh := BoxMesh.new()
	accent_mesh.size = Vector3(4.6, 0.035, 0.10)
	accent.mesh = accent_mesh
	accent.position = Vector3(0.0, 0.03, -1.96)
	var accent_material := _make_material(Color("d481c6"), 0.38)
	accent_material.emission_enabled = true
	accent_material.emission = Color("d481c6")
	accent_material.emission_energy_multiplier = 0.12
	accent.material_override = accent_material
	add_child(accent)
	_holder = Node3D.new()
	_holder.name = "ImportedStaticSampleHolder"
	_holder.set_meta("source_asset", "res://assets/typhoeus_chibi/typhoeus-chibi-work-sample.glb")
	_holder.set_meta("scope", SCOPE)
	add_child(_holder)

func _import_sample() -> void:
	_imported = SAMPLE_SCENE.instantiate()
	_imported.name = "ImportedTyphoeusStaticSample"
	_holder.add_child(_imported)

func _collect_meshes(node: Node, output: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		output.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, output)

func _bounds_in_stage(meshes: Array[MeshInstance3D]) -> AABB:
	var has_point := false
	var bounds := AABB()
	for mesh_node in meshes:
		var box := mesh_node.get_aabb()
		for x in [box.position.x, box.end.x]:
			for y in [box.position.y, box.end.y]:
				for z in [box.position.z, box.end.z]:
					var point := to_local(mesh_node.to_global(Vector3(x, y, z)))
					if has_point:
						bounds = bounds.expand(point)
					else:
						bounds = AABB(point, Vector3.ZERO)
						has_point = true
	return bounds

func _normalize_sample() -> void:
	if _imported == null or _holder == null:
		_errors.append("import_missing")
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(_imported, meshes)
	if meshes.is_empty():
		_errors.append("import_meshes_missing")
		return
	var original_bounds := _bounds_in_stage(meshes)
	if original_bounds.size.y <= 0.0:
		_errors.append("import_height_invalid")
		return
	_applied_scale = TARGET_VISUAL_HEIGHT / original_bounds.size.y
	_holder.scale = Vector3.ONE * _applied_scale
	await get_tree().process_frame
	var scaled_bounds := _bounds_in_stage(meshes)
	if scaled_bounds.size.y <= 0.0:
		_errors.append("scaled_bounds_invalid")
		return
	var center := scaled_bounds.get_center()
	_holder.position += Vector3(-center.x, -scaled_bounds.position.y, -center.z)

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "StagingCamera"
	_camera.current = true
	_camera.fov = 35.0
	_camera.position = Vector3(0.0, 3.6, 9.0)
	add_child(_camera)
	_camera.look_at(Vector3(0.0, 1.95, 0.0), Vector3.UP)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Art09ScopeHud"
	add_child(layer)
	var label := Label.new()
	label.name = "ScopeLabel"
	label.position = Vector2(18, 16)
	label.add_theme_font_size_override("font_size", 18)
	label.text = "ART-09｜提弗洛斯静态 GLB Godot 导入样机\n只验证导入、静态脚底、比例与可见性；不是动画、角色控制、地图 F 或发行资产。"
	layer.add_child(label)

func _node_names(node: Node, output: Array[String]) -> void:
	output.append(node.name)
	for child in node.get_children():
		_node_names(child, output)

func _count_nodes_of_type(node: Node, klass: Variant) -> int:
	var count := 1 if is_instance_of(node, klass) else 0
	for child in node.get_children():
		count += _count_nodes_of_type(child, klass)
	return count

func _has_expected_root() -> bool:
	return _imported != null and (
		_imported.name == EXPECTED_ROOT or _imported.find_child(EXPECTED_ROOT, true, false) != null
	)

func _validate_static_import() -> void:
	if not bool(_summary.get("expected_root_present", false)):
		_errors.append("expected_root_missing")
	if int(_summary.get("mesh_count", 0)) <= 0:
		_errors.append("mesh_count_invalid")
	if int(_summary.get("imported_camera_count", -1)) != 0:
		_errors.append("imported_camera_present")
	if int(_summary.get("imported_light_count", -1)) != 0:
		_errors.append("imported_light_present")
	if int(_summary.get("imported_armature_count", -1)) != 0:
		_errors.append("imported_armature_present")
	if int(_summary.get("imported_animation_player_count", -1)) != 0:
		_errors.append("imported_animation_player_present")
	if int(_summary.get("imported_collision_object_count", -1)) != 0 or int(_summary.get("imported_collision_shape_count", -1)) != 0:
		_errors.append("imported_collision_present")
	if int(_summary.get("imported_navigation_region_count", -1)) != 0:
		_errors.append("imported_navigation_present")
	if not _summary.get("preview_nodes", []).is_empty():
		_errors.append("preview_nodes_present")
	if absf(float(_summary.get("static_floor_y", 99.0))) > 0.001:
		_errors.append("static_floor_invalid")
	if absf(float(_summary.get("visual_height", 0.0)) - TARGET_VISUAL_HEIGHT) > 0.01:
		_errors.append("visual_height_invalid")

func _build_summary() -> Dictionary:
	var meshes: Array[MeshInstance3D] = []
	if _imported != null:
		_collect_meshes(_imported, meshes)
	var bounds := _bounds_in_stage(meshes) if not meshes.is_empty() else AABB()
	var names: Array[String] = []
	if _imported != null:
		_node_names(_imported, names)
	var preview_nodes: Array[String] = []
	for node_name in names:
		if node_name.begins_with("Preview"):
			preview_nodes.append(node_name)
	return {
		"scope": SCOPE,
		"source_asset": str(_holder.get_meta("source_asset", "")) if _holder != null else "",
		"expected_root_present": _has_expected_root(),
		"mesh_count": meshes.size(),
		"imported_camera_count": _count_nodes_of_type(_imported, Camera3D) if _imported != null else -1,
		"imported_light_count": _count_nodes_of_type(_imported, Light3D) if _imported != null else -1,
		"imported_armature_count": _count_nodes_of_type(_imported, Skeleton3D) if _imported != null else -1,
		"imported_animation_player_count": _count_nodes_of_type(_imported, AnimationPlayer) if _imported != null else -1,
		"imported_collision_object_count": _count_nodes_of_type(_imported, CollisionObject3D) if _imported != null else -1,
		"imported_collision_shape_count": _count_nodes_of_type(_imported, CollisionShape3D) if _imported != null else -1,
		"imported_navigation_region_count": _count_nodes_of_type(_imported, NavigationRegion3D) if _imported != null else -1,
		"preview_nodes": preview_nodes,
		"applied_scale": _applied_scale,
		"static_floor_y": bounds.position.y,
		"visual_height": bounds.size.y,
		"errors": _errors.duplicate(),
		"excluded": ["animation", "controller", "collision", "board_placement", "role_talent", "save", "AI", "release_package"],
	}

func is_stage_ready() -> bool:
	return _stage_ready

func get_stage_summary() -> Dictionary:
	return _summary.duplicate(true)
