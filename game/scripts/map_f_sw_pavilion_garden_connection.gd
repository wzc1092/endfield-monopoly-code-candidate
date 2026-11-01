extends RefCounted

## Complete garden does not write road or property state.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(bridge,"res://assets/environment/sw_pavilion_garden/sw_pavilion_garden.tscn",Vector3(-27.1,-.09,22.65),0.0,false)
