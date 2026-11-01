extends RefCounted

## Grey rock headland and complete stone-to-concrete retaining waterfront.
static func build(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "SoutheastRockshoreTransition"
	root.position = Vector3(28.5, -0.09, 22.8)
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	var quarry = load("res://scripts/map_f_northern_quarry.gd")
	var stone: Material = helper.material(Color("929d96"))
	var concrete: Material = helper.material(Color("aab1a7"))
	var cap: Material = helper.material(Color("c0c5b7"))
	var metal: Material = helper.material(Color("596762"))
	# Move the complete platform upward; new closed bearings support its feet.
	helper.asset(root, "res://assets/environment/se_equipment_platform/se_equipment_platform.tscn", Vector3(3.3, 2.0, 0.0), 0.0, false)
	helper.box(root, "CompleteRaisedPlatformLowerFoundation", Vector3(3.3,0.075,0), Vector3(2.8,0.15,2.6), concrete)
	for side_x in [-0.96,0.96]:
		for side_z in [-0.78,0.78]:
			var x: float = 3.3+float(side_x)
			var z: float = float(side_z)
			helper.box(root, "CompletePlatformLowerPedestal", Vector3(x,1.075,z), Vector3(0.44,1.85,0.44), concrete)
	for side_z in [-0.78,0.78]:
		_full_bar(root, "LowerPlatformSteelCrossBrace", Vector3(2.34,0.25,float(side_z)), Vector3(4.26,1.9,float(side_z)), 0.065, metal)
		_full_bar(root, "LowerPlatformSteelCrossBraceReturn", Vector3(4.26,0.25,float(side_z)), Vector3(2.34,1.9,float(side_z)), 0.065, metal)
	for ladder_x in [3.06,3.54]:
		helper.box(root, "CompleteLowerLadderFoot", Vector3(float(ladder_x),0.175,1.15), Vector3(0.12,0.05,0.16), metal)
		_full_bar(root, "CompleteLowerLadderRail", Vector3(float(ladder_x),0.20,1.15), Vector3(float(ladder_x),2.10,1.15), 0.038, metal)
	for rung_index in range(8):
		var rung_y: float = 0.30+float(rung_index)*0.24
		_full_bar(root, "LowerLadderClosedRung", Vector3(3.06,rung_y,1.15), Vector3(3.54,rung_y,1.15), 0.034, metal)
	helper.asset(root, "res://assets/environment/se_platform_transfer/se_platform_transfer.tscn", Vector3.ZERO, 0.0, false)
	var formations: Array[Vector4] = [
		Vector4(-1.10, -0.58, 1.55, 1.80),
		Vector4(0.05, -0.68, 1.78, 2.55),
		Vector4(1.06, -0.48, 1.43, 2.10),
		Vector4(-1.0, 0.64, 0.78, 0.65),
		Vector4(0.0, 0.88, 0.90, 0.85),
		Vector4(1.02, 0.78, 0.64, 0.48),
	]
	for index in range(formations.size()):
		var spec: Vector4 = formations[index]
		var node := MeshInstance3D.new()
		node.name = "CompleteShoreRock%02d" % index
		node.position = Vector3(spec.x, 0.0, spec.y)
		node.mesh = quarry._closed_rock(spec.z, spec.w, index + 19)
		var shade: float = 0.40 + float(index % 3) * 0.028
		node.material_override = helper.material(Color(shade, shade + 0.025, shade + 0.035))
		root.add_child(node)
	# All new wall spans are complete closed solids, with distinct stone and
	# concrete sections. They do not borrow the generated block's fake roads.
	for limits in [Vector2(-3.2, -0.8), Vector2(-0.8, 1.6), Vector2(1.6, 4.8)]:
		var length: float = limits.y - limits.x
		var x: float = (limits.x + limits.y) * 0.5
		var wall_material: Material = stone if limits.x < -1.0 else concrete
		var height: float = 2.2 if limits.x < -1.0 else 2.6
		helper.box(root, "FullShoreRetainingWall", Vector3(x, height * 0.5, 1.74), Vector3(length, height, 0.24), wall_material)
		helper.box(root, "ShoreWallCap", Vector3(x, height + 0.06, 1.74), Vector3(length, 0.12, 0.36), cap)
		helper.box(root, "ShoreTopMaintenanceDeck", Vector3(x, height - 0.06, 1.37), Vector3(length, 0.12, 0.48), cap)
		if limits.x < -1.0:
			helper.box(root, "FullStoneBalustrade", Vector3(x, height + 0.31, 1.78), Vector3(length, 0.38, 0.12), stone)
		else:
			helper.box(root, "ShoreSafetyHandrail", Vector3(x, height + 0.61, 1.78), Vector3(length, 0.045, 0.045), metal)
			for post in range(5):
				var post_x: float = limits.x + 0.12 + (length - 0.24) * float(post) / 4.0
				helper.box(root, "ShoreSafetyPost", Vector3(post_x, height + 0.31, 1.78), Vector3(0.04, 0.60, 0.04), metal)
	for rail_x in [3.23, 3.77]:
		helper.box(root, "CompleteWallLadderRail", Vector3(float(rail_x), 1.35, 1.94), Vector3(0.04, 2.60, 0.04), metal)
	for rung in range(10):
		helper.box(root, "WallLadderRung", Vector3(3.5, 0.16 + float(rung) * 0.26, 1.95), Vector3(0.54, 0.04, 0.05), metal)
	helper.box(root, "InboardServiceWalk", Vector3(0.8, 0.025, -2.3), Vector3(8.0, 0.05, 0.42), cap)
	helper.asset(root, "res://assets/scheme1_candidates/S1AH-gold-reeds-native.glb", Vector3(-2.6, 0.0, 0.5), 0.4)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)

static func _full_bar(parent: Node3D, label: String, a: Vector3, b: Vector3, width: float, surface: Material) -> void:
	var axis: Vector3 = (b-a).normalized()
	var reference: Vector3 = Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var transverse: Vector3 = axis.cross(reference).normalized()
	var node := MeshInstance3D.new()
	node.name = label
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width,a.distance_to(b),width)
	node.mesh = mesh
	node.material_override = surface
	node.transform = Transform3D(Basis(transverse,axis,transverse.cross(axis).normalized()),(a+b)*0.5)
	parent.add_child(node)
