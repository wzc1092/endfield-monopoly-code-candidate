extends RefCounted

## R8: local resource reuse for three audited, ready-only scenery generators.
## Does not move, hide, remove, simplify, or change materials on any instance.
## A fresh cache belongs to ONE scenery instance; never share it across scenes.
static func reuse(mesh: Mesh, cache: Dictionary, owner_node: Node) -> Mesh:
	if mesh == null or mesh.get_script() != null:
		return mesh
	var kind: String = mesh.get_class()
	if kind != "CylinderMesh" and kind != "TorusMesh":
		return mesh
	if not _audited_static_owner(owner_node):
		return mesh
	var primitive: PrimitiveMesh = mesh as PrimitiveMesh
	# These generators assign the material to the MeshInstance, never the mesh.
	# Fail closed if a later author starts attaching materials to the primitive.
	if primitive.material != null:
		return mesh
	var inputs: Array = [
		"r8_native_static_primitive_exact_v1", kind,
		primitive.flip_faces, primitive.add_uv2, primitive.uv2_padding,
		primitive.custom_aabb, primitive.lightmap_size_hint,
	]
	if kind == "CylinderMesh":
		var cylinder: CylinderMesh = mesh as CylinderMesh
		inputs.append_array([
			cylinder.top_radius, cylinder.bottom_radius, cylinder.height,
			cylinder.radial_segments, cylinder.rings,
			cylinder.cap_top, cylinder.cap_bottom,
		])
	else:
		var torus: TorusMesh = mesh as TorusMesh
		inputs.append_array([
			torus.inner_radius, torus.outer_radius, torus.rings, torus.ring_segments,
		])
	# Exact serialized values: no rounding, hash collision, or epsilon merging.
	var key: String = var_to_bytes(inputs).hex_encode()
	if not cache.has(key):
		cache[key] = mesh
	return cache[key] as Mesh

static func _audited_static_owner(owner_node: Node) -> bool:
	if owner_node == null:
		return false
	var script: Script = owner_node.get_script() as Script
	if script == null or not (script.resource_path in [
		"res://assets/environment/valley_substation/valley_substation.gd",
		"res://assets/environment/east_lifting_tower/east_lifting_tower.gd",
		"res://assets/environment/east_transfer_pair/east_transfer_pair.gd",
	]):
		return false
	if not owner_node.find_children("*", "AnimationMixer", true, false).is_empty():
		return false
	# These three sources create geometry only in _ready and contain no tween,
	# animation, physics, or per-frame mutation. Also reject runtime motion tags
	# and animation controllers on the ancestor chain before sharing resources.
	var cursor: Node = owner_node
	while cursor != null:
		if bool(cursor.get_meta("scenery_motion", false)) or cursor is AnimationMixer:
			return false
		for child: Node in cursor.get_children():
			if child is AnimationMixer:
				return false
		cursor = cursor.get_parent()
	return true
