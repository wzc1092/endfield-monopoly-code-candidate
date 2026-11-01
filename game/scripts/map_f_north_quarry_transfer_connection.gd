extends RefCounted

## Complete quarry machinery in front of the retained rock objects.
static func build(bridge: Node3D) -> void:
	var helper = preload("res://scripts/map_f_western_waterfront.gd")
	var apron := Node3D.new()
	apron.name = "NorthQuarryTransferApron"
	apron.position = Vector3(27.0, -0.09, -21.25)
	bridge.add_child(apron)
	helper.box(apron, "CompleteCompactedServiceGround", Vector3(0,0.025,0), Vector3(6.0,0.05,0.70), helper.material(Color("8d8064")))
	preload("res://scripts/map_f_western_waterfront.gd").asset(
		bridge,
		"res://assets/environment/north_quarry_transfer/north_quarry_transfer.tscn",
		Vector3(27.0, -0.09, -21.25),
		0.0,
		false
	)
