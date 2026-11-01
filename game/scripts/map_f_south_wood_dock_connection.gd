extends RefCounted

## Complete dock is scenery, independent of roads and property rules.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(bridge,"res://assets/environment/south_wood_dock/south_wood_dock.tscn",Vector3(9.5,-.09,22.8),0.0,false)
