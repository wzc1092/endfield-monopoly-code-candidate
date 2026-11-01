extends RefCounted

## Preserve complete static objects while drawing repeated meshes together.
## Only the scenery tree is supplied; actors, buildings and game state stay separate.
static func build(scenery: Node3D) -> void:
	var groups: Dictionary = {}
	for raw in scenery.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = raw as MeshInstance3D
		if instance.mesh == null or not instance.is_visible_in_tree() or bool(instance.get_meta("scenery_motion", false)):
			continue
		var material_id: int = instance.material_override.get_rid().get_id() if instance.material_override != null else 0
		var key_parts: Array = [
			_mesh_key(instance),
			material_id,
			instance.layers,
			instance.cast_shadow,
			instance.visibility_range_begin,
			instance.visibility_range_end,
			instance.visibility_range_begin_margin,
			instance.visibility_range_end_margin,
			instance.visibility_range_fade_mode,
		]
		# Full serialized values, not a digest or a decimal representation.
		var key: String = var_to_bytes(key_parts).hex_encode()
		if not groups.has(key):
			groups[key] = []
		groups[key].append(instance)
	var inverse: Transform3D = scenery.global_transform.affine_inverse()
	for key in groups:
		var originals: Array = groups[key]
		if originals.size() < 3:
			continue
		var source: MeshInstance3D = originals[0] as MeshInstance3D
		var resource: MultiMesh = MultiMesh.new()
		resource.transform_format = MultiMesh.TRANSFORM_3D
		resource.mesh = source.mesh
		resource.instance_count = originals.size()
		for index in originals.size():
			var original: MeshInstance3D = originals[index] as MeshInstance3D
			resource.set_instance_transform(index, inverse * original.global_transform)
		var batch: MultiMeshInstance3D = MultiMeshInstance3D.new()
		batch.name = "SceneryBatch_%d" % scenery.get_child_count()
		batch.multimesh = resource
		batch.material_override = source.material_override
		batch.layers = source.layers
		batch.cast_shadow = source.cast_shadow
		batch.visibility_range_begin = source.visibility_range_begin
		batch.visibility_range_end = source.visibility_range_end
		batch.visibility_range_begin_margin = source.visibility_range_begin_margin
		batch.visibility_range_end_margin = source.visibility_range_end_margin
		batch.visibility_range_fade_mode = source.visibility_range_fade_mode
		scenery.add_child(batch)
		for raw_original in originals:
			var original: MeshInstance3D = raw_original as MeshInstance3D
			original.hide()

	var native_receipt: Dictionary = preload("res://scripts/map_f_native_primitive_batches_r8.gd").build(scenery)
	var native_receipts: Array = scenery.get_meta("native_primitive_r8_receipts", [])
	native_receipts.append(native_receipt)
	scenery.set_meta("native_primitive_r8_receipts", native_receipts)

	# Independent R8 pass: only remaining observed boxes; old exact batches stay intact.
	var unit_box_receipt: Dictionary = preload("res://scripts/map_f_unit_box_batches_r8.gd").build(scenery)
	var unit_box_receipts: Array = scenery.get_meta("unit_box_r8_receipts", [])
	unit_box_receipts.append(unit_box_receipt)
	scenery.set_meta("unit_box_r8_receipts", unit_box_receipts)

	preload("res://scripts/map_f_static_mesh_merge_r8.gd").build_and_record(scenery)

static func _mesh_key(instance: MeshInstance3D) -> Array:
	var mesh: Mesh = instance.mesh
	var fallback: Array = ["mesh_rid", mesh.get_rid().get_id()]
	if instance.material_override == null or not (mesh is BoxMesh):
		return fallback
	# Scripted primitives can override generation; native subclasses can add
	# geometry parameters. Both stay on the original RID grouping path.
	if mesh.get_script() != null or mesh.get_class() != "BoxMesh":
		return fallback
	var box: BoxMesh = mesh as BoxMesh
	# Complete native BoxMesh + PrimitiveMesh + Mesh geometry/bounds inputs.
	# The PrimitiveMesh material is superseded by the non-null override above.
	return [
		"native_box_exact_v1",
		box.size,
		box.subdivide_width,
		box.subdivide_height,
		box.subdivide_depth,
		box.flip_faces,
		box.add_uv2,
		box.uv2_padding,
		box.custom_aabb,
		box.lightmap_size_hint,
	]
