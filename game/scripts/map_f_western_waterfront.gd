extends RefCounted

## AM forest greenway and AN covered-bridge courtyard, authored at full dimensions.
## The western canal occupies the existing perimeter; playable cells stay independent.
static var _box_meshes: Dictionary = {}
static func asset(parent: Node3D, path: String, at: Vector3, yaw: float = 0.0, imported: bool = true) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var instance := scene.instantiate() as Node3D
	instance.name = "WaterfrontAsset_%d" % parent.get_child_count()
	instance.position = at
	instance.rotation.y = yaw
	if imported:
		instance.scale = Vector3.ONE * 12.0
	preload("res://scripts/map_f_scenery_runtime_boundary.gd").apply(instance)
	parent.add_child(instance)
	# Include parts created synchronously by the scenery's ready callback.
	preload("res://scripts/map_f_scenery_runtime_boundary.gd").apply(instance)
	# Only scenery uses this loader. Reuse complete static-box batching after
	# the scene builds its authored parts; motion-tagged parts remain separate.
	preload("res://scripts/map_f_industrial_style_iu28.gd").apply_native(instance,path)
	instance.set_meta("ground_r7_receipt", preload("res://scripts/map_f_ground_surface_r7.gd").apply(instance))
	preload("res://scripts/map_f_static_scenery_batches.gd").build(instance)
	return instance

static func box(parent: Node3D, label: String, at: Vector3, dimensions: Vector3, material: Material, yaw: float = 0.0) -> void:
	var node := MeshInstance3D.new()
	node.name = label
	node.set_meta("ground_authored_name", label)
	var mesh: BoxMesh = _box_meshes.get(dimensions) as BoxMesh
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = dimensions
		_box_meshes[dimensions] = mesh
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.rotation.y = yaw
	parent.add_child(node)

static func material(colour: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = colour
	result.roughness = 0.92
	return result

static func segment(parent: Node3D, name: String, first: Vector2, last: Vector2, width: float, y: float, depth: float, surface: Material) -> Rect2:
	var direction := last - first
	var yaw := atan2(direction.x, direction.y)
	var centre := (first + last) * 0.5
	box(parent, name, Vector3(centre.x, y, centre.y), Vector3(width, depth, direction.length() + 0.04), surface, yaw)
	var normal := Vector2(direction.y, -direction.x).normalized() * width * 0.5
	var low := first.min(last).min(first + normal).min(first - normal).min(last + normal).min(last - normal)
	var high := first.max(last).max(first + normal).max(first - normal).max(last + normal).max(last - normal)
	return Rect2(low, high - low)

static func excavate(earth: Dictionary, holes: Array[Rect2], root: Node3D) -> void:
	var helper = load("res://scripts/scheme1_ak_excavation.gd")
	var originals: Array = earth.node.find_children("*", "MeshInstance3D", true, false)
	var replacements := Node3D.new()
	replacements.name = "WesternCanalEarth"
	earth.node.add_child(replacements)
	for raw in originals:
		var source := raw as MeshInstance3D
		if not source.is_visible_in_tree() or not source.mesh is BoxMesh:
			continue
		var bounds: AABB = source.global_transform * source.get_aabb()
		var pieces: Array[Rect2] = [Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))]
		for hole in holes:
			var next: Array[Rect2] = []
			for piece in pieces:
				next.append_array(helper.cut(piece, hole))
			pieces = next
		source.hide()
		for piece in pieces:
			helper.patch(replacements, piece, bounds.get_center().y, bounds.size.y, source.material_override, "WaterfrontGround")
	var bearing := material(Color("606e68"))
	for hole in holes:
		helper.patch(replacements, hole, -0.995, 0.15, bearing, "WaterfrontFullBearing")

static func build(bridge, earth: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "AM_AN_WesternWaterfront"
	bridge.add_child(root)
	var candidates := "res://assets/scheme1_candidates/"
	var stone := material(Color("adb3a6"))
	var concrete := material(Color("bcc2b5"))
	var submerged := material(Color("596b64"))
	var timber := material(Color("67482e"))
	var water := ShaderMaterial.new()
	water.shader = load("res://shaders/scheme1_ak_candidate_water.gdshader")
	water.set_shader_parameter("surface_mode", true)
	var holes: Array[Rect2] = []
	for index in range(5):
		var z := -10.6 + index * 7.2
		asset(root, candidates + "S1AL-folded-canal-native.glb", Vector3(-36.4, -0.09, z))
		holes.append(Rect2(Vector2(-38.33, z - 3.6), Vector2(3.86, 7.2)))
	for index in range(11):
		asset(root, candidates + "S1AL-seawall-buttress-module-native.glb", Vector3(-38.1, -0.09, -12.6 + index * 3.2))
	# Short offset channel joins AL's open southern end to the perimeter greenway.
	var bends: Array[Vector2] = [Vector2(-33.1,-15.4),Vector2(-33.1,-15.1),Vector2(-33.5,-14.9),Vector2(-34.5,-14.6),Vector2(-35.8,-14.3),Vector2(-36.4,-14.2)]
	for index in range(bends.size() - 1):
		var first: Vector2 = bends[index]
		var last: Vector2 = bends[index + 1]
		holes.append(segment(root,"OffsetCanalBed%d" % index,first,last,3.86,-0.855,0.13,submerged))
		segment(root,"OffsetCanalWater%d" % index,first,last,2.38,-0.455,0.03,water)
		var normal := Vector2((last-first).y,-(last-first).x).normalized()
		for side in [-1.0,1.0]:
			segment(root,"OffsetBank%d_%s" % [index,side],first+normal*1.50*side,last+normal*1.50*side,0.60,-0.435,0.71,concrete)
			segment(root,"OffsetCoping%d_%s" % [index,side],first+normal*1.50*side,last+normal*1.50*side,0.66,-0.045,0.09,concrete)
	segment(root,"AMForestBankWalk",Vector2(-34.2,-14.0),Vector2(-34.2,14.9),0.42,-0.0725,0.035,stone)
	for index in range(9):
		var pine := index % 2 == 0
		asset(root,candidates + ("S1AJ-layered-pine-native.glb" if pine else "S1AK-multi-stem-purple-flowering-tree-native.glb"),Vector3(-34.84,0.00268071 if pine else 0.0,-12.4+index*3.65),index*0.7)
	for index in range(8):
		asset(root,candidates+"S1AL-natural-canal-rocks-native.glb",Vector3(-36.4+(0.18 if index%2 else -0.18),-0.79,-11.5+index*4.3),index*0.9)
	asset(root,"res://assets/environment/s1an_covered_bridge/s1an_covered_bridge.tscn",Vector3(-35.15,-0.09,17.0),0.0,false)
	for x in [-37.0,-33.3]:
		box(root,"ANBridgeStoneBearing",Vector3(x,-0.605,17.0),Vector3(0.46,0.50,1.63),concrete)
	segment(root,"ANBridgeLanding",Vector2(-31.65,17.0),Vector2(-31.35,17.0),0.65,-0.0725,0.035,stone)
	segment(root,"ANCourtyardApproach",Vector2(-31.35,17.0),Vector2(-31.35,19.7),0.65,-0.0725,0.035,stone)
	box(root,"ANCourtyardFloor",Vector3(-29.0,-0.065,20.3),Vector3(4.6,0.05,3.6),stone)
	asset(root,candidates+"S1AL-blue-roof-cottage-native.glb",Vector3(-29.8,-0.04,19.8))
	asset(root,candidates+"S1AL-blue-roof-canal-gatehouse-native.glb",Vector3(-27.7,-0.04,19.8),PI*0.5)
	for item in [[-29.0,18.43,4.7,0.14],[-26.63,20.3,0.14,3.8],[-29.0,22.17,4.7,0.14]]:
		box(root,"ANCourtyardWhiteWall",Vector3(float(item[0]),0.385,float(item[1])),Vector3(float(item[2]),0.90,float(item[3])),concrete)
	asset(root,"res://assets/environment/s1an_octagonal_pavilion/s1an_octagonal_pavilion.tscn",Vector3(-31.6,-0.09,22.6),0.0,false)
	var mouth := Rect2(Vector2(-38.25,21.8),Vector2(5.5,3.2))
	holes.append(mouth)
	box(root,"ANSouthMouthBed",Vector3(-35.5,-0.855,23.4),Vector3(5.5,0.13,3.2),submerged)
	box(root,"ANSouthMouthWater",Vector3(-35.5,-0.455,23.4),Vector3(5.48,0.03,3.18),water)
	for side_x in [-38.16,-32.84]:
		box(root,"ANMouthRevetment",Vector3(side_x,-0.435,23.4),Vector3(0.18,0.71,3.2),concrete)
	for index in range(8):
		var z := 21.65+index*0.23
		box(root,"ANWoodPierBoard%d" % index,Vector3(-35.1,0.10,z),Vector3(0.90,0.14,0.21),timber)
		for side in [-1.0,1.0]:
			box(root,"ANPierTimberPost",Vector3(-35.1+side*0.42,-0.085,z),Vector3(0.065,1.41,0.065),timber)
			box(root,"ANPierHandrail",Vector3(-35.1+side*0.42,0.59,z),Vector3(0.06,0.06,0.25),timber)
	box(root,"ANConcretePlatformBearing",Vector3(-35.1,-0.79,24.0),Vector3(2,0.20,2),concrete)
	box(root,"ANConcretePlatformDeck",Vector3(-35.1,0.10,24.0),Vector3(2,0.20,2),concrete)
	for x in [-35.78,-34.42]:
		for z in [23.32,24.68]:
			box(root,"ANOpenPlatformPillar",Vector3(x,-0.345,z),Vector3(0.40,0.69,0.40),concrete)
	excavate(earth,holes,root)
	load("res://scripts/scheme1_ak_candidate_water.gd").apply(root)
	root.set_meta("ground_r7_receipt", preload("res://scripts/map_f_ground_surface_r7.gd").apply(root))
	load("res://scripts/map_f_static_scenery_batches.gd").build(root)
	return root
