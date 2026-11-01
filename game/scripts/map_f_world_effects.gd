extends RefCounted

static func wallet_change(parent: Node3D, at: Vector3, cash_delta: int, deposit_delta: int) -> void:
	if cash_delta == 0 and deposit_delta == 0: return
	var root := Node3D.new()
	root.name = "CommittedWalletChange"
	parent.add_child(root)
	root.global_position = at + Vector3(0, 2.1, 0)
	var rows: Array = []
	if cash_delta != 0: rows.append(["现金", cash_delta])
	if deposit_delta != 0: rows.append(["存款", deposit_delta])
	for index in range(rows.size()):
		var row: Array = rows[index]
		var amount: int = int(row[1])
		var label := Label3D.new()
		label.text = "%s %s%d" % [str(row[0]), "+" if amount > 0 else "", amount]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 40
		label.pixel_size = 0.004
		label.outline_size = 8
		label.outline_modulate = Color("263831")
		label.modulate = Color("f1d782") if amount > 0 else Color("f4b7a0")
		label.position.y = -float(index) * 0.22
		root.add_child(label)
		var fade := root.create_tween()
		fade.tween_interval(0.75)
		fade.tween_property(label, "modulate:a", 0.0, 0.45)
	var rise := root.create_tween()
	rise.tween_property(root, "position:y", root.position.y + 0.4, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	rise.tween_callback(root.queue_free)

## Short-lived presentation effects; never mutate match, cell or actor state.
static func divine_arrival(parent: Node3D, at: Vector3, colour: Color) -> void:
	var root := Node3D.new()
	root.name = "DivineArrivalLight"
	parent.add_child(root)
	root.global_position = at
	for index in range(3):
		var node := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.48 + index * 0.08
		ring.outer_radius = ring.inner_radius + 0.045
		ring.rings = 32
		ring.ring_segments = 6
		node.mesh = ring
		node.position.y = 0.16 + index * 0.012
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var surface := StandardMaterial3D.new()
		surface.albedo_color = Color(colour, 0.68)
		surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		node.material_override = surface
		root.add_child(node)
		var wave := root.create_tween().set_parallel(true)
		wave.tween_property(node, "scale", Vector3(1.55, 1.0, 1.55), 1.35 + index * 0.2).set_trans(Tween.TRANS_SINE)
		wave.tween_property(surface, "albedo_color:a", 0.0, 1.35 + index * 0.2)
	var lifetime := root.create_tween()
	lifetime.tween_interval(2.0)
	lifetime.tween_callback(root.queue_free)

static func divine_departure(parent: Node3D, at: Vector3, colour: Color) -> void:
	var root := Node3D.new()
	root.name = "DivineDepartureLight"
	parent.add_child(root)
	root.global_position = at
	for index in range(2):
		var node := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.56 + float(index) * 0.09
		ring.outer_radius = ring.inner_radius + 0.035
		ring.rings = 32
		ring.ring_segments = 6
		node.mesh = ring
		node.position.y = 0.17 + float(index) * 0.015
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var surface := StandardMaterial3D.new()
		surface.albedo_color = Color(colour, 0.62)
		surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		node.material_override = surface
		root.add_child(node)
		var wave := root.create_tween().set_parallel(true)
		wave.tween_property(node, "scale", Vector3(0.22, 1.0, 0.22), 0.7).set_trans(Tween.TRANS_SINE)
		wave.tween_property(surface, "albedo_color:a", 0.0, 0.7)
	for index in range(8):
		var mote := MeshInstance3D.new()
		var shape := SphereMesh.new()
		shape.radius = 0.025
		shape.height = 0.05
		shape.radial_segments = 8
		shape.rings = 4
		mote.mesh = shape
		var angle: float = TAU * float(index) / 8.0
		mote.position = Vector3(cos(angle) * 0.42, 0.18, sin(angle) * 0.42)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var surface := StandardMaterial3D.new()
		surface.albedo_color = Color(colour, 0.7)
		surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mote.material_override = surface
		root.add_child(mote)
		var drift := root.create_tween().set_parallel(true)
		drift.tween_property(mote, "position", Vector3(mote.position.x * 0.3, 0.65, mote.position.z * 0.3), 0.8)
		drift.tween_property(surface, "albedo_color:a", 0.0, 0.8)
	var lifetime := root.create_tween()
	lifetime.tween_interval(0.9)
	lifetime.tween_callback(root.queue_free)
