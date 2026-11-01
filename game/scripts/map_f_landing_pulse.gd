## Kimi generic code, reviewed locally: XZ orientation, depth writes, inert startup, reset and alpha corrected.
class_name LandingPulse
extends Node3D

const _INNER_RADIUS: float = 0.30
const _OUTER_RADIUS: float = 0.36
const _MIN_LIFETIME: float = 0.1
const _RING_COUNT: int = 2

var _meshes: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _elapsed: float = 0.0
var _lifetime: float = _MIN_LIFETIME
var _tint_alpha := 1.0
var _started := false

func _ready() -> void:
	set_process(_started)

func _init() -> void:
	set_process(false)
	for i: int in range(_RING_COUNT):
		var mesh: MeshInstance3D = MeshInstance3D.new()
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = _INNER_RADIUS
		torus.outer_radius = _OUTER_RADIUS
		torus.rings = 32
		torus.ring_segments = 16
		mesh.mesh = torus
		# TorusMesh already lies in the XZ plane.
		mesh.position.y = 0.06 + float(i) * 0.025
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mesh.material_override = mat
		mesh.visible = false

		add_child(mesh)
		_meshes.append(mesh)
		_materials.append(mat)

func start(tint: Color, lifetime: float = 1.0) -> void:
	_started = true
	_lifetime = maxf(lifetime, _MIN_LIFETIME)
	_elapsed = 0.0
	_tint_alpha = tint.a
	for i: int in range(_RING_COUNT):
		_materials[i].albedo_color = tint
		_meshes[i].visible = true
		_meshes[i].scale = Vector3.ONE * 0.2
	set_process(true)

func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / _lifetime, 0.0, 1.0)

	for i: int in range(_RING_COUNT):
		var local_t: float = clampf(t * 1.5 - i * 0.5, 0.0, 1.0)
		var scale_val: float = lerpf(0.2, 1.0, local_t)
		_meshes[i].scale = Vector3(scale_val, scale_val, scale_val)

		var col: Color = _materials[i].albedo_color
		col.a = (1.0 - local_t) * _tint_alpha
		_materials[i].albedo_color = col

	if t >= 1.0:
		queue_free()

