extends RefCounted

## Full west quay extension and an authored corner connector, scenery only.
static func build(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "NorthwestQuayConnection"
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	var stone: Material = helper.material(Color("a4afa4"))
	var cap: Material = helper.material(Color("bcc4b5"))
	helper.asset(root, "res://assets/environment/nw_quay_corner/nw_quay_corner.tscn", Vector3(-36.6, -0.09, -23.75), 0.0, false)
	for z in [-19.0, -15.8]:
		helper.asset(root, "res://assets/scheme1_candidates/S1AL-seawall-buttress-module-native.glb", Vector3(-38.1, -0.09, float(z)))
	# This new complete connector is authored to the end points, not cut from
	# an existing wall or terrain block.
	helper.box(root, "CompleteCornerConnectorWall", Vector3(-38.1, 0.61, -21.675), Vector3(0.48, 1.40, 2.15), stone)
	helper.box(root, "CornerConnectorCap", Vector3(-38.1, 1.365, -21.675), Vector3(0.62, 0.11, 2.15), cap)
	helper.box(root, "CornerMaintenanceDeck", Vector3(-37.50, -0.055, -21.675), Vector3(0.68, 0.07, 2.15), cap)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
