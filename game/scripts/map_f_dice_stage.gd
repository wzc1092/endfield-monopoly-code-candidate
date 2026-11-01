extends SubViewportContainer

## Fixed six-face mesh; rules supply the result, animation never changes it.
const DIE := preload("res://assets/dice/endfield/endfield-dice.glb")
const FACE_NORMALS := [Vector3.ZERO,Vector3.UP,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.DOWN]
var _viewport: SubViewport
var _world: Node3D
var _dice: Array[Node3D] = []
var _value := 1
var _rolling := false
var _elapsed := 0.0
var _settle_time := 0.0
var _settling := false
var _from: Array[Quaternion] = []
var _targets: Array[Quaternion] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	stretch = true
	_viewport = SubViewport.new()
	_viewport.name = "DiceStageViewport"
	_viewport.size = Vector2i(560,360)
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.gui_disable_input = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	add_child(_viewport)
	_world = Node3D.new()
	_viewport.add_child(_world)
	_make_environment()
	_ensure_dice(1)
	set_face(_value,false)

func _make_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("e5edf3")
	environment.ambient_light_energy = .65
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	_world.add_child(world_environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-36,-32,0)
	key.light_energy = 1.15
	_world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(18,142,0)
	fill.light_color = Color("b5cedd")
	fill.light_energy = .55
	_world.add_child(fill)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.75
	camera.position = Vector3(0,.25,5)
	_world.add_child(camera)
	camera.look_at(Vector3.ZERO,Vector3.UP)
	camera.current = true

func _ensure_dice(count: int) -> void:
	while _dice.size() < count:
		var pivot := Node3D.new()
		pivot.name = "FixedSixFaceDie%d" % (_dice.size()+1)
		_world.add_child(pivot)
		pivot.add_child(DIE.instantiate())
		_dice.append(pivot)
	for index in range(_dice.size()):
		_dice[index].visible = index < count
		_dice[index].position = Vector3((float(index)*2.0-1.0)*.65 if count==2 else 0.0,0,0)
		_dice[index].scale = Vector3.ONE * (.87 if count==2 else 1.1)

func set_face(value: int, is_rolling: bool) -> void:
	_value = clampi(value,1,12)
	if not is_instance_valid(_world): return
	if is_rolling:
		if not _rolling:
			_ensure_dice(1)
			_elapsed = 0.0
		_rolling = true
		_settling = false
		set_process(true)
		return
	var was_rolling: bool = _rolling
	_rolling = false
	_ensure_dice(2 if _value>6 else 1)
	_from.clear(); _targets.clear()
	for index in range(2 if _value>6 else 1):
		var face: int = (6 if index==0 else _value-6) if _value>6 else _value
		var turn := Quaternion(FACE_NORMALS[face],Vector3.BACK)
		var display_tilt := Quaternion(Vector3.UP,-.22) * Quaternion(Vector3.RIGHT,.21)
		_from.append(_dice[index].quaternion)
		_targets.append(display_tilt * turn)
		if not was_rolling: _dice[index].quaternion = _targets[index]
	_settle_time = 0.0
	_settling = was_rolling
	set_process(_settling)

func _process(delta: float) -> void:
	if _rolling:
		_elapsed += delta
		for index in range(_dice.size()):
			if not _dice[index].visible: continue
			_dice[index].rotation = Vector3(_elapsed*10.1,_elapsed*7.7,_elapsed*4.3)
			_dice[index].position.y = absf(sin(_elapsed*10.0))*.22
			_dice[index].position.x = sin(_elapsed*5.0)*.14
	elif _settling:
		_settle_time += delta
		var fraction: float = clampf(_settle_time/.34,0.0,1.0)
		var ease: float = 1.0-pow(1.0-fraction,3.0)
		for index in range(_targets.size()):
			_dice[index].quaternion = _from[index].slerp(_targets[index],ease)
			_dice[index].position.y = absf(sin(fraction*TAU))*.1*(1.0-fraction)
		if fraction>=1.0:
			_settling = false
			set_process(false)
