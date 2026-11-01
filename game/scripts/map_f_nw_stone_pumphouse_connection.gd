extends RefCounted

## Complete inlet pump house stays separate from road and property systems.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(bridge,"res://assets/environment/nw_stone_pumphouse/nw_stone_pumphouse.tscn",Vector3(-35.0,-.09,-22.6),0.0,false)
