extends RefCounted

## South flood-control scenery is independent of the playable road graph.
static func build(bridge: Node3D, earth: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "SouthFloodCanal"
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	var candidates := "res://assets/scheme1_candidates/"
	for index in range(7):
		var x: float = -21.6 + float(index) * 7.2
		helper.asset(root, candidates + "S1AL-folded-canal-native.glb", Vector3(x, -0.09, 22.8), PI / 2.0)
	var stone: Material = helper.material(Color("a5afa3"))
	for side in [-1.0, 1.0]:
		var x: float = float(side) * 25.2
		helper.box(root, "SouthCanalClosedEnd_%s" % side, Vector3(x, -0.44, 22.8), Vector3(0.14, 0.70, 3.86), stone)
	for index in range(12):
		var x: float = -23.0 + float(index) * 4.2
		helper.asset(root, candidates + "S1AH-gold-reeds-native.glb", Vector3(x, -0.09, 24.3), float(index) * 0.39)
	helper.asset(root, "res://assets/environment/south_sluice_gantry/south_sluice_gantry.tscn", Vector3(12.0, -0.09, 22.8), PI / 2.0, false)
	helper.asset(root, "res://assets/environment/south_boat_slip/south_boat_slip.tscn", Vector3(22.0, -0.09, 22.8), 0.0, false)
	helper.asset(root, "res://assets/environment/south_stone_watergate/south_stone_watergate.tscn", Vector3(-8.5, -0.09, 22.6), 0.0, false)
	var holes: Array[Rect2] = [Rect2(Vector2(-25.27, 20.87), Vector2(50.54, 3.86))]
	helper.excavate(earth, holes, root)
	preload("res://scripts/scheme1_ak_candidate_water.gd").apply(root)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
	return root
