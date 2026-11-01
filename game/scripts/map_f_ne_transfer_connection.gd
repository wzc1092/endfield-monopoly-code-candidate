extends RefCounted

## Complete plant connections stay independent of road movement and ownership.
static func build(bridge: Node3D) -> void:
	var helper = preload("res://scripts/map_f_western_waterfront.gd")
	var bearing := Node3D.new()
	bearing.name = "NortheastTransferTowerBearing"
	bridge.add_child(bearing)
	var concrete: Material = helper.material(Color("a5afa4"))
	# Rear pad rests on the whole headland; front pedestals stand beyond its edge.
	helper.box(bearing, "CompleteTransferTowerPad", Vector3(36.1,2.37,-19.7), Vector3(1.0,0.12,1.0), concrete)
	for x in [35.85,36.35]:
		helper.box(bearing, "CompleteOutsideHeadlandPedestal", Vector3(float(x),1.11,-19.28), Vector3(0.22,2.40,0.22), concrete)
		helper.box(bearing, "CompletePedestalGroundFoot", Vector3(float(x),-0.04,-19.28), Vector3(0.38,0.10,0.38), concrete)
	helper.asset(bridge, "res://assets/environment/ne_transfer_plant/ne_transfer_plant.tscn", Vector3(36.1,2.43,-19.7), 0.0, false)
