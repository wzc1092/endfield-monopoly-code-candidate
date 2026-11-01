extends RefCounted

## Complete offshore islet stays separate from roads and property rules.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(bridge,"res://assets/environment/south_tree_islet/south_tree_islet.tscn",Vector3(-15,-.09,25.35),0.0,false)
