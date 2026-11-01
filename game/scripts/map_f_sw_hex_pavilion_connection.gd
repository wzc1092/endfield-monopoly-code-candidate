extends RefCounted

## Complete six-sided water pavilion remains a separate scenery object.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(
		bridge,"res://assets/environment/sw_hex_water_pavilion/sw_hex_water_pavilion.tscn",
		Vector3(-36.4,-0.09,21.2),0.0,false)
