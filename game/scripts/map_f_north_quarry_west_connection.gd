extends RefCounted

## S1P facilities remain independent of the shared shore and playable roads.
static func build(bridge: Node3D) -> void:
	var helper = preload("res://scripts/map_f_western_waterfront.gd")
	helper.asset(bridge, "res://assets/environment/north_quarry_west/north_quarry_west.tscn", Vector3(14.5, -0.09, -22.8), 0.0, false)
