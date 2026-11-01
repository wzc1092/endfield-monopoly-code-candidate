extends RefCounted

## Source-tracked natural models replace named scenery before static batching.
## Board meshes, interaction, ownership and the source resources are untouched.
static var _mapping: Dictionary = {}
static var _scenes: Dictionary = {}
static var _rock_material: ShaderMaterial
const ASSETS := "res://assets/nature_r4/"
const REFINED_ASSETS := "res://assets/nature_r5/"

static func apply(root: Node) -> void:
	if _mapping.is_empty():
		_mapping = JSON.parse_string(FileAccess.get_file_as_string("res://data/nature-r4-replacements.json"))
	_walk(root, "")

static func _walk(node: Node, source: String) -> void:
	if node.has_meta("nature_r4"): return
	if not node.scene_file_path.is_empty(): source = node.scene_file_path
	var kind: String = str(_mapping.get("direct", {}).get(node.scene_file_path, ""))
	if kind.is_empty(): kind = str(_mapping.get("inline", {}).get(source, {}).get(str(node.name), ""))
	if node is Node3D and not kind.is_empty():
		if kind == "cliff":
			_texture_rock(node)
			node.set_meta("nature_r4", "retained_bearing_rock_textured")
			return
		_replace(node, kind)
		return
	for child: Node in node.get_children(): _walk(child, source)

static func _bounds(node: Node, transform: Transform3D = Transform3D.IDENTITY) -> AABB:
	var result := AABB()
	var found := false
	if node is MeshInstance3D and node.mesh != null:
		result = transform * node.get_aabb()
		found = true
	for child: Node in node.get_children():
		if not child is Node3D: continue
		var child_box: AABB = _bounds(child, transform * child.transform)
		if not child_box.has_surface(): continue
		result = result.merge(child_box) if found else child_box
		found = true
	return result

static func _replace(node: Node3D, kind: String) -> void:
	var target: AABB = _bounds(node)
	if not target.has_surface(): return
	var variant: int = absi(str(node.name).hash())
	var filename := "broadleaf.glb"
	if kind == "pine": filename = "pine_%02d.glb" % (variant % 3 + 1)
	if kind == "rock": filename = "moss_rock_%02d.glb" % (variant % 6 + 1)
	var asset_path := ASSETS + filename
	if kind == "pine":
		filename = "layered-pine.glb"
		asset_path = "res://assets/nature_r6/" + filename
	if kind == "broadleaf":
		filename = "camphor.glb"
		asset_path = REFINED_ASSETS + filename
	if kind == "low_shrub":
		filename = "low-shrub.glb"
		asset_path = REFINED_ASSETS + filename
	if not _scenes.has(filename): _scenes[filename] = load(asset_path)
	var packed := _scenes[filename] as PackedScene
	if packed == null: return
	var replacement := Node3D.new()
	var content := packed.instantiate() as Node3D
	replacement.add_child(content)
	if kind in ["broadleaf", "low_shrub", "pine"]: content.rotate_y(float(variant % 4) * PI * 0.5)
	var original: AABB = _bounds(replacement)
	var fit: float = target.size.y / maxf(original.size.y, .001)
	if kind == "low_shrub": fit *= 0.4
	# Keep authored aspect ratio and respect the reserved horizontal footprint.
	fit = minf(fit, target.size.x / maxf(original.size.x, .001))
	fit = minf(fit, target.size.z / maxf(original.size.z, .001))
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()
	if node is MeshInstance3D: node.mesh = null
	replacement.name = "Nature_" + filename.get_basename()
	replacement.scale = Vector3.ONE * fit
	replacement.position = Vector3(target.get_center().x, target.position.y, target.get_center().z) - Vector3(original.get_center().x, original.position.y, original.get_center().z) * fit
	node.add_child(replacement)
	node.set_meta("nature_r4", filename)
	if kind in ["broadleaf", "low_shrub", "pine"]:
		node.set_meta("nature_r5", {"kind": kind, "asset": asset_path, "target": target, "actual": _bounds(replacement, replacement.transform), "orientation_quarter_turns": variant % 4})

static func _texture_rock(node: Node) -> void:
	if _rock_material == null:
		_rock_material = ShaderMaterial.new()
		_rock_material.shader = preload("res://shaders/nature_r4_rock.gdshader")
		_rock_material.set_shader_parameter("rock_color", load(ASSETS + "ground/hp_02.png"))
		_rock_material.set_shader_parameter("rock_roughness", load(ASSETS + "ground/hp_02_r.png"))
	if node is MeshInstance3D: node.material_override = _rock_material
	for child: Node in node.get_children(): _texture_rock(child)
