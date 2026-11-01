extends RefCounted

## North-east quay pad and complete parapet/berthing hardware, scenery only.
static func build(bridge: Node3D, earth: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "NortheastQuayPad"
	root.position = Vector3(37.9, -0.09, -18.1)
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	var concrete: Material = helper.material(Color("a1aea7"))
	var stone: Material = helper.material(Color("bcc2b3"))
	var metal: Material = helper.material(Color("4b5857"))
	var holes: Array[Rect2] = [Rect2(Vector2(37.05, -19.35), Vector2(1.70, 2.50))]
	helper.excavate(earth, holes, root)
	helper.box(root, "CompleteQuayInletBed", Vector3(0.0, -0.765, 0.0), Vector3(1.70, 0.13, 2.50), concrete)
	var water := ShaderMaterial.new()
	water.shader = load("res://shaders/scheme1_ak_candidate_water.gdshader")
	water.set_shader_parameter("surface_mode", true)
	helper.box(root, "QuayInletWater", Vector3(0.0, -0.365, 0.0), Vector3(1.68, 0.03, 2.48), water)
	for x in [-0.49, 0.49]:
		for z in [-0.85, 0.85]:
			helper.box(root, "CompleteQuaySupportPier", Vector3(float(x), -0.35, float(z)), Vector3(0.22, 0.70, 0.22), concrete)
	helper.box(root, "CompleteQuayPadBearing", Vector3(0.0, 0.12, 0.0), Vector3(1.30, 0.24, 2.2), concrete)
	helper.box(root, "QuayPadCap", Vector3(0.0, 0.275, 0.0), Vector3(1.38, 0.07, 2.2), stone)
	helper.box(root, "EasternLowParapet", Vector3(0.59, 0.51, 0.0), Vector3(0.12, 0.40, 2.2), concrete)
	for z in [-0.99, 0.99]:
		helper.box(root, "QuayEndParapet", Vector3(0.17, 0.51, float(z)), Vector3(0.74, 0.40, 0.12), concrete)
	for z in [-0.65, 0.65]:
		helper.box(root, "CompleteMooringPostFoot", Vector3(0.31, 0.33, float(z)), Vector3(0.18, 0.04, 0.18), metal)
		helper.box(root, "MooringPost", Vector3(0.31, 0.45, float(z)), Vector3(0.07, 0.24, 0.07), metal)
		helper.box(root, "MooringPostCrossbar", Vector3(0.31, 0.56, float(z)), Vector3(0.21, 0.045, 0.07), metal)
	helper.box(root, "WestLandingStep", Vector3(-0.49, 0.085, 0.0), Vector3(0.32, 0.17, 0.8), stone)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
