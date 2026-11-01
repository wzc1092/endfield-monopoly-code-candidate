extends RefCounted

static func build(bridge: Node3D) -> void:
	var helper = preload("res://scripts/map_f_western_waterfront.gd")
	helper.asset(bridge, "res://assets/environment/west_mid_waterworks/west_mid_waterworks.tscn", Vector3(-36.4,-0.09,0), 0.0, false)
	helper.asset(bridge, "res://assets/environment/west_single_pitch_bridge/west_single_pitch_bridge.tscn", Vector3(-36.4,-0.09,0), 0.0, false)
