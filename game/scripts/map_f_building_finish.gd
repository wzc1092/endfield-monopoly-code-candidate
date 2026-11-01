class_name MapFBuildingFinish
extends RefCounted

## POLISH-01 imported-building-only surface refinement.
## Callers own placement and may invoke apply only on an instantiated building
## subtree. This module never traverses the map, players, rules or GLB files.

const FINISH_SHADER: Shader = preload("res://shaders/map_f_building_finish.gdshader")
const GREEN_NAME := "A9_green"
const GLASS_NAME := "A9_glass"

static var _shared_materials: Dictionary = {}


static func apply(root: Node3D) -> Dictionary:
	var result := {"ok": false, "meshes": 0, "green_surfaces": 0, "glass_surfaces": 0, "skipped_surfaces": 0}
	if root == null:
		result["reason"] = "root_missing"
		return result
	var meshes: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		meshes.append(root as MeshInstance3D)
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D:
			meshes.append(node as MeshInstance3D)
	for mesh in meshes:
		if mesh.mesh == null:
			continue
		result["meshes"] = int(result["meshes"]) + 1
		for surface in range(mesh.mesh.get_surface_count()):
			var source := _surface_material(mesh, surface)
			if source == null:
				result["skipped_surfaces"] = int(result["skipped_surfaces"]) + 1
				continue
			var name := source.resource_name
			if name != GREEN_NAME and name != GLASS_NAME:
				continue
			var replacement := _replacement_for(source, name)
			if replacement == null:
				result["skipped_surfaces"] = int(result["skipped_surfaces"]) + 1
				continue
			mesh.set_surface_override_material(surface, replacement)
			var counter := "green_surfaces" if name == GREEN_NAME else "glass_surfaces"
			result[counter] = int(result[counter]) + 1
	result["ok"] = true
	return result


static func _surface_material(mesh: MeshInstance3D, surface: int) -> Material:
	var override := mesh.get_surface_override_material(surface)
	if override != null:
		return override
	return mesh.mesh.surface_get_material(surface)


static func _replacement_for(source: Material, source_name: String) -> ShaderMaterial:
	var base := Color.WHITE
	if source is BaseMaterial3D:
		base = (source as BaseMaterial3D).albedo_color
	var mode := 0 if source_name == GREEN_NAME else 1
	var key := "%s|%s" % [source_name, base.to_html(true)]
	if _shared_materials.has(key):
		return _shared_materials[key] as ShaderMaterial
	var material := ShaderMaterial.new()
	material.resource_name = "POLISH01_" + source_name
	material.shader = FINISH_SHADER
	material.set_shader_parameter("base_color", base)
	material.set_shader_parameter("finish_mode", mode)
	_shared_materials[key] = material
	return material
