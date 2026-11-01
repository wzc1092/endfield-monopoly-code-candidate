extends RefCounted

## The north ceremonial gate remains scenery, independent of playable routes.
static func build(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "NorthCeremonialGateConnection"
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	helper.asset(root, "res://assets/environment/north_ceremonial_gate/north_ceremonial_gate.tscn", Vector3(-3.0, -0.09, -22.0), 0.0, false)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
