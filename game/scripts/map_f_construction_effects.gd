extends RefCounted
## Local, presentation-only construction completion. No gameplay ownership.

static func play(parent: Node3D, at: Vector3, tint: Color) -> Node3D:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var effect: Node3D = Node3D.new()
	effect.name = "ConstructionCompletionEffect"
	effect.position = at
	parent.add_child(effect)
	var copper: Color = Color("b99a58")
	var player_colour: Color = Color(tint.r, tint.g, tint.b, 1.0)
	var ring_colour: Color = copper.lerp(player_colour, 0.24)
	var ring_material: StandardMaterial3D = _material(ring_colour, 0.0, 0.42)
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.47
	ring_mesh.outer_radius = 0.55
	ring_mesh.rings = 40
	ring_mesh.ring_segments = 8
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "LowCopperCompletionRing"
	ring.mesh = ring_mesh
	ring.material_override = ring_material
	ring.position = Vector3(0.0, 0.055, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.add_child(ring)
	var tween: Tween = effect.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring_material, "albedo_color:a", 0.34, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring_material, "albedo_color:a", 0.0, 0.58).set_delay(0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(ring_material, "emission_energy_multiplier", 0.0, 0.58).set_delay(0.28)
	tween.tween_property(ring, "scale", Vector3(1.08, 0.85, 1.08), 0.86).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for index in range(10):
		var angle_value: float = float(index) * TAU / 10.0 + 0.14
		var direction: Vector3 = Vector3(cos(angle_value), 0.0, sin(angle_value))
		var start_radius: float = 0.29 + float(index % 3) * 0.035
		var end_radius: float = 0.43 + float(index % 2) * 0.035
		var stagger: float = float(index % 3) * 0.02
		var colour: Color = copper.lerp(player_colour, 0.40 if index % 3 == 0 else 0.72)
		var material: StandardMaterial3D = _material(colour, 0.0, 0.50)
		var shape: BoxMesh = BoxMesh.new()
		shape.size = Vector3(0.045, 0.052, 0.045)
		var block: MeshInstance3D = MeshInstance3D.new()
		block.name = "CompletionParticleBlock%d" % index
		block.mesh = shape
		block.material_override = material
		block.position = direction * start_radius + Vector3(0.0, 0.055, 0.0)
		block.rotation = Vector3(0.10, angle_value, 0.10)
		block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		effect.add_child(block)
		var finish: Vector3 = direction * end_radius + Vector3(0.0, 0.655, 0.0)
		tween.tween_property(material, "albedo_color:a", 0.70, 0.12).set_delay(stagger).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_property(block, "position", finish, 0.74).set_delay(stagger).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(block, "rotation", Vector3(0.32, angle_value + 0.52, 0.22), 0.74).set_delay(stagger)
		tween.tween_property(block, "scale", Vector3.ONE * 0.68, 0.34).set_delay(0.61 + stagger).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.tween_property(material, "albedo_color:a", 0.0, 0.30).set_delay(0.64 + stagger).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.tween_property(material, "emission_energy_multiplier", 0.0, 0.30).set_delay(0.64 + stagger)
	tween.tween_interval(1.02)
	tween.chain().tween_callback(effect.queue_free)
	return effect

static func _material(colour: Color, alpha: float, glow: float) -> StandardMaterial3D:
	# Every ring/block receives a new resource; no mutable global material cache.
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(colour.r, colour.g, colour.b, alpha)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = Color(colour.r, colour.g, colour.b, 1.0)
	material.emission_energy_multiplier = glow
	material.roughness = 0.65
	material.metallic = 0.0
	return material
