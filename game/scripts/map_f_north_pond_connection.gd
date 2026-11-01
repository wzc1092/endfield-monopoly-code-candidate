extends RefCounted

## An ornamental pond is scenery; its stone bridge adds no gameplay route.
static func build(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "NorthGardenPondConnection"
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	helper.asset(root, "res://assets/environment/north_garden_pond/north_garden_pond.tscn", Vector3(-10.4, -0.09, -20.8), 0.0, false)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
