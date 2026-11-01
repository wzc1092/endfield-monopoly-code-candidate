extends RefCounted

## Independent mid-level plant, connected to the existing northern feed.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(
		bridge,
		"res://assets/environment/east_mid_transfer/east_mid_transfer.tscn",
		Vector3(37.0,-0.09,-16.7),
		0.0,
		false
	)
