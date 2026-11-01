extends RefCounted

## Complete authored quay between the western courtyard and southern canal.
## This scenery does not introduce road cells or property ownership.
static func build(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "SouthwestQuayConnection"
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	helper.asset(root, "res://assets/environment/southwest_quay/southwest_quay.tscn", Vector3(-27.7, -0.09, 24.1), 0.0, false)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
