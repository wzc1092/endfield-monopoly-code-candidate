extends RefCounted

## Complete stepped return remains scenery, not a new player route.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(bridge,"res://assets/environment/south_west_wall_return/south_west_wall_return.tscn",Vector3(-25.2,-.09,24.54),0.0,false)
