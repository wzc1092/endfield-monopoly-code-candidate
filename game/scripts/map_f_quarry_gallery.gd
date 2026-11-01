extends RefCounted

## Covered quarry transfer gallery, complete independent perimeter structure.
static func build(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "QuarryCoveredTransferGallery"
	root.position = Vector3(27.0, -0.09, -23.0)
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	var steel: Material = helper.material(Color("596365"))
	var roof: Material = helper.material(Color("b0b4ac"))
	var belt: Material = preload("res://scripts/map_f_conveyor_material.gd").create(Vector3.RIGHT, 0.24, Color("323c3b"))
	var clock := preload("res://scripts/map_f_scenery_material_clock.gd").new()
	clock.materials.append(belt as ShaderMaterial)
	root.add_child(clock)
	var safety: Material = helper.material(Color("b69742"))
	var stone: Material = helper.material(Color("8f9690"))
	for station in range(4):
		var x: float = -2.7 + float(station) * 1.8
		for side in [-1.0, 1.0]:
			var z: float = float(side) * 0.46
			helper.box(root, "FullGalleryFoundation", Vector3(x, 0.08, z), Vector3(0.36, 0.16, 0.36), stone)
			helper.box(root, "GallerySteelLeg", Vector3(x, 1.85, z), Vector3(0.11, 3.38, 0.11), steel)
			helper.box(root, "GalleryRoofPost", Vector3(x, 3.86, z), Vector3(0.07, 0.64, 0.07), steel)
		helper.box(root, "GalleryCrossMember", Vector3(x, 3.48, 0.0), Vector3(0.14, 0.12, 1.02), steel)
	helper.box(root, "CompleteGalleryBelt", Vector3(0.0, 3.53, 0.0), Vector3(5.7, 0.10, 0.65), belt)
	helper.box(root, "CompleteGalleryRoof", Vector3(0.0, 4.23, 0.0), Vector3(6.0, 0.10, 1.22), roof)
	for side in [-1.0, 1.0]:
		var z: float = float(side) * 0.46
		helper.box(root, "GalleryLongitudinalBeam", Vector3(0.0, 3.38, z), Vector3(5.8, 0.16, 0.11), steel)
		helper.box(root, "GallerySafetyRail", Vector3(0.0, 3.90, z), Vector3(5.8, 0.04, 0.04), safety)
		for rail in range(9):
			var x: float = -2.8 + float(rail) * 0.7
			helper.box(root, "GallerySafetyPost", Vector3(x, 3.72, z), Vector3(0.035, 0.36, 0.035), safety)
	# Closed roller bodies and bearings remain visible under the covered belt.
	for roller in range(13):
		var x: float = -2.7 + float(roller) * 0.45
		helper.box(root, "GalleryRollerBearing", Vector3(x, 3.43, 0.0), Vector3(0.065, 0.065, 0.75), steel)
	helper.box(root, "TransferDriveMotor", Vector3(2.64, 3.65, 0.0), Vector3(0.35, 0.18, 0.36), steel)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
