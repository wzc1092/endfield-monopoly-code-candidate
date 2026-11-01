extends RefCounted

## Supplemental pass AFTER the existing exact-mesh batcher. Only the observed
## remaining scenery paths are admitted; unknown paths and states fail closed.
const ALLOWLIST_PATH := "res://data/unit-box-r8-observed-paths.json"
const BRIDGE_SCRIPT := "res://scripts/map_f_visual_bridge.gd"
const META := "unit_box_r8_mapping"
const MAX_EXTENT := 8.0
const MIN_INSTANCES := 3
# Native BoxMesh normals/tangents use RG16 octahedral packing. Non-uniform
# size normalization can amplify that quantization. Admit only a measured
# direction error <= 0.0001 (about 0.0058 degrees), including both GLES paths.
const MAX_DIRECTION_ERROR := 0.0001
const GEOMETRY_DEFAULTS := {
	"layers": 1, "cast_shadow": 1, "extra_cull_margin": 0.0,
	"gi_mode": 1, "gi_lightmap_scale": 0, "gi_lightmap_texel_scale": 1.0,
	"ignore_occlusion_culling": false, "lod_bias": 1.0,
	"transparency": 0.0, "sorting_offset": 0.0, "sorting_use_aabb_center": true,
	"visibility_range_begin": 0.0, "visibility_range_end": 0.0,
	"visibility_range_begin_margin": 0.0, "visibility_range_end_margin": 0.0,
	"visibility_range_fade_mode": 0,
}
const MATERIAL_DEFAULTS := {
	"uv1_triplanar": false, "uv2_triplanar": false,
	"grow": false, "billboard_mode": 0, "fixed_size": false,
	"distance_fade_mode": 0, "transparency": 0, "blend_mode": 0,
	"use_particle_trails": false, "use_point_size": false,
	"use_fov_override": false, "use_z_clip_scale": false,
	"heightmap_enabled": false, "proximity_fade_enabled": false,
	"refraction_enabled": false,
	"ao_on_uv2": false, "emission_on_uv2": false,
}
static var _observed_paths: Dictionary = {}
static var _native_directions: Array[Vector3] = []

static func build(scenery: Node3D) -> Dictionary:
	var path_root: Node = scenery
	while path_root != null:
		var script: Script = path_root.get_script() as Script
		if script != null and script.resource_path == BRIDGE_SCRIPT:
			break
		path_root = path_root.get_parent()
	if path_root == null:
		return {"status": "SKIPPED_NO_AUDITED_BRIDGE", "batched_instances": 0, "batches": 0}
	if _observed_paths.is_empty():
		var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(ALLOWLIST_PATH))
		if not decoded is Dictionary or not decoded.get("paths", null) is Array:
			return {"status": "SKIPPED_INVALID_ALLOWLIST", "batched_instances": 0, "batches": 0}
		for path: String in decoded.paths:
			_observed_paths[path] = true
	return _build_observed(scenery, path_root, _observed_paths)

## Explicit seam for the native fixture. Production passes only the frozen list.
static func _build_observed(scenery: Node3D, path_root: Node, observed: Dictionary) -> Dictionary:
	var receipt := {"status": "BUILT", "examined": 0, "eligible": 0, "batched_instances": 0, "batches": 0, "skipped": {}}
	# MultiMesh shares light/probe selection. Do not guess equivalence when
	# local lights or baked/probe lighting can differ between source instances.
	for type_name: String in ["SpotLight3D", "LightmapGI", "VoxelGI", "ReflectionProbe"]:
		if not path_root.find_children("*", type_name, true, false).is_empty():
			receipt.status = "SKIPPED_LOCAL_LIGHT_OR_PROBE"
			receipt.skipped[type_name] = 1
			return receipt
	var omni_lights := path_root.find_children("*", "OmniLight3D", true, false)
	var common_fill: OmniLight3D = null
	if not omni_lights.is_empty():
		# The production scene has ONE static broad fill. With no competing
		# positional lights, a batch wholly inside that same light volume has
		# the same light selection as every original. Unknown lights fail closed.
		if omni_lights.size() != 1 or str(path_root.get_path_to(omni_lights[0])) != "MapFStaticFoundation/WarmFill":
			receipt.status = "SKIPPED_UNAUDITED_LOCAL_LIGHTS"
			return receipt
		common_fill = omni_lights[0] as OmniLight3D
		if common_fill.get_script() != null or common_fill.global_transform.basis != Basis.IDENTITY or not common_fill.is_visible_in_tree() or (common_fill.light_cull_mask & 1) == 0:
			receipt.status = "SKIPPED_UNAUDITED_FILL_STATE"
			return receipt
		receipt["common_fill"] = {"path":"MapFStaticFoundation/WarmFill","range":common_fill.omni_range,"position":str(common_fill.global_position)}
	var buckets: Dictionary = {}
	var material_checks: Dictionary = {}
	var motion_checks: Dictionary = {}
	for raw in scenery.find_children("*", "MeshInstance3D", true, false):
		var original: MeshInstance3D = raw as MeshInstance3D
		if not original.is_visible_in_tree() or not original.mesh is BoxMesh:
			continue
		receipt.examined += 1
		var path: String = str(path_root.get_path_to(original))
		var reason := "unobserved_path" if not observed.has(path) else _eligibility(original, path_root, material_checks, motion_checks)
		if not reason.is_empty():
			receipt.skipped[reason] = int(receipt.skipped.get(reason, 0)) + 1
			continue
		var parent: Node3D = original.get_parent() as Node3D
		var local_bounds: AABB = original.transform * original.get_aabb()
		# Compute the same conservative world bound that the eventual batch uses.
		var world_bounds: AABB = parent.global_transform * local_bounds
		if not _within_limit(world_bounds):
			receipt.skipped["large_bound"] = int(receipt.skipped.get("large_bound", 0)) + 1
			continue
		receipt.eligible += 1
		var centre: Vector3 = world_bounds.get_center()
		var cell := Vector3i(floori(centre.x / MAX_EXTENT), floori(centre.y / MAX_EXTENT), floori(centre.z / MAX_EXTENT))
		var key_parts: Array = [parent.get_instance_id(), original.material_override.get_rid().get_id(), cell]
		for field in GEOMETRY_DEFAULTS:
			key_parts.append(original.get(field))
		var key: String = var_to_bytes(key_parts).hex_encode()
		if not buckets.has(key):
			buckets[key] = []
		var packs: Array = buckets[key]
		var placed := false
		for pack: Dictionary in packs:
			var merged: AABB = pack.bounds.merge(local_bounds)
			if _within_limit(parent.global_transform * merged):
				pack.originals.append(original)
				pack.bounds = merged
				placed = true
				break
		if not placed:
			packs.append({"parent": parent, "bounds": local_bounds, "originals": [original]})
	for packs: Array in buckets.values():
		for pack: Dictionary in packs:
			if pack.originals.size() < MIN_INSTANCES:
				continue
			if common_fill != null and not _inside_common_fill((pack.parent as Node3D).global_transform * pack.bounds, common_fill):
				receipt.skipped["fill_volume_boundary"] = int(receipt.skipped.get("fill_volume_boundary", 0)) + pack.originals.size()
				continue
			_make_batch(pack)
			receipt.batches += 1
			receipt.batched_instances += pack.originals.size()
	receipt["potential_source_submission_reduction"] = receipt.batched_instances - receipt.batches
	receipt["scope"] = "Observed paths only; remaining visible native boxes; same parent/material/default state; every batch world bound <= 8m per axis. Not measured GPU savings."
	return receipt

static func _inside_common_fill(bounds: AABB, light: OmniLight3D) -> bool:
	for corner in range(8):
		if bounds.get_endpoint(corner).distance_to(light.global_position) >= light.omni_range * 0.99:
			return false
	return true

static func _eligibility(original: MeshInstance3D, path_root: Node, material_checks: Dictionary, motion_checks: Dictionary) -> String:
	if original.get_class() != "MeshInstance3D" or original.get_script() != null:
		return "scripted_instance"
	if not original.get_parent() is Node3D or original.get_child_count() != 0 or original.is_set_as_top_level():
		return "special_hierarchy"
	if original.skin != null or original.skeleton not in [NodePath(), NodePath("..")]:
		return "skin_or_skeleton"
	if not original.visibility_parent.is_empty() or original.custom_aabb != AABB() or original.material_overlay != null:
		return "custom_instance_bounds_or_overlay"
	var fields := _fields(original)
	for field in GEOMETRY_DEFAULTS:
		if not fields.has(field) or original.get(field) != GEOMETRY_DEFAULTS[field]:
			return "instance_state:" + str(field)
	var box: BoxMesh = original.mesh as BoxMesh
	if box.get_class() != "BoxMesh" or box.get_script() != null or box.material != null:
		return "scripted_or_material_primitive"
	if box.subdivide_width != 0 or box.subdivide_height != 0 or box.subdivide_depth != 0:
		return "subdivision"
	if box.add_uv2 or box.flip_faces or box.uv2_padding != 2.0 or box.custom_aabb != AABB() or box.lightmap_size_hint != Vector2i.ZERO:
		return "special_primitive_state"
	if not box.size.is_finite() or minf(box.size.x, minf(box.size.y, box.size.z)) <= 0.000001:
		return "nonpositive_or_singular_size"
	if box.get_surface_count() != 1 or original.get_surface_override_material(0) != null:
		return "surface_override"
	# Positive, orthogonal world bases keep axis-aligned box normals/tangents
	# equivalent under both Compatibility normal-matrix branches. Reject shear.
	if not _positive_orthogonal(original.global_transform.basis):
		return "reflected_or_sheared_basis"
	if not _positive_orthogonal((original.get_parent() as Node3D).global_transform.basis):
		return "reflected_or_sheared_parent"
	var motion_key: int = original.get_parent().get_instance_id()
	if not motion_checks.has(motion_key):
		motion_checks[motion_key] = _motion_reason(original.get_parent(), path_root)
	if bool(original.get_meta("scenery_motion", false)) or not str(motion_checks[motion_key]).is_empty():
		return "motion_or_interaction"
	var material: Material = original.material_override
	if material == null or material.get_class() != "StandardMaterial3D" or material.get_script() != null:
		return "non_native_standard_material"
	var material_key: int = material.get_instance_id()
	if not material_checks.has(material_key):
		material_checks[material_key] = _material_reason(material as StandardMaterial3D)
	var material_reason: String = str(material_checks[material_key])
	if not material_reason.is_empty(): return material_reason
	if _normalization_direction_error(original) > MAX_DIRECTION_ERROR:
		return "native_direction_quantization"
	return ""

static func _normalization_direction_error(original: MeshInstance3D) -> float:
	if _native_directions.is_empty():
		var unit := BoxMesh.new()
		var arrays: Array = unit.get_mesh_arrays()
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for index in normals.size():
			var normal := normals[index]
			var tangent := Vector3(tangents[index * 4], tangents[index * 4 + 1], tangents[index * 4 + 2])
			for direction: Vector3 in [normal, tangent, normal.cross(tangent) * tangents[index * 4 + 3]]:
				if not _native_directions.has(direction): _native_directions.append(direction)
	var old_basis := original.global_transform.basis
	var new_basis := old_basis * Basis.from_scale((original.mesh as BoxMesh).size)
	var old_inverse := old_basis.inverse().transposed()
	var new_inverse := new_basis.inverse().transposed()
	var maximum := 0.0
	for direction in _native_directions:
		for old_matrix: Basis in [old_basis, old_inverse]:
			for new_matrix: Basis in [new_basis, new_inverse]:
				maximum = maxf(maximum, (old_matrix * direction).normalized().distance_to((new_matrix * direction).normalized()))
	return maximum

static func _material_reason(material: StandardMaterial3D) -> String:
	var fields := _fields(material)
	for field in MATERIAL_DEFAULTS:
		if not fields.has(field) or material.get(field) != MATERIAL_DEFAULTS[field]:
			return "material_state:" + str(field)
	if not fields.has("next_pass") or material.next_pass != null:
		return "material_next_pass"
	if not fields.has("detail_enabled") or not fields.has("detail_uv_layer"):
		return "missing_detail_fields"
	if material.detail_enabled and material.detail_uv_layer != 0:
		return "material_uv2_detail"
	return ""

static func _motion_reason(node: Node, path_root: Node) -> String:
	var cursor: Node = node
	while cursor != null:
		if cursor is CollisionObject3D or cursor is Skeleton3D or cursor is AnimationMixer or bool(cursor.get_meta("scenery_motion", false)):
			return "motion_or_interaction"
		if cursor is Node3D and not (cursor as Node3D).visibility_parent.is_empty():
			return "visibility_parent"
		for child: Node in cursor.get_children():
			if child is AnimationMixer:
				return "animation_controller"
		var script: Script = cursor.get_script() as Script
		if script != null and cursor != path_root:
			for method: Dictionary in script.get_script_method_list():
				if str(method.name) in ["_process", "_physics_process", "_integrate_forces"]:
					return "per_frame_owner"
			if script.has_source_code() and "create_tween" in script.source_code:
				return "tween_owner"
		if cursor == path_root:
			return ""
		cursor = cursor.get_parent()
	return "missing_scene_boundary"

static func _fields(value: Object) -> Dictionary:
	var fields: Dictionary = {}
	for property: Dictionary in value.get_property_list():
		fields[str(property.name)] = true
	return fields

static func _positive_orthogonal(basis: Basis) -> bool:
	if not basis.is_finite() or basis.determinant() <= 0.000000001:
		return false
	var x := basis.x.normalized()
	var y := basis.y.normalized()
	var z := basis.z.normalized()
	return absf(x.dot(y)) <= 0.00001 and absf(x.dot(z)) <= 0.00001 and absf(y.dot(z)) <= 0.00001

static func _within_limit(bounds: AABB) -> bool:
	return bounds.position.is_finite() and bounds.size.is_finite() and maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z)) <= MAX_EXTENT

static func normalized_transform(original: MeshInstance3D) -> Transform3D:
	var size: Vector3 = (original.mesh as BoxMesh).size
	# Right multiplication scales the box's LOCAL axes, never its translation.
	return original.transform * Transform3D(Basis.from_scale(size), Vector3.ZERO)

static func _make_batch(pack: Dictionary) -> void:
	var originals: Array = pack.originals
	var source: MeshInstance3D = originals[0] as MeshInstance3D
	var parent: Node3D = pack.parent as Node3D
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = unit
	multimesh.instance_count = originals.size()
	var mappings: Array = []
	for index in originals.size():
		var original: MeshInstance3D = originals[index] as MeshInstance3D
		multimesh.set_instance_transform(index, normalized_transform(original))
		mappings.append({
			"path": str(parent.get_path_to(original)), "index": index,
			"local_transform": original.transform, "world_transform": original.global_transform,
			"local_aabb": original.get_aabb(), "size": (original.mesh as BoxMesh).size,
			"mesh_rid": original.mesh.get_rid().get_id(),
			"material_rid": original.material_override.get_rid().get_id(),
		})
	multimesh.custom_aabb = pack.bounds
	var batch := MultiMeshInstance3D.new()
	batch.name = "SceneryUnitBoxR8_%d" % parent.get_child_count()
	batch.multimesh = multimesh
	batch.material_override = source.material_override
	for field in GEOMETRY_DEFAULTS:
		batch.set(field, source.get(field))
	batch.set_meta(META, mappings)
	parent.add_child(batch)
	for raw: MeshInstance3D in originals:
		raw.hide()
