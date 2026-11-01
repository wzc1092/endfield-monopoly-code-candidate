extends SubViewportContainer

## Selection presentation only. The existing adapter owns LOD normalization
## and imported idle playback; this stage owns neither Match nor input.
const RuntimeCharacterLod = preload("res://scripts/map_f_runtime_character_lod.gd")

signal stage_ready(available: bool)

var _requested_player_id: String = ""
var _requested_seat_colour: Color = Color("b18c45")
var _viewport: SubViewport
var _world_root: Node3D
var _seat: MeshInstance3D
var _actor: Node3D
var _seat_material: StandardMaterial3D

func configure(player_id: String, seat_colour: Color) -> void:
	_requested_player_id = player_id
	_requested_seat_colour = seat_colour
	if is_node_ready():
		_apply_configuration()

func _ready() -> void:
	name = "CharacterSelectionStage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	stretch = true
	custom_minimum_size = Vector2.ZERO
	hide()
	_viewport = SubViewport.new()
	_viewport.name = "CharacterStageViewport"
	_viewport.size = Vector2i(480, 320)
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_viewport)
	_world_root = Node3D.new()
	_world_root.name = "CharacterStageWorld"
	_viewport.add_child(_world_root)
	_add_environment()
	_add_lights()
	_add_seat()
	var camera := Camera3D.new()
	camera.name = "CharacterStageCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = 2.2
	camera.near = 0.05
	camera.far = 16.0
	_world_root.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.05, 4.0), Vector3(0.0, 0.95, 0.0), Vector3.UP)
	camera.current = true
	_apply_configuration()

func _add_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.82, 0.86, 0.88)
	environment.ambient_light_energy = 0.65
	var world_environment := WorldEnvironment.new()
	world_environment.name = "CharacterStageEnvironment"
	world_environment.environment = environment
	_world_root.add_child(world_environment)

func _add_lights() -> void:
	var key := DirectionalLight3D.new()
	key.name = "CharacterStageKeyLight"
	key.rotation_degrees = Vector3(-36.0, -28.0, 0.0)
	key.light_color = Color(1.0, 0.91, 0.80)
	key.light_energy = 1.1
	key.shadow_enabled = false
	_world_root.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.name = "CharacterStageFillLight"
	fill.rotation_degrees = Vector3(-18.0, 142.0, 0.0)
	fill.light_color = Color(0.78, 0.87, 1.0)
	fill.light_energy = 0.55
	fill.shadow_enabled = false
	_world_root.add_child(fill)

func _add_seat() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.40
	mesh.bottom_radius = 0.40
	mesh.height = 0.055
	mesh.radial_segments = 32
	_seat_material = StandardMaterial3D.new()
	_seat_material.roughness = 0.80
	_seat_material.metallic = 0.20
	_seat = MeshInstance3D.new()
	_seat.name = "CharacterStageSeat"
	_seat.mesh = mesh
	_seat.material_override = _seat_material
	_seat.position.y = 0.0275
	_seat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seat.hide()
	_world_root.add_child(_seat)

func _apply_configuration() -> void:
	if _world_root == null: return
	hide()
	_seat.hide()
	if is_instance_valid(_actor):
		_world_root.remove_child(_actor)
		_actor.queue_free()
		_actor = null
	var candidate := RuntimeCharacterLod.new()
	candidate.name = "CharacterStageActor"
	_world_root.add_child(candidate)
	if not candidate.configure(_requested_player_id, "lod1"):
		_world_root.remove_child(candidate)
		candidate.queue_free()
		stage_ready.emit(false)
		return
	var visual_height: float = 1.72 if _requested_player_id == "提弗洛斯" else 1.32
	# configure normalizes the imported visual to one unit. Scale its parent,
	# leaving imported animation tracks untouched and orientation outside them.
	candidate.scale = Vector3.ONE * visual_height
	candidate.set_visual_height(visual_height)
	candidate.rotation.y = PI
	candidate.position.y = 0.055
	candidate.set_motion("idle")
	_actor = candidate
	_seat_material.albedo_color = Color(_requested_seat_colour.r, _requested_seat_colour.g, _requested_seat_colour.b, 1.0)
	_seat.show()
	show()
	stage_ready.emit(true)
