extends RefCounted

## Presentation-only candidate. Unknown names and multi-surface meshes fail closed.
const STONE_SHADER = preload("res://shaders/map_f_ground_surface_r7.gdshader")
const SW_SCRIPT := "res://assets/environment/sw_water_stairs/sw_water_stairs.gd"
const GATE_SCRIPT := "res://assets/environment/north_ceremonial_gate/north_ceremonial_gate.gd"
const AG_SCENES := ["res://assets/scheme1_candidates/S1AG-water-stair-layout.tscn", "res://assets/scheme1_candidates/S1AG-water-stair-layout-r3.tscn"]
const META := "ground_surface_r7_applied"

static func whitelist() -> Dictionary:
	var result := {
		"west": ["AMForestBankWalk", "ANBridgeLanding", "ANCourtyardApproach", "ANCourtyardFloor", "ANConcretePlatformDeck"],
		"north": ["MaintenanceStrip", "QuayWallCap"],
		"sw": [], "gate": ["SouthSmallPavedForecourt"],
		"ag": ["AG_water-deck-west", "AG_water-deck-east", "AG_WaterStairStage_1", "AG_WaterStairStage_2", "AG_WaterStairStage_3"],
	}
	for index in range(5):
		for side in ["-1.0", "1.0"]: result.west.append("OffsetCoping%d_%s" % [index, side])
	for index in range(4): result.north.append("CompleteWaterStair%d" % index)
	for stem in ["WholeNorthRaisedPlatform", "WholeShortUpperApproach", "WholeDescendingStep", "WholeLowerConnectingLanding", "WholeSouthWaterLevelPlatform"]:
		result.sw.append(stem + "WholeThickCapSlab")
	for row in range(4):
		for column in range(10): result.gate.append("PlatformPaving_%d_%d" % [row, column])
	for index in range(3):
		result.gate.append("SouthFullStep_%d" % index)
		result.gate.append("StepNosing_%d" % index)
	for index in range(10): result.gate.append("ForecourtSett_%d" % index)
	for index in range(16):
		result.ag.append("ClosedWaterBank_%d" % index)
		result.ag.append("ClosedRockIslandBank_%d" % index)
	return result

static func _scope(node: Node) -> String:
	var parent: Node = node.get_parent()
	while parent != null:
		var script: Script = parent.get_script() as Script
		if script != null:
			if script.resource_path == SW_SCRIPT: return "sw"
			if script.resource_path == GATE_SCRIPT: return "gate"
		if parent.name == "AM_AN_WesternWaterfront": return "west"
		if parent.name == "NorthernQuarryWaterfront": return "north"
		if parent.scene_file_path in AG_SCENES: return "ag"
		parent = parent.get_parent()
	return ""

static func apply(root: Node3D) -> Dictionary:
	var allowed := whitelist()
	var cache: Dictionary = {}
	var applied: Array[String] = []
	var skipped: Array[String] = []
	var already_applied := 0
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D: meshes.push_front(root)
	for raw in meshes:
		var node := raw as MeshInstance3D
		var scope := _scope(node)
		var authored_name := str(node.get_meta("ground_authored_name", str(node.name)))
		if scope.is_empty() or not (authored_name in allowed[scope]): continue
		if node.has_meta(META):
			already_applied += 1
			continue
		if node.mesh == null or node.mesh.get_surface_count() != 1 or not node.is_visible_in_tree():
			skipped.append(str(root.get_path_to(node)) + ": hidden/missing/multi-surface")
			continue
		var source: Material = node.material_override
		if source == null: source = node.mesh.surface_get_material(0)
		if not source is StandardMaterial3D:
			skipped.append(str(root.get_path_to(node)) + ": unsupported source material")
			continue
		var stone := source as StandardMaterial3D
		# Preserve per-object authored joints; add running bond only to broad floors.
		var grid := 1.0 if authored_name in ["ANCourtyardFloor", "ANConcretePlatformDeck", "AMForestBankWalk", "ANCourtyardApproach", "ANBridgeLanding", "SouthSmallPavedForecourt"] else 0.0
		var wet := 0.55 if scope == "sw" or scope == "ag" or authored_name.begins_with("CompleteWaterStair") else 0.08
		var key := str(stone.get_instance_id()) + ":" + str(grid) + ":" + str(wet)
		if not cache.has(key):
			var material := ShaderMaterial.new()
			material.shader = STONE_SHADER
			if stone.cull_mode == BaseMaterial3D.CULL_DISABLED:
				var double_sided := Shader.new()
				double_sided.code = STONE_SHADER.code.replace("render_mode cull_back;", "render_mode cull_disabled;")
				material.shader = double_sided
			elif stone.cull_mode != BaseMaterial3D.CULL_BACK:
				skipped.append(str(root.get_path_to(node)) + ": unsupported cull mode")
				continue
			material.set_shader_parameter("base_color", stone.albedo_color)
			material.set_shader_parameter("has_source_albedo", stone.albedo_texture != null)
			material.set_shader_parameter("has_source_normal", stone.normal_enabled and stone.normal_texture != null)
			material.set_shader_parameter("source_normal_scale", stone.normal_scale)
			if stone.normal_enabled and stone.normal_texture != null: material.set_shader_parameter("source_normal", stone.normal_texture)
			material.set_shader_parameter("source_uv_scale", Vector2(stone.uv1_scale.x, stone.uv1_scale.y))
			material.set_shader_parameter("source_uv_offset", Vector2(stone.uv1_offset.x, stone.uv1_offset.y))
			if stone.albedo_texture != null: material.set_shader_parameter("source_albedo", stone.albedo_texture)
			material.set_shader_parameter("base_roughness", stone.roughness)
			material.set_shader_parameter("paving_grid", grid)
			material.set_shader_parameter("wetness", wet)
			cache[key] = material
		node.material_override = cache[key]
		node.set_meta(META, true)
		applied.append(str(root.get_path_to(node)))
	return {"applied": applied, "applied_count": applied.size(), "already_applied": already_applied, "skipped": skipped, "new_materials": cache.size(), "geometry_changed": false, "scope": "exact audited ground_authored_name metadata or node.name fallback; unknown names untouched"}
