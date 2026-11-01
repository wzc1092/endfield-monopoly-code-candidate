extends RefCounted

## Candidate-only adapter. Keep gameplay space clear without editing source GLBs.
## Removing crossing triangles can cut decorative objects: art review is mandatory.
const CELL := 1.25
const MARGIN := 0.18

static func protected_rects(design: Dictionary) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for raw in design.cells:
		var cell: Dictionary = raw
		if str(cell.kind) == "OPEN_TERRAIN":
			continue
		var center := Vector2((float(cell.col) - 26.5) * CELL, (float(cell.row) - 15.5) * CELL)
		result.append(Rect2(center - Vector2.ONE * (CELL * 0.5 + MARGIN), Vector2.ONE * (CELL + 2 * MARGIN)))
	return result

static func adapt(source: Node3D, protected: Array[Rect2], allowed_bounds: Rect2 = Rect2()) -> Dictionary:
	var result := Node3D.new()
	result.name = "AdaptedStaticScenery"
	var counts := {"before_triangles": 0, "after_triangles": 0, "removed_triangles": 0, "mesh_count": 0}
	_visit(source, result, protected, counts, allowed_bounds)
	return {"node": result, "counts": counts, "scope": "CANDIDATE_GEOMETRY_CLEARANCE_ONLY_ART_UNAPPROVED"}

static func _visit(node: Node, target: Node3D, protected: Array[Rect2], counts: Dictionary, allowed_bounds: Rect2) -> void:
	if node is MeshInstance3D:
		var original := node as MeshInstance3D
		var mesh := ArrayMesh.new()
		var world := original.global_transform
		var mesh_box: AABB = world * original.get_aabb()
		var footprint := Rect2(Vector2(mesh_box.position.x, mesh_box.position.z), Vector2(mesh_box.size.x, mesh_box.size.z))
		var nearby: Array[Rect2] = []
		for rect in protected:
			if rect.intersects(footprint, true):
				nearby.append(rect)
		for surface in range(original.mesh.get_surface_count()):
			var arrays := original.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for index in range(vertices.size()):
					indices.append(index)
			var kept := PackedInt32Array()
			for offset in range(0, indices.size(), 3):
				counts.before_triangles += 1
				var a: Vector3 = world * vertices[indices[offset]]
				var b: Vector3 = world * vertices[indices[offset + 1]]
				var c: Vector3 = world * vertices[indices[offset + 2]]
				var low := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.z, minf(b.z, c.z)))
				var high := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.z, maxf(b.z, c.z)))
				var triangle_box := Rect2(low, high - low)
				var blocked := allowed_bounds.has_area() and not (allowed_bounds.has_point(low) and allowed_bounds.has_point(high))
				for rect in nearby:
					if rect.intersects(triangle_box, true):
						blocked = true
						break
				if not blocked:
					kept.append(indices[offset])
					kept.append(indices[offset + 1])
					kept.append(indices[offset + 2])
					counts.after_triangles += 1
			if kept.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = kept
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, original.get_active_material(surface))
		if mesh.get_surface_count() > 0:
			var copy := MeshInstance3D.new()
			copy.mesh = mesh
			copy.transform = world
			target.add_child(copy)
			counts.mesh_count += 1
	for child in node.get_children():
		_visit(child, target, protected, counts, allowed_bounds)
	counts.removed_triangles = counts.before_triangles - counts.after_triangles
