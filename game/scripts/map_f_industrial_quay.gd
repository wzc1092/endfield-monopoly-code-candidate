extends RefCounted

## Full-sized perimeter props are separate from all playable road and lot nodes.
static func build(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "ValleyIndustrialQuay"
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	var concrete: Material = helper.material(Color("a4a7a4"))
	var dark: Material = helper.material(Color("444d51"))
	var yellow: Material = helper.material(Color("d2aa43"))
	helper.asset(root, "res://assets/environment/east_transfer_pair/east_transfer_pair.tscn", Vector3(36.4, -0.09, 8.8), 0.0, false)
	helper.asset(root, "res://assets/environment/industrial_iu28/repair_group.tscn", Vector3(34.7, -0.09, 8.8), 0.0, false)
	helper.asset(root, "res://assets/environment/east_low_gallery/east_low_gallery.tscn", Vector3(37.9, -0.09, 8.8), 0.0, false)
	helper.asset(root, "res://assets/environment/industrial_iu28/thermal_group.tscn", Vector3(8.0, -0.09, -22.8), 0.0, false)
	helper.asset(root, "res://assets/environment/quarry_workshops/quarry_workshops.tscn", Vector3(21.5, -0.69, -23.0), 0.0, false)
	helper.asset(root, "res://assets/environment/industrial_iu28/electric_miner.glb", Vector3(32.0, -0.09, -23.0), 0.0, false)
	helper.asset(root, "res://assets/environment/industrial_iu28/refinery.glb", Vector3(34.4, -0.09, -23.2), 0.0, false)
	helper.asset(root, "res://assets/environment/east_lifting_tower/east_lifting_tower.tscn", Vector3(35.5, -0.09, -14.7), 0.0, false)
	for index in range(3):
		var z: float = [-10.0, -4.0, 21.3][index]
		helper.box(root, "QuayBearing_%d" % index, Vector3(35.5, -0.205, z), Vector3(2.2, 0.23, 2.6), concrete)
		helper.asset(root, "res://assets/environment/industrial_quay_crane/industrial_quay_crane.tscn", Vector3(35.5, -0.09, z), 0.0, false)
		for side in [-1.0, 1.0]:
			helper.box(root, "SafetyEdge_%d_%s" % [index, side], Vector3(35.5, -0.06, z + side * 1.23), Vector3(2.2, 0.06, 0.1), yellow)
		for bolt in range(4):
			helper.box(root, "QuayFastener_%d_%d" % [index, bolt], Vector3(34.53 + bolt * 0.64, -0.055, z + 1.05), Vector3(0.08, 0.07, 0.08), dark)
	var props := "res://assets/environment/industrial_quay_props/"
	for z in [-15.0, 0.0, 19.0]:
		helper.asset(root, props + "quay_bollards_and_fenders.tscn", Vector3(38.1, -0.09, float(z)), -PI / 2.0, false)
	for z in [-18.8, -0.8]:
		helper.asset(root, props + "quay_container_stack.tscn", Vector3(35.2, -0.09, float(z)), 0.0, false)
	for z in [-7.2, 18.0]:
		helper.asset(root, props + "quay_cable_reel.tscn", Vector3(35.1, -0.09, float(z)), 0.0, false)
	for z in [-22.3, 18.0]:
		var y: float = 2.43 if float(z) == -22.3 else -0.09
		helper.asset(root, "res://assets/environment/valley_conveyor/valley_conveyor.tscn", Vector3(36.5, y, float(z)), PI / 2.0, false)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
