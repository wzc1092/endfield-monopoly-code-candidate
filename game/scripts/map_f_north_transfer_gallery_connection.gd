extends RefCounted

## Closed material transport connects two scenery machines, never road cells.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(
		bridge,
		"res://assets/environment/north_transfer_gallery/north_transfer_gallery.tscn",
		Vector3(30.0,3.025,-21.25),
		0.0,
		false
	)
