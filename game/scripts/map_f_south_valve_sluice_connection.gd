extends RefCounted

## Complete valve-controlled sluice is scenery, independent of road rules.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(
		bridge,"res://assets/environment/south_valve_sluice/south_valve_sluice.tscn",
		Vector3(-17.5,-0.09,22.8),PI/2.0,false)
