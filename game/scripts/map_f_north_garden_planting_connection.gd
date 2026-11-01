extends RefCounted

## West garden planting and furniture remain separate from roads and ownership.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(bridge,"res://assets/environment/north_garden_planting/north_garden_planting.tscn",Vector3(-21.5,-.09,-21.3),0.0,false)
