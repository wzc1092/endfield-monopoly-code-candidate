extends RefCounted

## Cache generated textures while keeping each caller's material independent.
static var _templates: Dictionary = {}
static func lookup(key: String) -> StandardMaterial3D:
	var template := _templates.get(key) as StandardMaterial3D
	return template.duplicate() as StandardMaterial3D if template != null else null
static func remember(key: String, material: StandardMaterial3D) -> void:
	_templates[key] = material.duplicate() as StandardMaterial3D
