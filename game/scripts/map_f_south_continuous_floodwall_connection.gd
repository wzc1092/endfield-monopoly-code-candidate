extends RefCounted

## Complete outer wall is scenery; existing passages stay independent.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(bridge,"res://assets/environment/south_continuous_floodwall/south_continuous_floodwall.tscn",Vector3(0,-.09,24.54),0.0,false)
