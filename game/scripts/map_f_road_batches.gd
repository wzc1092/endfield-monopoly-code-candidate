extends RefCounted

## Static presentation only. Keep road nodes/metadata for board inspection;
## group identical meshes by material, shadow mode and a small spatial chunk.
static func build(roads: Node3D, parent: Node3D, chunk_size: float = 10.0) -> Dictionary:
	var container := Node3D.new()
	container.name = "RoadRenderBatches"
	parent.add_child(container)
	var groups: Dictionary = {}
	var sources: Array[MeshInstance3D] = []
	for child in roads.get_children():
		_collect(child, sources)
	for source in sources:
		var local: Transform3D = container.global_transform.affine_inverse() * source.global_transform
		var chunk := Vector2i(floori(local.origin.x / chunk_size), floori(local.origin.z / chunk_size))
		var box := source.mesh as BoxMesh
		var material := source.material_override
		var key := "%s|%s|%s|%s" % [str(chunk), str(box.size), str(material.get_instance_id()), str(source.cast_shadow)]
		if not groups.has(key): groups[key] = []
		groups[key].append({"source":source, "transform":local})
	for key in groups:
		var entries: Array = groups[key]
		var first: MeshInstance3D = entries[0].source
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = first.mesh
		multi.instance_count = entries.size()
		var batch := MultiMeshInstance3D.new()
		batch.name = "RoadBatch_%03d" % container.get_child_count()
		batch.multimesh = multi
		batch.material_override = first.material_override
		batch.cast_shadow = first.cast_shadow
		container.add_child(batch)
		for index in entries.size():
			var source: MeshInstance3D = entries[index].source
			multi.set_instance_transform(index, entries[index].transform)
			source.set_meta("road_batch_node", batch)
			source.set_meta("road_batch_index", index)
			source.visible = false
	return {"container":container, "sources":sources, "source_count":sources.size(), "batch_count":groups.size()}

static func set_enabled(data: Dictionary, enabled: bool) -> void:
	data.container.visible = enabled
	for source in data.sources: source.visible = not enabled

static func _collect(node: Node, sources: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and node.mesh is BoxMesh and node.material_override != null:
		sources.append(node)
	for child in node.get_children(): _collect(child, sources)
