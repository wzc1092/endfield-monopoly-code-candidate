extends RefCounted

## Original closed rock objects following the grey quarry-cliff source brief.
## These perimeter objects never contribute cells to the playable road graph.
static func build(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "NorthernQuarryOutcrop"
	root.position = Vector3(27.0, -0.09, -23.0)
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	var ground: Material = helper.material(Color("8d8064"))
	helper.box(root, "CompactedQuarryGround", Vector3(0.0, 0.025, 0.0), Vector3(6.0, 0.05, 2.8), ground)
	var formations: Array[Vector4] = [
		Vector4(-2.15, -0.30, 1.55, 2.25),
		Vector4(-0.90, -0.40, 1.70, 2.75),
		Vector4(0.45, -0.35, 1.65, 3.00),
		Vector4(1.90, -0.40, 1.65, 2.45),
		Vector4(-1.90, 0.90, 0.66, 0.48),
		Vector4(-0.85, 0.98, 0.78, 0.62),
		Vector4(0.10, 0.92, 0.55, 0.40),
		Vector4(1.08, 0.95, 0.70, 0.55),
		Vector4(2.22, 0.89, 0.62, 0.42),
	]
	for index in range(formations.size()):
		var spec: Vector4 = formations[index]
		var node := MeshInstance3D.new()
		node.name = "CompleteQuarryRock%02d" % index
		node.position = Vector3(spec.x, 0.05, spec.y)
		node.mesh = _closed_rock(spec.z, spec.w, index)
		var shade: float = 0.39 + float(index % 4) * 0.035
		node.material_override = helper.material(Color(shade, shade + 0.025, shade + 0.035))
		root.add_child(node)

static func _closed_rock(width: float, height: float, seed_index: int) -> ArrayMesh:
	var rings: Array[PackedVector3Array] = []
	for layer in range(4):
		var vertices := PackedVector3Array()
		var taper: float = [1.0, 0.94, 0.83, 0.65][layer]
		for corner in range(7):
			var angle: float = TAU * float(corner) / 7.0
			var variation: float = 0.91 + 0.08 * sin(float(corner * 5 + layer * 3 + seed_index))
			var y: float = height * float(layer) / 3.0
			if layer > 0:
				y += height * 0.025 * sin(float(corner + seed_index * 2))
			vertices.append(Vector3(cos(angle) * width * 0.5 * taper * variation, y, sin(angle) * width * 0.39 * taper * variation))
		rings.append(vertices)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in range(3):
		for corner in range(7):
			var next: int = (corner + 1) % 7
			_triangle(surface, rings[layer][corner], rings[layer + 1][corner], rings[layer][next])
			_triangle(surface, rings[layer][next], rings[layer + 1][corner], rings[layer + 1][next])
	for corner in range(7):
		var next: int = (corner + 1) % 7
		_triangle(surface, Vector3.ZERO, rings[0][corner], rings[0][next])
		_triangle(surface, Vector3(0.0, height, 0.0), rings[3][next], rings[3][corner])
	surface.generate_normals()
	return surface.commit()

static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
