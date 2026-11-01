extends RefCounted

## Small tidal gate is scenery only; open water passages are not road cells.
static func build(bridge: Node3D) -> void:
	var helper = preload("res://scripts/map_f_western_waterfront.gd")
	helper.asset(bridge, "res://assets/environment/west_small_tidal_gate/west_small_tidal_gate.tscn", Vector3(-36.4,-0.09,8.0), 0.0, false)
