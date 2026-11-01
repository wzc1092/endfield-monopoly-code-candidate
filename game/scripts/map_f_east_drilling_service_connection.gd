extends RefCounted

## Complete offshore service group; maintenance bridge is scenery only.
static func build(bridge: Node3D) -> void:
	var helper = preload("res://scripts/map_f_western_waterfront.gd")
	var root := Node3D.new()
	root.name = "EastDrillingServicePlatform"
	bridge.add_child(root)
	var concrete := helper.material(Color("929d97"))
	var wet := helper.material(Color("566963"))
	var steel := helper.material(Color("726a55"))
	helper.box(root,"FullPlatformBearing",Vector3(40.2,-0.645,-13.5),Vector3(2.4,0.81,2.9),wet)
	helper.box(root,"FullMaintenanceBridge",Vector3(39.15,-0.185,-13.5),Vector3(2.3,0.19,0.5),concrete)
	for x in [38.3,39.2,40.1]:
		helper.box(root,"BridgeFullPier",Vector3(x,-0.615,-13.5),Vector3(0.18,0.87,0.38),wet)
		for z in [-13.76,-13.24]:
			helper.box(root,"BridgeRailPost",Vector3(x,0.24,z),Vector3(0.045,0.66,0.045),steel)
	for z in [-13.76,-13.24]:
		helper.box(root,"BridgeHandrail",Vector3(39.15,0.57,z),Vector3(2.3,0.045,0.045),steel)
	helper.asset(root,"res://assets/environment/east_drilling_service_group/east_drilling_service_group.tscn",Vector3(40.2,-.09,-13.5),0.0,false)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
