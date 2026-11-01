extends RefCounted

## Complete inspection equipment pier remains independent of gameplay.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(bridge,"res://assets/environment/south_equipment_pier/south_equipment_pier.tscn",Vector3(19.8,-.09,23.4),0.0,false)
