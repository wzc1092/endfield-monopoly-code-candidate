extends RefCounted

## Complete authored rock headland. Equipment remains whole on its bearings.
static func build(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "NortheastRockHeadland"
	root.position = Vector3(37.125, -0.09, -21.95)
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	var rock := MeshInstance3D.new()
	rock.name = "CompleteClosedHeadland"
	rock.mesh = _mesh()
	rock.material_override = helper.material(Color("77817d"))
	root.add_child(rock)
	var concrete: Material = helper.material(Color("a5afa4"))
	helper.box(root, "CompleteConveyorBearing", Vector3(-0.625, 2.46, -0.35), Vector3(1.58, 0.12, 4.2), concrete)
	helper.box(root, "CompleteHoistBearing", Vector3(0.775, 2.46, 1.65), Vector3(1.40, 0.12, 1.70), concrete)
	helper.asset(root, "res://assets/environment/ne_quarry_hoist/ne_quarry_hoist.tscn", Vector3(0.775, 2.52, 1.65), 0.0, false)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)

static func _mesh() -> ArrayMesh:
	var outline: Array[Vector2] = [
		Vector2(-1.525, -2.45), Vector2(-0.55, -2.45), Vector2(0.45, -2.40),
		Vector2(1.525, -2.45), Vector2(1.49, -1.30), Vector2(1.525, 0.0),
		Vector2(1.47, 1.20), Vector2(1.525, 2.45), Vector2(0.40, 2.40),
		Vector2(-0.50, 2.45), Vector2(-1.525, 2.45), Vector2(-1.50, 1.10),
		Vector2(-1.525, -0.10), Vector2(-1.49, -1.30),
	]
	var layers: Array[PackedVector3Array] = []
	for layer in range(4):
		var ring := PackedVector3Array()
		var height: float = [0.0, 0.75, 1.55, 2.40][layer]
		for index in range(outline.size()):
			var p: Vector2 = outline[index]
			var taper: float = 1.0 if layer in [0, 3] else 0.94 + 0.05 * sin(float(index * 3 + layer))
			ring.append(Vector3(p.x * taper, height, p.y * taper))
		layers.append(ring)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in range(3):
		for index in range(outline.size()):
			var next: int = (index + 1) % outline.size()
			_triangle(surface, layers[layer][index], layers[layer + 1][index], layers[layer][next])
			_triangle(surface, layers[layer][next], layers[layer + 1][index], layers[layer + 1][next])
	for index in range(outline.size()):
		var next: int = (index + 1) % outline.size()
		_triangle(surface, Vector3.ZERO, layers[0][index], layers[0][next])
		_triangle(surface, Vector3(0.0, 2.4, 0.0), layers[3][next], layers[3][index])
	surface.generate_normals()
	return surface.commit()

static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
