extends RefCounted

## Complete hall replaces the idea of a clipped source facade, not game land.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(bridge,"res://assets/environment/north_white_hall/north_white_hall.tscn",Vector3(-26.5,-.09,-21.3),0.0,false)
