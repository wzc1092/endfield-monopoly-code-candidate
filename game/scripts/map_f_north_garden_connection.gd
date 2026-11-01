extends RefCounted

## Full garden buildings stand apart from playable properties and roads.
static func build(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "NorthGardenPavilionsConnection"
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	helper.asset(root, "res://assets/environment/north_garden_pavilions/north_garden_pavilions.tscn", Vector3(-15.0, -0.09, -21.3), 0.0, false)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
