extends Node3D

## Read-only road graphics. The caller supplies legal options; this renderer
## cannot select routes, consume a card or change Match state.
const TEXTURES := {
	"legal":preload("res://assets/asset7_ground/legal.svg"),
	"selected":preload("res://assets/asset7_ground/selected.svg"),
	"disabled":preload("res://assets/asset7_ground/disabled.svg"),
	"path":preload("res://assets/asset7_ground/path.svg"),
	"branch":preload("res://assets/asset7_ground/branch.svg"),
	"turn":preload("res://assets/asset7_ground/turn.svg"),
}
var base: Node3D
var _rows: Array = []
var _materials: Dictionary = {}

func set_markers(rows: Array) -> bool:
	if base == null: return false
	# Validate the whole batch before replacing the visible previous batch.
	for raw in rows:
		if not raw is Dictionary: return false
		var cell_id := str(raw.get("cell_id", ""))
		var cell: Dictionary = base._cells_by_id.get(cell_id, {})
		if not bool(cell.get("walkable", false)) or str(raw.get("kind", "")) not in TEXTURES: return false
		var yaw := float(raw.get("yaw", 0.0))
		if not is_finite(yaw) or absf(yaw - roundf(yaw/(PI*.5))*(PI*.5)) > .00001: return false
	if rows == _rows: return true
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_rows = rows.duplicate(true)
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var kind := str(row.kind)
		var marker := MeshInstance3D.new()
		marker.name = "GroundGuidance_%02d_%s" % [i, kind]
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * 1.25 * .96
		marker.mesh = plane
		marker.position = base.get_world_position_for_cell_id(str(row.cell_id)) + Vector3(0,.123+float(i%5)*.0008,0)
		marker.rotation.y = float(row.get("yaw",0.0))
		marker.material_override = _material(kind)
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.set_meta("cell_id",str(row.cell_id))
		marker.set_meta("kind",kind)
		marker.set_meta("road_ground_only",true)
		add_child(marker)
	return true

func _material(kind: String) -> StandardMaterial3D:
	if _materials.has(kind): return _materials[kind]
	var material := StandardMaterial3D.new()
	material.albedo_texture = TEXTURES[kind]
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = .88
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials[kind] = material
	return material

func get_records() -> Array:
	return _rows.duplicate(true)
