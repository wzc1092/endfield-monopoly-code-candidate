extends RefCounted

## Native service facilities stay separate from the existing cranes and roads.
static func build(bridge: Node3D) -> void:
	var helper = preload("res://scripts/map_f_western_waterfront.gd")
	var prefix := "res://assets/environment/quarry_service_yard/"
	helper.asset(bridge, prefix + "quarry_container_cabins.tscn", Vector3(35.2,-0.09,2.6), 0.0, false)
	helper.asset(bridge, prefix + "quarry_mobile_service.tscn", Vector3(35.1,-0.09,14.8), 0.0, false)
