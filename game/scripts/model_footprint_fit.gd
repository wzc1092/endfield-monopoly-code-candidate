extends RefCounted


static func fit_xz(bounds: AABB, footprint: Vector2, target: Vector3, yaw: float, margin: float = 0.90) -> Dictionary:
	var b_pos: Vector3 = bounds.position
	var b_size: Vector3 = bounds.size
	if not (is_finite(b_pos.x) and is_finite(b_pos.y) and is_finite(b_pos.z) \
			and is_finite(b_size.x) and is_finite(b_size.y) and is_finite(b_size.z) \
			and b_size.x > 0.0 and b_size.y > 0.0 and b_size.z > 0.0):
		return {ok = false, error = "bounds must be finite with positive size"}
	if not (is_finite(footprint.x) and is_finite(footprint.y) \
			and footprint.x > 0.0 and footprint.y > 0.0):
		return {ok = false, error = "footprint must be finite and positive"}
	if not (is_finite(target.x) and is_finite(target.y) and is_finite(target.z)):
		return {ok = false, error = "target must be finite"}
	if not is_finite(yaw):
		return {ok = false, error = "yaw must be finite"}
	if not (is_finite(margin) and margin > 0.0 and margin <= 1.0):
		return {ok = false, error = "margin must be in (0, 1]"}

	var c: float = cos(yaw)
	var s: float = sin(yaw)
	var ax: float = absf(c)
	var az: float = absf(s)

	var denom_x: float = ax * b_size.x + az * b_size.z
	var denom_z: float = az * b_size.x + ax * b_size.z
	if denom_x <= 0.0 or denom_z <= 0.0:
		return {ok = false, error = "bounds must have positive X/Z size"}

	var scale_x: float = margin * footprint.x / denom_x
	var scale_z: float = margin * footprint.y / denom_z
	var scale: float = minf(scale_x, scale_z)

	var local_center_xz: Vector2 = Vector2(
		b_pos.x + b_size.x * 0.5,
		b_pos.z + b_size.z * 0.5
	)
	# origin.xz = target.xz - scale * R_y(yaw) * local_center_xz, keeping the rotated AABB centered on target.
	var rotated_center_xz: Vector2 = Vector2(
		local_center_xz.x * c + local_center_xz.y * s,
		-local_center_xz.x * s + local_center_xz.y * c
	)

	var basis: Basis = Basis(Vector3.UP, yaw)
	basis = basis.scaled(Vector3(scale, scale, scale))
	var origin: Vector3 = Vector3(
		target.x - scale * rotated_center_xz.x,
		target.y - scale * b_pos.y,
		target.z - scale * rotated_center_xz.y
	)
	var transform: Transform3D = Transform3D(basis, origin)

	var world_bounds: AABB = _transform_aabb(transform, bounds)
	return {ok = true, transform = transform, world_bounds = world_bounds}


static func _transform_aabb(t: Transform3D, a: AABB) -> AABB:
	var b: AABB = AABB(t * a.position, Vector3.ZERO)
	b = b.expand(t * Vector3(a.position.x, a.position.y, a.end.z))
	b = b.expand(t * Vector3(a.position.x, a.end.y, a.position.z))
	b = b.expand(t * Vector3(a.position.x, a.end.y, a.end.z))
	b = b.expand(t * Vector3(a.end.x, a.position.y, a.position.z))
	b = b.expand(t * Vector3(a.end.x, a.position.y, a.end.z))
	b = b.expand(t * Vector3(a.end.x, a.end.y, a.position.z))
	b = b.expand(t * a.end)
	return b


static func self_test() -> Array[String]:
	var failures: Array[String] = []

	var r1: Dictionary = fit_xz(AABB(Vector3(10.0, 2.0, 5.0), Vector3(4.0, 3.0, 2.0)), \
			Vector2(6.0, 8.0), Vector3(100.0, 1.0, 200.0), PI * 0.5, 1.0)
	if not (r1.ok and r1.world_bounds is AABB):
		failures.append("90-degree rotation did not return ok")
	elif r1.world_bounds.size.x > 6.0 + 1e-6 or r1.world_bounds.size.z > 8.0 + 1e-6:
		failures.append("90-degree rotation exceeds footprint")
	elif not is_equal_approx(r1.world_bounds.position.y, 1.0):
		failures.append("90-degree rotation bottom not at target.y")
	else:
		var c1: Vector3 = r1.world_bounds.get_center()
		if not (is_equal_approx(c1.x, 100.0) and is_equal_approx(c1.z, 200.0)):
			failures.append("90-degree rotation center mismatch")

	var r2: Dictionary = fit_xz(AABB(Vector3.ZERO, Vector3(4.0, 2.0, 2.0)), \
			Vector2(10.0, 10.0), Vector3.ZERO, PI * 0.25, 1.0)
	if not (r2.ok and r2.world_bounds is AABB):
		failures.append("45-degree rotation did not return ok")
	elif r2.world_bounds.size.x > 10.0 + 1e-6 or r2.world_bounds.size.z > 10.0 + 1e-6:
		failures.append("45-degree rotation exceeds footprint")

	var r3: Dictionary = fit_xz(AABB(Vector3(-1.0, 0.0, -2.0), Vector3(10.0, 1.0, 4.0)), \
			Vector2(3.0, 20.0), Vector3(5.0, 0.0, 0.0), 0.0, 1.0)
	if not (r3.ok and r3.world_bounds is AABB):
		failures.append("narrow footprint did not return ok")
	elif not is_equal_approx(r3.world_bounds.size.x, 3.0):
		failures.append("narrow footprint x size not scaled to fit")
	elif r3.world_bounds.size.z > 20.0 + 1e-6:
		failures.append("narrow footprint exceeds depth")

	if fit_xz(AABB(Vector3.ZERO, Vector3.ZERO), Vector2(4.0, 4.0), Vector3.ZERO, 0.0, 1.0).ok:
		failures.append("zero-size bounds accepted")

	if fit_xz(AABB(Vector3(NAN, 0.0, 0.0), Vector3(1.0, 1.0, 1.0)), \
			Vector2(4.0, 4.0), Vector3.ZERO, 0.0, 1.0).ok:
		failures.append("NaN bounds accepted")

	return failures
