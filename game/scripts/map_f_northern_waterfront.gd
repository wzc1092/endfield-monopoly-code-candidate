extends RefCounted

## North quarry quay, complete wall and stair inlet; presentation only.
static func build(bridge: Node3D, earth: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "NorthernQuarryWaterfront"
	bridge.add_child(root)
	var helper = load("res://scripts/map_f_western_waterfront.gd")
	var concrete: Material = helper.material(Color("9eaaa5"))
	var cap: Material = helper.material(Color("bdc3b6"))
	var dark: Material = helper.material(Color("505d5b"))
	var metal: Material = helper.material(Color("58635f"))
	var wall_spans: Array[Vector2] = []
	# Complete new modules connect the northwest corner to the quarry quay.
	# Preserve the existing stair inlet and its original surrounding segments.
	for index in range(14):
		var west: float = -34.8 + float(index) * 3.75
		wall_spans.append(Vector2(west, west + 3.75))
	wall_spans.append_array([Vector2(17.7, 18.3), Vector2(19.5, 23.3), Vector2(23.3, 27.1), Vector2(27.1, 30.9), Vector2(30.9, 34.7)])
	for limits in wall_spans:
		var length: float = limits.y - limits.x
		var x: float = (limits.x + limits.y) * 0.5
		helper.box(root, "CompleteQuayWall", Vector3(x, 0.21, -24.72), Vector3(length, 0.60, 0.24), concrete)
		helper.box(root, "QuayWallCap", Vector3(x, 0.545, -24.72), Vector3(length, 0.07, 0.32), cap)
		helper.box(root, "MaintenanceStrip", Vector3(x, -0.065, -24.35), Vector3(length, 0.05, 0.48), cap)
	var inlet: Rect2 = Rect2(Vector2(18.3, -25.0), Vector2(1.2, 1.3))
	var holes: Array[Rect2] = [inlet]
	helper.excavate(earth, holes, root)
	root.set_meta("north_inlet_ground_r7_receipt", _cut_native_inlet_ground(earth, inlet))
	helper.box(root, "InletClosedBed", Vector3(18.9, -0.855, -24.35), Vector3(1.2, 0.13, 1.3), dark)
	var water := ShaderMaterial.new()
	water.shader = load("res://shaders/scheme1_ak_candidate_water.gdshader")
	water.set_shader_parameter("surface_mode", true)
	helper.box(root, "InletWater", Vector3(18.9, -0.455, -24.40), Vector3(0.98, 0.03, 1.20), water)
	for step in range(4):
		var top: float = -0.09 - float(step) * 0.17
		var depth: float = top + 0.79
		helper.box(root, "CompleteWaterStair%d" % step, Vector3(18.9, -0.79 + depth * 0.5, -23.82 - float(step) * 0.26), Vector3(0.94, depth, 0.28), cap)
	for side in [-1.0, 1.0]:
		var x: float = 18.9 + float(side) * 0.55
		helper.box(root, "StairRetainingWall", Vector3(x, -0.27, -24.35), Vector3(0.10, 1.04, 1.3), concrete)
		for post in range(3):
			helper.box(root, "StairSafetyPost", Vector3(x, 0.40, -23.85 - float(post) * 0.43), Vector3(0.04, 0.80, 0.04), metal)
		helper.box(root, "StairSafetyRail", Vector3(x, 0.79, -24.28), Vector3(0.05, 0.05, 0.95), metal)
	root.set_meta("ground_r7_receipt", preload("res://scripts/map_f_ground_surface_r7.gd").apply(root))
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)


## The z-coast creates native ground directly under Terrain, outside earth.node.
## Fail closed unless exactly one audited surface covers the complete inlet.
static func _cut_native_inlet_ground(earth: Dictionary, inlet: Rect2) -> Dictionary:
	var receipt := {"status": "NO_MATCH", "matched_sources": 0, "cut_sources": 0,
		"patch_count": 0, "removed_area": 0.0, "expected_removed_area": inlet.get_area(),
		"inlet": [inlet.position.x, inlet.position.y, inlet.size.x, inlet.size.y], "sources": []}
	var excavated := earth.get("node") as Node3D
	if excavated == null or not excavated.get_parent() is Node3D:
		receipt.status = "MISSING_TERRAIN"
		return receipt
	var terrain := excavated.get_parent() as Node3D
	if terrain.name != "Terrain":
		receipt.status = "UNEXPECTED_TERRAIN"
		return receipt
	if terrain.get_node_or_null("R7NorthInletGround") != null:
		receipt.status = "GROUP_ALREADY_EXISTS"
		return receipt
	var matches: Array[MeshInstance3D] = []
	for child in terrain.get_children():
		var source := child as MeshInstance3D
		if source == null or not source.is_visible_in_tree() or not source.mesh is BoxMesh:
			continue
		var material := source.get_active_material(0) as ShaderMaterial
		if material == null or material.shader == null or material.shader.resource_path != "res://shaders/scheme1_candidate_ground.gdshader":
			continue
		var bounds: AABB = source.global_transform * source.get_aabb()
		if absf(bounds.end.y + 0.09) > 0.0001 or absf(bounds.size.y - 0.18) > 0.0001:
			continue
		var rect := Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
		if not rect.intersects(inlet):
			continue
		matches.append(source)
		receipt.sources.append({"path": str(source.get_path()),
			"aabb_position": [bounds.position.x, bounds.position.y, bounds.position.z],
			"aabb_size": [bounds.size.x, bounds.size.y, bounds.size.z],
			"overlap_area": rect.intersection(inlet).get_area()})
	receipt.matched_sources = matches.size()
	if matches.size() != 1:
		receipt.status = "NO_MATCH" if matches.is_empty() else "MULTIPLE_MATCHES"
		return receipt
	var source: MeshInstance3D = matches[0]
	# This native box is unrotated and unscaled; do not replace an arbitrary AABB.
	if not source.global_transform.basis.is_equal_approx(Basis.IDENTITY):
		receipt.status = "UNSUPPORTED_TRANSFORM"
		return receipt
	var bounds: AABB = source.global_transform * source.get_aabb()
	var rect := Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
	if not rect.encloses(inlet):
		receipt.status = "INCOMPLETE_COVERAGE"
		return receipt
	var pieces: Array[Rect2] = preload("res://scripts/scheme1_ak_excavation.gd").cut(rect, inlet)
	var remaining_area := 0.0
	for index in range(pieces.size()):
		var piece: Rect2 = pieces[index]
		if piece.intersects(inlet) or not rect.encloses(piece):
			receipt.status = "INVALID_CUT"
			return receipt
		for previous in range(index):
			if piece.intersects(pieces[previous]):
				receipt.status = "OVERLAPPING_PATCHES"
				return receipt
		remaining_area += piece.get_area()
	if absf(rect.get_area() - remaining_area - inlet.get_area()) > 0.001:
		receipt.status = "AREA_MISMATCH"
		return receipt
	var group := Node3D.new()
	group.name = "R7NorthInletGround"
	terrain.add_child(group)
	group.global_transform = Transform3D.IDENTITY
	var patch_rects: Array = []
	for index in range(pieces.size()):
		var piece: Rect2 = pieces[index]
		var patch := MeshInstance3D.new()
		patch.name = "Patch%d" % index
		var mesh := source.mesh.duplicate() as BoxMesh
		mesh.size = Vector3(piece.size.x, bounds.size.y, piece.size.y)
		patch.mesh = mesh
		patch.position = Vector3(piece.get_center().x, bounds.get_center().y, piece.get_center().y)
		patch.material_override = source.get_active_material(0)
		patch.material_overlay = source.material_overlay
		patch.cast_shadow = source.cast_shadow
		patch.layers = source.layers
		group.add_child(patch)
		patch_rects.append([piece.position.x, piece.position.y, piece.size.x, piece.size.y])
	source.hide()
	receipt.status = "APPLIED"
	receipt.cut_sources = 1
	receipt.patch_count = pieces.size()
	receipt.source_area = rect.get_area()
	receipt.remaining_area = remaining_area
	receipt.removed_area = inlet.get_area()
	receipt.patches = patch_rects
	group.set_meta("north_inlet_ground_r7_receipt", receipt)
	return receipt
