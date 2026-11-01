extends RefCounted

## Moving rubber surface only; the complete machine keeps its authored geometry.
static func create(axis: Vector3, speed: float = 0.24, tint: Color = Color("252d2c")) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/environment/conveyor_motion.gdshader")
	material.set_shader_parameter("longitudinal_axis", axis.normalized())
	material.set_shader_parameter("travel_speed", speed)
	material.set_shader_parameter("rubber_tint", tint)
	return material
