extends RefCounted

## Complete external gallery connection; no source-asset cuts or road changes.
static func build(bridge: Node3D) -> void:
	preload("res://scripts/map_f_western_waterfront.gd").asset(
		bridge,"res://assets/environment/east_continuous_gallery/east_continuous_gallery.tscn",
		Vector3(37.0,2.65,-8.0),0.0,false)
