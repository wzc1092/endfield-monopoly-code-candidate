extends Node3D

## ART-07 is an isolated scenic-asset import probe.  It presents two project
## authored GLBs on neutral display bases and records import observables only.

const VALLEY_SCENE: PackedScene = preload("res://assets/region_site_kit/valley_energy_site_kit.glb")
const WULING_SCENE: PackedScene = preload("res://assets/region_site_kit/wuling_research_site_kit.glb")
const SCOPE := "SCENIC_NON_FUNCTIONAL_GODOT_IMPORT_PROBE_ONLY"
const COMPONENT_SPECS := [
	{
		"key": "VLY_SCENIC_COMPONENTS",
		"title": "四号谷地场地组件",
		"asset_path": "res://assets/region_site_kit/valley_energy_site_kit.glb",
		"scene": VALLEY_SCENE,
		"expected_root": "VLY_ENERGY_SITE_ROOT",
		"position": Vector3(-5.65, 0.0, 0.0),
		"accent": Color("ea8145"),
	},
	{
		"key": "WUL_SCENIC_COMPONENTS",
		"title": "武陵场地组件",
		"asset_path": "res://assets/region_site_kit/wuling_research_site_kit.glb",
		"scene": WULING_SCENE,
		"expected_root": "WUL_RESEARCH_SITE_ROOT",
		"position": Vector3(5.65, 0.0, 0.0),
		"accent": Color("62d7a0"),
	},
]

var _components: Dictionary = {}
var _errors: Array[String] = []
var _summary: Dictionary = {}
var _probe_ready := false
var _camera: Camera3D
var _camera_modes: Dictionary = {}

func _ready() -> void:
	_build_environment()
	for spec_value in COMPONENT_SPECS:
		_add_component(spec_value)
	await get_tree().process_frame
	for row_value in _components.values():
		_normalize_component(row_value)
	await get_tree().process_frame
	_build_camera()
	_build_hud()
	set_camera_mode("OVERVIEW")
	_summary = _build_summary()
	_probe_ready = _errors.is_empty() and _components.size() == COMPONENT_SPECS.size()

func _build_environment() -> void:
	var environment := WorldEnvironment.new()
	environment.name = "GalleryEnvironment"
	var data := Environment.new()
	data.background_mode = Environment.BG_COLOR
	data.background_color = Color("09131a")
	data.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	data.ambient_light_color = Color("bed6df")
	data.ambient_light_energy = 0.34
	data.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	data.tonemap_exposure = 0.72
	environment.environment = data
	add_child(environment)
	var key := DirectionalLight3D.new()
	key.name = "GalleryKeyLight"
	key.rotation_degrees = Vector3(-54.0, -26.0, 0.0)
	key.light_color = Color("d4e8ff")
	key.light_energy = 0.82
	key.shadow_enabled = true
	add_child(key)
	var fill := OmniLight3D.new()
	fill.name = "GalleryWarmFill"
	fill.position = Vector3(-5.8, 5.8, 4.5)
	fill.light_color = Color("ffbd8c")
	fill.light_energy = 1.55
	fill.omni_range = 18.0
	add_child(fill)
	var accent := OmniLight3D.new()
	accent.name = "GalleryGreenFill"
	accent.position = Vector3(5.8, 4.7, 3.0)
	accent.light_color = Color("72e5b3")
	accent.light_energy = 1.20
	accent.omni_range = 16.0
	add_child(accent)

func _make_material(color: Color, roughness: float, emission: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.12
	material.roughness = roughness
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	return material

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

func _add_component(spec: Dictionary) -> void:
	var key := str(spec.get("key", ""))
	var scene: PackedScene = spec.get("scene")
	if key.is_empty() or scene == null:
		_errors.append("component_spec_invalid:" + key)
		return
	var display := Node3D.new()
	display.name = "Display_" + key
	display.position = spec.get("position", Vector3.ZERO)
	display.set_meta("component_key", key)
	display.set_meta("source_asset", str(spec.get("asset_path", "")))
	display.set_meta("scope", SCOPE)
	add_child(display)
	var base_material := _make_material(Color("1a2830"), 0.76)
	_add_box(display, "NeutralDisplayBase", Vector3(10.15, 0.24, 7.05), Vector3(0.0, -0.12, 0.0), base_material)
	var accent_material := _make_material(spec.get("accent", Color.WHITE), 0.42, 0.18)
	_add_box(display, "ScopeAccent", Vector3(8.9, 0.035, 0.11), Vector3(0.0, 0.035, -3.20), accent_material)
	var holder := Node3D.new()
	holder.name = "ImportedModelHolder"
	display.add_child(holder)
	var imported: Node = scene.instantiate()
	imported.name = "Imported_" + key
	holder.add_child(imported)
	_components[key] = {"spec": spec, "display": display, "holder": holder, "imported": imported}

func _normalize_component(row: Dictionary) -> void:
	var display: Node3D = row.get("display")
	var holder: Node3D = row.get("holder")
	var imported: Node = row.get("imported")
	if display == null or holder == null or imported == null:
		_errors.append("component_nodes_missing")
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(imported, meshes)
	if meshes.is_empty():
		_errors.append("component_meshes_missing:" + str(display.get_meta("component_key", "")))
		return
	var bounds := _bounds_in_display(display, meshes)
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0 or bounds.size.z <= 0.0:
		_errors.append("component_bounds_invalid:" + str(display.get_meta("component_key", "")))
		return
	var center := bounds.get_center()
	holder.position += Vector3(-center.x, -bounds.position.y, -center.z)

func _collect_meshes(node: Node, output: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		output.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, output)

func _bounds_in_display(display: Node3D, meshes: Array[MeshInstance3D]) -> AABB:
	var has_point := false
	var bounds := AABB()
	for mesh_node in meshes:
		var box := mesh_node.get_aabb()
		for x in [box.position.x, box.end.x]:
			for y in [box.position.y, box.end.y]:
				for z in [box.position.z, box.end.z]:
					var point := display.to_local(mesh_node.to_global(Vector3(x, y, z)))
					if has_point:
						bounds = bounds.expand(point)
					else:
						bounds = AABB(point, Vector3.ZERO)
						has_point = true
	return bounds

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "GalleryCamera"
	_camera.fov = 44.0
	_camera.current = true
	add_child(_camera)
	_camera_modes = {
		"OVERVIEW": {"position": Vector3(0.0, 10.6, 21.5), "target": Vector3(0.0, 1.0, 0.0)},
		"VALLEY": {"position": Vector3(-5.65, 7.4, 13.8), "target": Vector3(-5.65, 1.0, 0.0)},
		"WULING": {"position": Vector3(5.65, 7.4, 13.8), "target": Vector3(5.65, 1.0, 0.0)},
	}

func set_camera_mode(mode: String) -> bool:
	if _camera == null or not _camera_modes.has(mode):
		return false
	var spec: Dictionary = _camera_modes[mode]
	_camera.position = spec.get("position", Vector3.ZERO)
	_camera.look_at(spec.get("target", Vector3.ZERO), Vector3.UP)
	return true

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Art07ScopeHud"
	add_child(layer)
	var label := Label.new()
	label.name = "ScopeLabel"
	label.position = Vector2(18, 16)
	label.add_theme_font_size_override("font_size", 18)
	label.text = "ART-07｜地区场地组件 Godot 独立导入样机\n只验证 GLB 导入、材质与静态可见性；不是地图摆放、地产类型或玩法。   1 总览  2 谷地  3 武陵"
	layer.add_child(label)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: set_camera_mode("OVERVIEW")
			KEY_2: set_camera_mode("VALLEY")
			KEY_3: set_camera_mode("WULING")

func _node_names(node: Node, output: Array[String]) -> void:
	output.append(node.name)
	for child in node.get_children():
		_node_names(child, output)

func _count_nodes_of_type(node: Node, klass: Variant) -> int:
	var count := 1 if is_instance_of(node, klass) else 0
	for child in node.get_children():
		count += _count_nodes_of_type(child, klass)
	return count

func _build_summary() -> Dictionary:
	var rows: Array = []
	for spec_value in COMPONENT_SPECS:
		var spec: Dictionary = spec_value
		var key := str(spec.get("key", ""))
		var row: Dictionary = _components.get(key, {})
		var display: Node3D = row.get("display")
		var imported: Node = row.get("imported")
		var meshes: Array[MeshInstance3D] = []
		if imported != null:
			_collect_meshes(imported, meshes)
		var names: Array[String] = []
		if imported != null:
			_node_names(imported, names)
		var preview_nodes: Array[String] = []
		for node_name in names:
			if node_name.begins_with("Preview"):
				preview_nodes.append(node_name)
		rows.append({
			"component_key": key,
			"title": str(spec.get("title", "")),
			"source_asset": str(spec.get("asset_path", "")),
			"expected_root": str(spec.get("expected_root", "")),
			"expected_root_present": imported != null and imported.find_child(str(spec.get("expected_root", "")), true, false) != null,
			"mesh_count": meshes.size(),
			"preview_nodes": preview_nodes,
			"imported_camera_count": _count_nodes_of_type(imported, Camera3D) if imported != null else -1,
			"imported_light_count": _count_nodes_of_type(imported, Light3D) if imported != null else -1,
			"display_position": [display.position.x, display.position.y, display.position.z] if display != null else [],
		})
	return {
		"scope": SCOPE,
		"components": rows,
		"camera_modes": _camera_modes.keys(),
		"errors": _errors.duplicate(),
		"excluded": ["board_placement", "property_type", "gameplay", "character_occlusion", "save", "AI", "release_package"],
	}

func is_probe_ready() -> bool:
	return _probe_ready

func get_probe_summary() -> Dictionary:
	return _summary.duplicate(true)
