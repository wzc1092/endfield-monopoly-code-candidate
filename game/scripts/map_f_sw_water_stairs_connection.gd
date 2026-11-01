extends RefCounted

## Full stone stair and low platform are scenery only.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(bridge,"res://assets/environment/sw_water_stairs/sw_water_stairs.tscn",Vector3(-33.8,-.09,24.0),0.0,false)
