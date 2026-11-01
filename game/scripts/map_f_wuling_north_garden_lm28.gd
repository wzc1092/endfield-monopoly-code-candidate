extends RefCounted

const PINE: PackedScene = preload("res://assets/nature_r6/layered-pine.glb")
const CAMPHOR: PackedScene = preload("res://assets/nature_r5/camphor.glb")
const SHRUB: PackedScene = preload("res://assets/nature_r5/low-shrub.glb")

## LM28's 22 approved scenery objects; every reserved box is in bridge space.
static func build(bridge: Node3D) -> void:
	var root: Node3D = Node3D.new()
	root.name = "WulingNorthGardenLM28"
	_add_plant(root, PINE, "G1_T1",
		Vector3(-27.325, -0.09, -11.325), Vector3(0.85, 1.35, 0.85))
	_add_plant(root, SHRUB, "G1_S1",
		Vector3(-27.150, -0.09, -12.250), Vector3(0.50, 0.22, 0.50))
	_add_plant(root, SHRUB, "G1_S2",
		Vector3(-27.150, -0.09, -9.750), Vector3(0.50, 0.22, 0.50))
	_add_plant(root, CAMPHOR, "G2_T1",
		Vector3(-16.125, -0.09, -10.075), Vector3(0.85, 1.15, 0.85))
	_add_plant(root, SHRUB, "G2_S1",
		Vector3(-15.940, -0.09, -10.990), Vector3(0.48, 0.22, 0.48))
	_add_plant(root, SHRUB, "G2_S2",
		Vector3(-15.900, -0.09, -9.200), Vector3(0.40, 0.18, 0.40))
	_add_plant(root, CAMPHOR, "G3_T1",
		Vector3(-12.250, -0.09, -8.900), Vector3(1.20, 1.40, 1.20))
	_add_plant(root, PINE, "G3_T2",
		Vector3(-10.075, -0.09, -8.975), Vector3(0.85, 1.40, 0.85))
	_add_plant(root, SHRUB, "G3_S1",
		Vector3(-12.150, -0.09, -9.800), Vector3(0.50, 0.22, 0.50))
	_add_plant(root, SHRUB, "G3_S2",
		Vector3(-11.050, -0.09, -9.700), Vector3(0.50, 0.22, 0.50))
	_add_plant(root, SHRUB, "G3_S3",
		Vector3(-9.550, -0.09, -9.800), Vector3(0.50, 0.22, 0.50))
	_add_plant(root, SHRUB, "G3_S4",
		Vector3(-9.500, -0.09, -8.100), Vector3(0.50, 0.22, 0.50))

	var stone: StandardMaterial3D = StandardMaterial3D.new()
	stone.albedo_color = Color(0.64, 0.61, 0.55, 1.0)
	stone.roughness = 1.0
	stone.metallic = 0.0
	stone.metallic_specular = 0.1
	_add_stone(root, stone, "CourtPath",
		Vector3(-24.350, -0.09, -13.730), Vector3(1.200, 0.125, 0.390))
	_add_stone(root, stone, "CourtEdgeNW",
		Vector3(-26.180, -0.09, -13.540), Vector3(1.710, 0.105, 0.170))
	_add_stone(root, stone, "CourtEdgeNE",
		Vector3(-23.030, -0.09, -13.540), Vector3(1.710, 0.105, 0.170))
	_add_stone(root, stone, "CourtEdgeW",
		Vector3(-26.180, -0.09, -13.370), Vector3(0.130, 0.105, 0.700))
	_add_stone(root, stone, "CourtEdgeE",
		Vector3(-21.450, -0.09, -13.370), Vector3(0.130, 0.105, 0.700))
	_add_stone(root, stone, "BellPath",
		Vector3(-19.225, -0.09, -13.730), Vector3(1.200, 0.125, 0.550))
	_add_stone(root, stone, "BellEdgeNW",
		Vector3(-20.930, -0.09, -13.400), Vector3(1.585, 0.105, 0.200))
	_add_stone(root, stone, "BellEdgeNE",
		Vector3(-17.905, -0.09, -13.400), Vector3(1.585, 0.105, 0.200))
	_add_stone(root, stone, "BellEdgeW",
		Vector3(-20.930, -0.09, -13.200), Vector3(0.130, 0.105, 0.680))
	_add_stone(root, stone, "BellEdgeE",
		Vector3(-16.450, -0.09, -13.200), Vector3(0.130, 0.105, 0.680))
	preload("res://scripts/map_f_scenery_runtime_boundary.gd").apply(root)
	bridge.add_child(root)

static func _add_plant(root: Node3D, scene: PackedScene, object_name: String,
		minimum: Vector3, limit: Vector3) -> void:
	var plant: Node3D = Node3D.new()
	plant.name = object_name
	var content: Node3D = scene.instantiate() as Node3D
	plant.add_child(content)
	var bounds: AABB = preload("res://scripts/map_f_landmarks_lm26.gd")._mesh_bounds(plant)
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0 or bounds.size.z <= 0.0:
		push_error("LM28 plant has no usable bounds: " + object_name)
		plant.free()
		return
	var fit: float = minf(limit.x / bounds.size.x,
		minf(limit.y / bounds.size.y, limit.z / bounds.size.z))
	var bottom_center: Vector3 = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	plant.scale = Vector3.ONE * fit
	plant.position = minimum + Vector3(limit.x * 0.5, 0.0, limit.z * 0.5) - bottom_center * fit
	root.add_child(plant)

static func _add_stone(root: Node3D, material: Material, object_name: String,
		minimum: Vector3, size: Vector3) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var stone: MeshInstance3D = MeshInstance3D.new()
	stone.name = object_name
	stone.mesh = mesh
	stone.material_override = material
	stone.position = minimum + size * 0.5
	root.add_child(stone)
