extends RefCounted

# Candidate-only presentation. Board identities/economy and formal scene stay intact.
static func apply(bridge: MapFVisualBridge) -> ShaderMaterial:
	bridge.candidate_region_presentation = true
	for name in ["LandscapeClusters", "GroundAccents", "TerrainEdge", "OriginalRichmanEnvironment"]:
		var old := bridge._base.get_node_or_null(name)
		if old is Node3D: old.hide()
	var hud := bridge._base.get_node_or_null("PrototypeHud")
	if hud: hud.hide()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/scheme1_candidate_ground.gdshader")
	var mask: Dictionary = bridge._base._ground_mask
	material.set_shader_parameter("ground_distance_mask", mask.texture)
	material.set_shader_parameter("mask_world_min", mask.world_min)
	material.set_shader_parameter("mask_world_size", mask.world_size)
	var surfaces := {"soil": "hp_01", "stone": "hp_02", "grass": "hp_03", "earth": "hp_04"}
	for surface: String in surfaces:
		var filename: String = "res://assets/nature_r4/ground/" + str(surfaces[surface])
		material.set_shader_parameter(surface + "_color", load(filename + ".png"))
		material.set_shader_parameter(surface + "_normal", load(filename + "_n.png"))
		material.set_shader_parameter(surface + "_roughness", load(filename + "_r.png"))
	for name in ["ValleyTerrain", "WulingTerrain"]:
		var ground := bridge._base.get_node("Terrain/" + name) as MeshInstance3D
		ground.material_override = material
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return material

static func noncasting_surfaces(node: Node) -> void:
	if node is MeshInstance3D and node.mesh is PlaneMesh:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children(): noncasting_surfaces(child)

static func apply_z_coast(bridge: MapFVisualBridge) -> void:
	# Explicit candidate coast trial; formal map sea/terrain remain unchanged.
	var terrain := bridge._base.get_node("Terrain")
	var east := terrain.get_node("WulingTerrain") as MeshInstance3D
	east.hide()
	for limits in [[0.0,34.7,-25.0,25.0],[34.7,38.75,-25.0,11.35],[34.7,38.75,16.4,25.0]]:
		var patch := MeshInstance3D.new();var box := BoxMesh.new()
		box.size=Vector3(limits[1]-limits[0],.18,limits[3]-limits[2]);patch.mesh=box
		patch.position=Vector3((limits[0]+limits[1])/2,-.18,(limits[2]+limits[3])/2)
		patch.material_override=east.material_override;patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		terrain.add_child(patch)
	var sea := terrain.get_node("SurroundingWater") as MeshInstance3D
	sea.position.y=-.15 # Box half-height .05 => water top -.10.
