extends RefCounted

## Candidate C: exact original ArrayMesh/shadow references, no source rebuild.
## Preparation is read-only; build requires that explicit frozen A-stage result.
const Guards = preload("res://scripts/map_f_unit_box_batches_r8.gd")
const Merger = preload("res://scripts/map_f_static_mesh_merge_r8.gd")
const ALLOWLIST_PATH := "res://data/compressed-reference-r8-observed-paths.json"
const ALLOWLIST_SHA := "97cd0226ff5bd0ead8d5f11f99fa749cb93ceb7805fb9b01e7682a81d1669e37"
const BRIDGE_SCRIPT := "res://scripts/map_f_visual_bridge.gd"
const META := "compressed_reference_r8c_owner"
const OWNER := "r8c-original-compressed-reference-v1"
const MAIN_FORMAT := 0x820001017
const SHADOW_FORMAT := 0x820001001
const COMMIT := "ed1daf0bf"
const LIMIT := 0.0001
const READBACK_LIMIT := 0.0000001
const MIN_INSTANCES := 3
const MAX_RESOURCE_BYTES := 16777216
const INSTANCE_EXCLUDED := ["name", "unique_name_in_owner", "owner", "scene_file_path", "editor_description", "mesh", "transform", "basis", "position", "rotation", "rotation_degrees", "quaternion", "scale", "global_transform", "global_basis", "global_position", "global_rotation", "global_rotation_degrees", "global_scale"]
const RESOURCE_EXCLUDED := ["resource_local_to_scene", "resource_name", "resource_path", "resource_scene_unique_id"]
const MESH_EXCLUDED := ["resource_local_to_scene", "resource_name", "resource_path", "resource_scene_unique_id", "script", "shadow_mesh", "_surfaces"]
const DESCRIPTOR_FIELDS := ["primitive", "format", "vertex_data", "vertex_count", "aabb", "uv_scale", "attribute_data", "index_data", "index_count"]

static func prepare_baseline(root: Node) -> Dictionary:
	var started := Time.get_ticks_usec()
	var public := {"schema": OWNER, "status": "REJECTED", "root_id": str(root.get_instance_id()) if root != null else "0", "allowlist_sha256": ALLOWLIST_SHA, "observed": 0, "accepted": 0, "skipped": {}, "seal": "", "elapsed_ms": 0.0}
	var result := {"public": public, "entries": {}}
	if root == null or not root.is_inside_tree() or not _engine_ok():
		public.reason = "unaudited_root_engine_or_renderer"
		return result
	if not _owned_batches(root).is_empty():
		public.reason = "C_batches_exist_baseline_must_precede_C"
		return result
	var observed := _load_observed()
	if observed.is_empty():
		public.reason = "frozen_allowlist_unavailable_or_changed"
		return result
	var lighting: Dictionary = Merger._lighting(root)
	if not str(lighting.reason).is_empty():
		public.reason = str(lighting.reason)
		return result
	var context := _context()
	for path: String in observed:
		public.observed += 1
		var source := root.get_node_or_null(NodePath(path)) as MeshInstance3D
		if source == null or not source.is_visible_in_tree():
			_count(public.skipped, "missing_or_invisible_original")
			continue
		var record := _read_source(source, root, observed[path], context)
		if not str(record.reason).is_empty():
			_count(public.skipped, str(record.reason))
			continue
		var world_bounds: AABB = source.global_transform * source.get_aabb()
		if not Merger._within_limit(world_bounds) or not Guards._inside_common_fill(world_bounds, lighting.light):
			_count(public.skipped, "individual_world_bound_or_fill")
			continue
		result.entries[path] = {"path": path, "allow_bytes": _allow_bytes(observed[path]), "stable_main": record.main.stable_bytes, "stable_shadow": record.shadow.stable_bytes, "stable_render": record.stable_render, "stable_material": record.stable_material, "identity_bytes": record.identity_bytes, "visible": source.visible}
		public.accepted += 1
	public.status = "PREPARED"
	public.seal = _baseline_seal(result.entries)
	public.elapsed_ms = (Time.get_ticks_usec() - started) / 1000.0
	public.source_policy = "Current A-stage content only. Historical payload SHA is provenance, not cross-process identity. No scene changes."
	return result

static func build(scenery: Node3D, baseline: Dictionary) -> Dictionary:
	var root: Node = scenery
	while root != null:
		var script := root.get_script() as Script
		if script != null and script.resource_path == BRIDGE_SCRIPT: break
		root = root.get_parent()
	if root == null: return _rejected("missing_real_bridge")
	return _build_observed(scenery, root, _load_observed(), baseline)

## Explicit isolated-fixture seam. Production build above always finds the real
## bridge and loads the frozen allowlist itself. This seam never prepares data.
static func _build_observed(scenery: Node3D, root: Node, observed: Dictionary, baseline: Dictionary) -> Dictionary:
	var started := Time.get_ticks_usec()
	var receipt := {"status": "BUILT", "examined": 0, "eligible": 0, "instances": 0, "batches": 0, "skipped": {}, "rejected_batches": [], "elapsed_ms": 0.0}
	if scenery == null or root == null or scenery == root or not root.is_ancestor_of(scenery) or Merger._protected_path(str(root.get_path_to(scenery)), false): return _rejected("unsafe_scenery_scope")
	if not _engine_ok(): return _rejected("unaudited_engine_or_renderer")
	var baseline_reason := _baseline_reason(root, baseline)
	if not baseline_reason.is_empty(): return _rejected(baseline_reason)
	if observed.is_empty(): return _rejected("missing_frozen_allowlist")
	var lighting: Dictionary = Merger._lighting(root)
	if not str(lighting.reason).is_empty(): return _rejected(str(lighting.reason))
	var context := _context()
	var covered := _covered_paths(root)
	var groups: Dictionary = {}
	for raw in scenery.find_children("*", "MeshInstance3D", true, false):
		var source := raw as MeshInstance3D
		if not source.is_visible_in_tree(): continue
		receipt.examined += 1
		var path := str(root.get_path_to(source))
		if covered.has(path):
			_count(receipt.skipped, "already_covered")
			continue
		if not observed.has(path) or not baseline.entries.has(path):
			_count(receipt.skipped, "not_in_frozen_A_baseline")
			continue
		var record := _read_source(source, root, observed[path], context)
		if not str(record.reason).is_empty():
			_count(receipt.skipped, str(record.reason))
			continue
		var reason := _baseline_item_reason(record, observed[path], baseline.entries[path])
		if not reason.is_empty():
			_count(receipt.skipped, reason)
			continue
		receipt.eligible += 1
		var key := _hash(var_to_bytes([record.parent.get_instance_id(), record.material.get_instance_id(), _hash(record.main.bytes), _hash(record.shadow.bytes), _hash(record.render), _hash(record.material_bytes)]))
		if not groups.has(key): groups[key] = []
		var packs: Array = groups[key]
		var local_bounds: AABB = source.transform * source.get_aabb()
		var placed := false
		for pack: Dictionary in packs:
			var first: Dictionary = pack.records[0]
			if not _same_group_bytes(record, first): continue
			var merged: AABB = pack.bounds.merge(local_bounds)
			var world_bounds: AABB = record.parent.global_transform * merged
			if not Merger._within_limit(world_bounds) or not Guards._inside_common_fill(world_bounds, lighting.light): continue
			pack.records.append(record)
			pack.bounds = merged
			placed = true
			break
		if not placed:
			var world_bounds: AABB = record.parent.global_transform * local_bounds
			if Merger._within_limit(world_bounds) and Guards._inside_common_fill(world_bounds, lighting.light): packs.append({"parent": record.parent, "bounds": local_bounds, "records": [record]})
			else: _count(receipt.skipped, "individual_world_bound_or_fill")
	for packs: Array in groups.values():
		for pack: Dictionary in packs:
			if pack.records.size() < MIN_INSTANCES:
				_count(receipt.skipped, "fewer_than_three", pack.records.size())
				continue
			var built := _make_batch(pack, root, scenery, baseline)
			if not bool(built.accepted):
				receipt.rejected_batches.append(built)
				_count(receipt.skipped, "native_group_validation_rejected", pack.records.size())
				continue
			receipt.batches += 1
			receipt.instances += pack.records.size()
	receipt.elapsed_ms = (Time.get_ticks_usec() - started) / 1000.0
	receipt["potential_source_submission_reduction"] = receipt.instances - receipt.batches
	receipt["performance_scope"] = "No measured frame/draw benefit inferred. Controller must run complete-scene A/B/A."
	return receipt

static func _read_source(source: MeshInstance3D, root: Node, entry: Dictionary, context: Dictionary, original_visibility: Variant = null) -> Dictionary:
	var record := {"reason": "", "source": source}
	var reason: String = Merger._instance_reason(source, root, context.material_checks, context.motion_checks)
	if not reason.is_empty():
		record.reason = reason
		return record
	var path := str(root.get_path_to(source))
	var mesh := source.mesh as ArrayMesh
	var material := source.get_active_material(0) as StandardMaterial3D
	if path != str(entry.get("path", "")) or mesh == null or mesh.get_class() != str(entry.get("mesh_class", "")) or mesh.resource_path != str(entry.get("mesh_resource", "")) or mesh.shadow_mesh == null or mesh.shadow_mesh.resource_path != str(entry.get("shadow_resource", "")) or material.resource_path != str(entry.get("material_resource", "")) or str(root.get_path_to(source.get_parent())) != str(entry.get("parent", "")):
		record.reason = "observed_source_identity_changed"
		return record
	var main := _read_mesh(mesh, false, entry, context)
	if not str(main.reason).is_empty():
		record.reason = "main:" + str(main.reason)
		return record
	var shadow := _read_mesh(mesh.shadow_mesh, true, entry, context, bool(main.main_control_passed))
	if not str(shadow.reason).is_empty():
		record.reason = "shadow:" + str(shadow.reason)
		return record
	var render := _storage(source, INSTANCE_EXCLUDED, false, context, original_visibility)
	var stable_render := _storage(source, INSTANCE_EXCLUDED, true, context, original_visibility)
	var material_key: int = material.get_instance_id()
	if not context.materials.has(material_key):
		context.materials[material_key] = {"raw": _storage(material, RESOURCE_EXCLUDED, false, context), "stable": _storage(material, RESOURCE_EXCLUDED, true, context)}
	var material_state: Dictionary = context.materials[material_key]
	if not render.ok or not stable_render.ok or not material_state.raw.ok or not material_state.stable.ok:
		record.reason = "unknown_instance_or_material_value"
		return record
	var parent := source.get_parent() as Node3D
	record.merge({"path": path, "parent": parent, "mesh": mesh, "shadow_mesh": mesh.shadow_mesh, "material": material, "main": main, "shadow": shadow, "render": var_to_bytes(render.value), "stable_render": var_to_bytes(stable_render.value), "material_bytes": var_to_bytes(material_state.raw.value), "stable_material": var_to_bytes(material_state.stable.value), "visible": source.visible if original_visibility == null else bool(original_visibility), "local": source.transform, "world": source.global_transform, "bounds": source.get_aabb(), "allow_entry": entry})
	record["identity_bytes"] = var_to_bytes([source.get_instance_id(), parent.get_instance_id(), mesh.get_instance_id(), mesh.shadow_mesh.get_instance_id(), material.get_instance_id(), source.transform, source.global_transform, source.get_aabb(), mesh.get_aabb(), mesh.shadow_mesh.get_aabb()])
	return record

static func _read_mesh(mesh: ArrayMesh, shadow: bool, entry: Dictionary, context: Dictionary, main_control: bool = false) -> Dictionary:
	var result := {"reason": "", "bytes": PackedByteArray(), "stable_bytes": PackedByteArray(), "arrays": [], "native_arrays": [], "main_control_passed": false, "metrics": {}}
	if shadow and not main_control:
		result.reason = "missing_independent_main_control"
		return result
	var key: int = mesh.get_instance_id()
	if context.meshes.has(key):
		var cached: Dictionary = context.meshes[key]
		if int(cached.get("format", 0)) != int(entry.get("shadow_format" if shadow else "main_format", 0)) or int(cached.get("vertices", 0)) != int(entry.get("shadow_vertices" if shadow else "main_vertices", -1)) or int(cached.get("indices", 0)) != int(entry.get("shadow_indices" if shadow else "main_indices", -1)):
			result.reason = "observed_format_or_count_changed"
			return result
		return cached
	if mesh.get_class() != "ArrayMesh" or mesh.get_script() != null or mesh.get_surface_count() != 1 or mesh.get_blend_shape_count() != 0 or mesh.custom_aabb != AABB() or mesh.lightmap_size_hint != Vector2i.ZERO or RenderingServer.mesh_get_custom_aabb(mesh.get_rid()) != AABB() or (shadow and mesh.shadow_mesh != null):
		result.reason = "unsupported_mesh_state"
		return result
	var descriptor: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
	var format: int = SHADOW_FORMAT if shadow else MAIN_FORMAT
	var count: int = int(descriptor.get("vertex_count", 0))
	var index_count: int = int(descriptor.get("index_count", 0))
	if not descriptor.has_all(["primitive", "format", "vertex_data", "vertex_count", "aabb", "uv_scale", "index_data", "index_count"]) or typeof(descriptor.get("format")) != TYPE_INT or int(descriptor.format) != format or int(entry.get("shadow_format" if shadow else "main_format", 0)) != format or int(descriptor.primitive) != Mesh.PRIMITIVE_TRIANGLES or typeof(descriptor.get("vertex_count")) != TYPE_INT or typeof(descriptor.get("index_count")) != TYPE_INT or count <= 0 or index_count <= 0 or index_count % 3 != 0 or count != int(entry.get("shadow_vertices" if shadow else "main_vertices", -1)) or index_count != int(entry.get("shadow_indices" if shadow else "main_indices", -1)):
		result.reason = "unknown_descriptor_or_observed_format_count_changed"
		return result
	for field in descriptor:
		if not str(field) in DESCRIPTOR_FIELDS:
			result.reason = "unknown_or_unsupported_descriptor_field:" + str(field)
			return result
	var state := _storage(mesh, MESH_EXCLUDED, false, context)
	var stable_state := _storage(mesh, MESH_EXCLUDED, true, context)
	var raw := _freeze(descriptor, false, context)
	var stable_raw := _freeze(descriptor, true, context)
	var material := _resource_identity(mesh.surface_get_material(0), false, context, true)
	var stable_material := _resource_identity(mesh.surface_get_material(0), true, context, true)
	if not state.ok or not stable_state.ok or not raw.ok or not stable_raw.ok or not material.ok or not stable_material.ok:
		result.reason = "unknown_mesh_or_surface_resource_value"
		return result
	result.bytes = var_to_bytes([mesh.get_class(), state.value, [[raw.value, material.value]]])
	result.stable_bytes = var_to_bytes([mesh.get_class(), stable_state.value, [[stable_raw.value, stable_material.value]]])
	if result.bytes.size() > MAX_RESOURCE_BYTES:
		result.reason = "resource_payload_budget"
		return result
	result.native_arrays = mesh.surface_get_arrays(0)
	result.arrays = result.native_arrays.duplicate()
	var arrays: Array = result.arrays
	if arrays.size() != Mesh.ARRAY_MAX or not arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
		result.reason = "unknown_native_array_layout"
		return result
	var decoded := _decode_positions(descriptor, shadow)
	if not str(decoded.reason).is_empty():
		result.reason = str(decoded.reason)
		return result
	result.metrics = decoded.metrics
	var raw_indices := _verify_indices(descriptor, arrays[Mesh.ARRAY_INDEX])
	if not str(raw_indices.reason).is_empty():
		result.reason = str(raw_indices.reason)
		return result
	result.metrics["index_control"] = raw_indices
	if shadow:
		if arrays[Mesh.ARRAY_VERTEX] != null:
			result.reason = "shadow_expected_known_native_vertex_nil"
			return result
		for channel in Mesh.ARRAY_MAX:
			if channel != Mesh.ARRAY_INDEX and arrays[channel] != null:
				result.reason = "unknown_shadow_channel"
				return result
		result.metrics["native_api_vertex_available"] = false
		result.metrics["original_native_channel_types"] = _array_types(arrays)
		result.arrays[Mesh.ARRAY_VERTEX] = decoded.vertices
	else:
		if not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array or not arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array or not arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array or not arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array or arrays[Mesh.ARRAY_VERTEX].size() != count or arrays[Mesh.ARRAY_NORMAL].size() != count or arrays[Mesh.ARRAY_TANGENT].size() != count * 4 or arrays[Mesh.ARRAY_TEX_UV].size() != count:
			result.reason = "missing_native_main_channels"
			return result
		for channel in Mesh.ARRAY_MAX:
			if channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]: continue
			if arrays[channel] != null:
				result.reason = "unknown_main_channel"
				return result
		var maximum := 0.0
		var orthogonality := 0.0
		for i in count:
			var point: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
			var normal: Vector3 = arrays[Mesh.ARRAY_NORMAL][i]
			var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][i]
			var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			var tangent := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
			var w: float = tangents[i * 4 + 3]
			if not point.is_finite() or not normal.is_finite() or not tangent.is_finite() or not uv.is_finite() or normal.length_squared() < 0.5 or tangent.length_squared() < 0.5 or not is_finite(w) or absf(absf(w) - 1.0) > 0.000001:
				result.reason = "nonfinite_or_invalid_native_main_frame"
				return result
			maximum = maxf(maximum, point.distance_to(decoded.vertices[i]))
			orthogonality = maxf(orthogonality, absf(normal.normalized().dot(tangent.normalized())))
		if maximum > READBACK_LIMIT:
			result.reason = "independent_main_position_control_exceeded"
			return result
		result.main_control_passed = true
		result.metrics["native_api_vertex_available"] = true
		result.metrics["main_control_max_error"] = maximum
		result.metrics["source_tangent_orthogonality_error"] = orthogonality
		result.metrics["main_native_arrays_retained"] = var_to_bytes(result.arrays) == var_to_bytes(result.native_arrays)
	result["format"] = format
	result["vertices"] = count
	result["indices"] = index_count
	context.meshes[key] = result
	return result

static func _decode_positions(descriptor: Dictionary, shadow: bool) -> Dictionary:
	var result := {"reason": "", "vertices": PackedVector3Array(), "metrics": {"method": "read_only_native_buffer_decode", "commit": COMMIT, "limit": READBACK_LIMIT, "max_outside_aabb": 0.0}}
	if typeof(descriptor.get("aabb")) != TYPE_AABB or not descriptor.get("vertex_data") is PackedByteArray:
		result.reason = "invalid_native_aabb_or_vertex_data"
		return result
	var count: int = int(descriptor.vertex_count)
	var format: int = int(descriptor.format)
	var data: PackedByteArray = descriptor.vertex_data
	var stride: int = RenderingServer.mesh_surface_get_format_vertex_stride(format, count)
	var offset: int = RenderingServer.mesh_surface_get_format_offset(format, count, Mesh.ARRAY_VERTEX)
	var expected_bytes := count * (8 if shadow else 12)
	result.metrics.merge({"stride": stride, "offset": offset, "vertex_count": count, "buffer_bytes": data.size(), "expected_buffer_bytes": expected_bytes})
	if count <= 0 or stride != 8 or offset != 0 or data.size() != expected_bytes or data.size() > MAX_RESOURCE_BYTES:
		result.reason = "unverified_vertex_stride_offset_or_buffer_length"
		return result
	var bounds: AABB = descriptor.aabb
	if not bounds.position.is_finite() or not bounds.size.is_finite() or minf(bounds.size.x, minf(bounds.size.y, bounds.size.z)) < 0.0:
		result.reason = "nonfinite_or_negative_native_aabb"
		return result
	var vertices := PackedVector3Array()
	vertices.resize(count)
	for i in count:
		var at := i * stride + offset
		var normalized := Vector3(float(data.decode_u16(at)) / 65535.0, float(data.decode_u16(at + 2)) / 65535.0, float(data.decode_u16(at + 4)) / 65535.0)
		var point := normalized * bounds.size + bounds.position
		var outside := _outside(bounds, point)
		if not point.is_finite() or outside > READBACK_LIMIT:
			result.reason = "decoded_position_nonfinite_or_outside_native_aabb"
			return result
		result.metrics.max_outside_aabb = maxf(result.metrics.max_outside_aabb, outside)
		vertices[i] = point
	result.vertices = vertices
	return result

static func _verify_indices(descriptor: Dictionary, indices: PackedInt32Array) -> Dictionary:
	var count: int = int(descriptor.vertex_count)
	var expected: int = int(descriptor.index_count)
	# Same-commit RenderingServer::_get_array_from_surface, ARRAY_INDEX:
	# p_vertex_len <= (1 << 16) && > 0 uses uint16, otherwise int32.
	var width := 2 if count > 0 and count <= 65536 else 4
	var result := {"reason": "", "native_indices": indices.size(), "raw_width": width, "encoding": "little_endian", "triangle_order_preserved": true}
	if not descriptor.get("index_data") is PackedByteArray:
		result.reason = "missing_native_index_bytes"
		return result
	var bytes: PackedByteArray = descriptor.index_data
	if expected <= 0 or indices.size() != expected or bytes.size() != expected * width:
		result.reason = "native_index_count_or_byte_width_changed"
		return result
	for i in indices.size():
		var decoded: int = bytes.decode_u16(i * width) if width == 2 else bytes.decode_s32(i * width)
		if indices[i] < 0 or indices[i] >= count or decoded != indices[i]:
			result.reason = "native_index_out_of_range_or_differs_from_raw_bytes"
			return result
	return result

static func _storage(value: Object, excluded: Array, stable: bool, context: Dictionary, visible_override: Variant = null) -> Dictionary:
	var names: Array = []
	for property: Dictionary in value.get_property_list():
		var field := str(property.name)
		if (int(property.usage) & PROPERTY_USAGE_STORAGE) != 0 and not field in excluded: names.append(field)
	names.sort()
	var values: Array = []
	for field: String in names:
		var original: Variant = visible_override if field == "visible" and visible_override != null else value.get(field)
		var frozen: Dictionary
		if value is GeometryInstance3D and field == "material_override":
			frozen = _resource_identity(original, stable, context, true)
		else:
			frozen = _freeze(original, stable, context)
		if not frozen.ok: return {"ok": false, "value": []}
		values.append([field, frozen.value])
	return {"ok": true, "value": values}

static func _freeze(value: Variant, stable: bool, context: Dictionary) -> Dictionary:
	if value is Dictionary:
		var keys: Array = value.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return var_to_bytes(a).hex_encode() < var_to_bytes(b).hex_encode())
		var pairs: Array = []
		for key in keys:
			var k := _freeze(key, stable, context)
			var v := _freeze(value[key], stable, context)
			if not k.ok or not v.ok: return {"ok": false}
			pairs.append([k.value, v.value])
		return {"ok": true, "value": ["dictionary", pairs]}
	if value is Array:
		var rows: Array = []
		for element in value:
			var frozen := _freeze(element, stable, context)
			if not frozen.ok: return {"ok": false}
			rows.append(frozen.value)
		return {"ok": true, "value": ["array", rows]}
	if typeof(value) == TYPE_OBJECT: return _resource_identity(value, stable, context, false)
	if typeof(value) in [TYPE_RID, TYPE_CALLABLE, TYPE_SIGNAL]: return {"ok": false}
	return {"ok": true, "value": value}

static func _resource_identity(value: Variant, stable: bool, context: Dictionary, surface_material: bool) -> Dictionary:
	if value == null: return {"ok": true, "value": null}
	if not value is Resource or value.get_script() != null: return {"ok": false}
	var kind: String = value.get_class()
	# Observed material storage references only imported CompressedTexture2D.
	# Nested materials/resources and runtime ImageTexture are not generalized.
	if (surface_material and kind != "StandardMaterial3D") or (not surface_material and kind != "CompressedTexture2D"): return {"ok": false}
	var path: String = value.resource_path
	if path.is_empty() or not path.begins_with("res://") or ".." in path.get_slice("::", 0).split("/"): return {"ok": false}
	var container := path.get_slice("::", 0)
	if not context.paths.has(container): context.paths[container] = ResourceLoader.exists(container)
	if not bool(context.paths[container]): return {"ok": false}
	# The actual loaded Resource resolves the full subresource path; its owner
	# resource file must remain resolvable. No additional resource is loaded here.
	if stable: return {"ok": true, "value": ["resource_identity", kind, path]}
	if not value.has_method("get_rid"): return {"ok": false}
	var rid: RID = value.call("get_rid")
	return {"ok": true, "value": ["resource_identity", kind, str(value.get_instance_id()), str(rid.get_id()), path]}

static func _load_observed() -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(ALLOWLIST_PATH)
	if bytes.is_empty() or _hash(bytes) != ALLOWLIST_SHA: return {}
	var decoded: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not decoded is Dictionary or not decoded.get("entries") is Array or int(decoded.get("entry_count", 0)) != 3221: return {}
	var result: Dictionary = {}
	for entry: Dictionary in decoded.entries:
		var path := str(entry.get("path", ""))
		if path.is_empty() or result.has(path): return {}
		result[path] = entry
	return result

static func _allow_bytes(entry: Dictionary) -> PackedByteArray:
	var frozen := _freeze(entry, true, _context())
	return var_to_bytes(frozen.value) if frozen.ok else PackedByteArray()

static func _baseline_seal(entries: Dictionary) -> String:
	var paths: Array = entries.keys()
	paths.sort()
	var values: Array = []
	for path: String in paths:
		var row: Variant = entries[path]
		if not row is Dictionary or not row.has_all(["allow_bytes", "stable_main", "stable_shadow", "stable_render", "stable_material", "identity_bytes", "visible"]): return ""
		var hashes: Array = []
		for field: String in ["allow_bytes", "stable_main", "stable_shadow", "stable_render", "stable_material", "identity_bytes"]:
			if not row[field] is PackedByteArray: return ""
			hashes.append(_hash(row[field]))
		values.append([path, hashes, row.visible])
	return _hash(var_to_bytes(values))

static func _baseline_reason(root: Node, baseline: Dictionary) -> String:
	if not baseline.get("public") is Dictionary or not baseline.get("entries") is Dictionary: return "explicit_A_baseline_required"
	var public: Dictionary = baseline.public
	if public.get("status", "") != "PREPARED" or public.get("schema", "") != OWNER or public.get("allowlist_sha256", "") != ALLOWLIST_SHA or public.get("root_id", "") != str(root.get_instance_id()): return "baseline_root_schema_or_allowlist_mismatch"
	var seal := _baseline_seal(baseline.entries)
	if seal.is_empty() or seal != str(public.get("seal", "")): return "baseline_content_changed"
	return ""

static func _baseline_item_reason(record: Dictionary, allow: Dictionary, row: Dictionary) -> String:
	if _allow_bytes(allow) != row.allow_bytes: return "allowlist_entry_changed"
	if record.main.stable_bytes != row.stable_main or record.shadow.stable_bytes != row.stable_shadow or record.stable_render != row.stable_render or record.stable_material != row.stable_material: return "A_stage_stable_content_changed"
	if record.identity_bytes != row.identity_bytes: return "A_stage_source_identity_transform_or_bounds_changed"
	return ""

static func _same_group_bytes(a: Dictionary, b: Dictionary) -> bool:
	return a.parent == b.parent and a.material == b.material and a.main.bytes == b.main.bytes and a.shadow.bytes == b.shadow.bytes and a.render == b.render and a.material_bytes == b.material_bytes

static func _make_batch(pack: Dictionary, root: Node, scenery: Node3D, baseline: Dictionary) -> Dictionary:
	var records: Array = pack.records
	var first: Dictionary = records[0]
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = first.mesh
	multi.instance_count = records.size()
	for i in records.size(): multi.set_instance_transform(i, records[i].local)
	multi.custom_aabb = pack.bounds
	var batch := MultiMeshInstance3D.new()
	batch.name = "SceneryCompressedReferenceR8C_%d" % (pack.parent as Node3D).get_child_count()
	batch.multimesh = multi
	batch.material_override = (first.source as MeshInstance3D).material_override
	for field in Guards.GEOMETRY_DEFAULTS: batch.set(field, (first.source as MeshInstance3D).get(field))
	batch.visible = false
	(pack.parent as Node3D).add_child(batch)
	var batch_state := _storage(batch, _batch_excluded(), false, _context(), true)
	if not batch_state.ok:
		batch.free()
		return {"accepted": false, "reason": "unknown_generated_batch_state"}
	var data := {"owner": OWNER, "root_id": str(root.get_instance_id()), "scenery": str(root.get_path_to(scenery)), "records": records, "bounds": pack.bounds, "baseline": baseline, "batch_state": var_to_bytes(batch_state.value)}
	batch.set_meta(META, data)
	# Native transform/resource/bounds and fresh source bytes are checked while
	# the generated draw is still hidden. No source visibility changes on failure.
	var validation := _audit_batch(batch, root, _context(), false)
	if validation.status != "PASS":
		batch.remove_meta(META)
		batch.free()
		return {"accepted": false, "reason": "native_group_validation", "audit": validation}
	batch.visible = true
	for record: Dictionary in records: (record.source as MeshInstance3D).hide()
	return {"accepted": true, "instances": records.size(), "metrics": validation.metrics}

static func audit(root: Node) -> Dictionary:
	var started := Time.get_ticks_usec()
	var result := {"status": "PASS", "batches": 0, "instances": 0, "duplicates": 0, "failures": [], "groups": [], "elapsed_ms": 0.0, "metrics": _metrics()}
	if root == null or not root.is_inside_tree() or not _engine_ok():
		result.status = "FAIL"
		result.failures.append("unaudited_root_engine_or_renderer")
		return result
	var batches := _owned_batches(root)
	var seen: Dictionary = {}
	var baselines: Dictionary = {}
	var context := _context()
	for batch: MultiMeshInstance3D in batches:
		result.batches += 1
		var data: Dictionary = batch.get_meta(META)
		var baseline: Dictionary = data.get("baseline", {})
		var seal := str(baseline.get("public", {}).get("seal", ""))
		if not baselines.has(seal): baselines[seal] = _baseline_reason(root, baseline)
		if not str(baselines[seal]).is_empty(): result.failures.append(str(baselines[seal]))
		var group := _audit_batch(batch, root, context, true)
		result.groups.append(group)
		result.instances += int(group.instances)
		_merge_metrics(result.metrics, group.metrics)
		if group.status != "PASS": result.failures.append({"batch": str(root.get_path_to(batch)), "failures": group.failures})
		for record: Dictionary in data.get("records", []):
			var path := str(record.get("path", ""))
			if seen.has(path):
				result.duplicates += 1
				result.failures.append("duplicate_source_coverage:" + path)
			seen[path] = true
	if not result.failures.is_empty(): result.status = "FAIL"
	result.elapsed_ms = (Time.get_ticks_usec() - started) / 1000.0
	return result

static func _audit_batch(batch: MultiMeshInstance3D, root: Node, context: Dictionary, active: bool) -> Dictionary:
	var result := {"status": "PASS", "batch": str(root.get_path_to(batch)), "instances": 0, "failures": [], "metrics": _metrics()}
	var data: Variant = batch.get_meta(META, null)
	if not data is Dictionary or data.get("owner", "") != OWNER or data.get("root_id", "") != str(root.get_instance_id()) or not data.get("records") is Array or data.records.size() < MIN_INSTANCES:
		result.status = "FAIL"
		result.failures.append("invalid_owner_mapping")
		return result
	var saved: Array = data.records
	result.instances = saved.size()
	var first: Dictionary = saved[0]
	var multi: MultiMesh = batch.multimesh
	if multi == null or multi.mesh != first.mesh or not multi.mesh is ArrayMesh or (multi.mesh as ArrayMesh).shadow_mesh != first.shadow_mesh or multi.instance_count != saved.size() or multi.visible_instance_count != -1 or multi.transform_format != MultiMesh.TRANSFORM_3D or multi.use_colors or multi.use_custom_data:
		result.status = "FAIL"
		result.failures.append("native_multimesh_reference_count_or_format_changed")
		return result
	if batch.get_parent() != first.parent or batch.transform != Transform3D.IDENTITY or batch.is_set_as_top_level() or batch.visible != active or (active and not batch.is_visible_in_tree()): result.failures.append("generated_batch_parent_transform_or_visibility_changed")
	var state := _storage(batch, _batch_excluded(), false, context, true)
	if not state.ok or var_to_bytes(state.value) != data.batch_state: result.failures.append("generated_batch_render_state_changed")
	var lighting: Dictionary = Merger._lighting(root)
	if not str(lighting.reason).is_empty(): result.failures.append(str(lighting.reason))
	var actual_bounds: AABB = batch.get_aabb()
	if _aabb_error(multi.custom_aabb, data.bounds) > LIMIT or _aabb_error(actual_bounds, data.bounds) > LIMIT: result.failures.append("native_custom_or_render_bounds_changed")
	var native_world_bounds: AABB = batch.global_transform * actual_bounds
	if not Merger._within_limit(native_world_bounds): result.failures.append("native_world_bounds_exceed_eight_meters")
	if str(lighting.reason).is_empty() and not Guards._inside_common_fill(native_world_bounds, lighting.light): result.failures.append("native_bounds_outside_common_fill")
	var union_bounds := AABB()
	var have_bounds := false
	for i in saved.size():
		var old: Dictionary = saved[i]
		var source := root.get_node_or_null(NodePath(str(old.path))) as MeshInstance3D
		if source == null or source != old.source:
			result.failures.append("source_node_identity_changed:" + str(old.path))
			continue
		if source.visible != (false if active else bool(old.visible)) or (active and source.is_visible_in_tree()): result.failures.append("source_visibility_changed:" + str(old.path))
		var current := _read_source(source, root, old.allow_entry, context, old.visible)
		if not str(current.reason).is_empty():
			result.failures.append("source_recheck:" + str(old.path) + ":" + str(current.reason))
			continue
		var baseline: Dictionary = data.baseline
		if not baseline.entries.has(old.path):
			result.failures.append("missing_frozen_source_baseline:" + str(old.path))
			continue
		var reason := _baseline_item_reason(current, old.allow_entry, baseline.entries[old.path])
		if not reason.is_empty(): result.failures.append(reason + ":" + str(old.path))
		if current.identity_bytes != old.identity_bytes or current.main.bytes != old.main.bytes or current.shadow.bytes != old.shadow.bytes or current.render != old.render or current.material_bytes != old.material_bytes or not _same_group_bytes(current, first): result.failures.append("original_content_or_exact_group_bytes_changed:" + str(old.path))
		# Native arrays, including the known shadow VERTEX Nil, remain unchanged.
		if var_to_bytes(current.main.native_arrays) != var_to_bytes(old.main.native_arrays) or var_to_bytes(current.shadow.native_arrays) != var_to_bytes(old.shadow.native_arrays): result.failures.append("original_native_arrays_changed:" + str(old.path))
		var part: AABB = source.transform * source.get_aabb()
		union_bounds = part if not have_bounds else union_bounds.merge(part)
		have_bounds = true
		var actual: Transform3D = multi.get_instance_transform(i)
		var world: Transform3D = batch.global_transform * actual
		if not Merger._uniform_basis(world.basis): result.failures.append("native_instance_basis_changed:" + str(old.path))
		# Exact transform readback is required; geometry checks also measure the
		# resulting position/TBN error, including native float representation.
		if actual != source.transform: result.failures.append("native_instance_transform_changed:" + str(old.path))
		_check_geometry(current, first, world, batch.global_transform.affine_inverse(), actual_bounds, result)
	if have_bounds and _aabb_error(union_bounds, data.bounds) > LIMIT: result.failures.append("original_aabb_union_changed")
	for field: String in ["max_position_error", "max_normal_error", "max_tangent_error", "max_bitangent_error", "max_bounds_outside"]:
		if not is_finite(float(result.metrics[field])) or float(result.metrics[field]) > LIMIT: result.failures.append("native_precision_limit:" + field)
	if int(result.metrics.handedness_changes) != 0: result.failures.append("handedness_changed")
	if not result.failures.is_empty(): result.status = "FAIL"
	return result

static func _check_geometry(source: Dictionary, exemplar: Dictionary, world: Transform3D, batch_inverse: Transform3D, bounds: AABB, result: Dictionary) -> void:
	var metrics: Dictionary = result.metrics
	metrics.source_tangent_orthogonality_error = maxf(metrics.source_tangent_orthogonality_error, float(source.main.metrics.get("source_tangent_orthogonality_error", 0.0)))
	metrics.main_control_max_error = maxf(metrics.main_control_max_error, float(source.main.metrics.get("main_control_max_error", 0.0)))
	for kind: String in ["main", "shadow"]:
		var a: Array = source[kind].arrays
		var b: Array = exemplar[kind].arrays
		if var_to_bytes(a) != var_to_bytes(b):
			result.failures.append("native_audit_array_bytes_not_equal:" + kind + ":" + str(source.path))
			continue
		var av: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bv: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
		var ai: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var bi: PackedInt32Array = b[Mesh.ARRAY_INDEX]
		if av.size() != bv.size() or ai != bi:
			result.failures.append("indexed_triangle_order_changed:" + kind)
			continue
		metrics[kind + "_vertices"] += av.size()
		metrics[kind + "_index_references"] += ai.size()
		for v in av.size():
			var old_point: Vector3 = (source.source as MeshInstance3D).to_global(av[v])
			var new_point := world * bv[v]
			metrics.max_position_error = maxf(metrics.max_position_error, old_point.distance_to(new_point))
			metrics.max_bounds_outside = maxf(metrics.max_bounds_outside, _outside(bounds, batch_inverse * new_point))
		for index in ai.size():
			metrics.max_position_error = maxf(metrics.max_position_error, (source.source as MeshInstance3D).to_global(av[ai[index]]).distance_to(world * bv[bi[index]]))
		if kind == "shadow": continue
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var tangents: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		var new_normals: PackedVector3Array = b[Mesh.ARRAY_NORMAL]
		var new_tangents: PackedFloat32Array = b[Mesh.ARRAY_TANGENT]
		var old_bases: Array[Basis] = [source.world.basis, source.world.basis.inverse().transposed()]
		var new_bases: Array[Basis] = [world.basis, world.basis.inverse().transposed()]
		for v in normals.size():
			var tangent := Vector3(tangents[v * 4], tangents[v * 4 + 1], tangents[v * 4 + 2])
			var new_tangent := Vector3(new_tangents[v * 4], new_tangents[v * 4 + 1], new_tangents[v * 4 + 2])
			var w: float = tangents[v * 4 + 3]
			var new_w: float = new_tangents[v * 4 + 3]
			if w != new_w: metrics.handedness_changes += 1
			for old_basis: Basis in old_bases:
				for new_basis: Basis in new_bases:
					var old_n := (old_basis * normals[v]).normalized()
					var new_n := (new_basis * new_normals[v]).normalized()
					var old_t := (old_basis * tangent).normalized()
					var new_t := (new_basis * new_tangent).normalized()
					metrics.max_normal_error = maxf(metrics.max_normal_error, old_n.distance_to(new_n))
					metrics.max_tangent_error = maxf(metrics.max_tangent_error, old_t.distance_to(new_t))
					metrics.max_bitangent_error = maxf(metrics.max_bitangent_error, (old_n.cross(old_t) * w).normalized().distance_to((new_n.cross(new_t) * new_w).normalized()))

static func restore(root: Node) -> Dictionary:
	var started := Time.get_ticks_usec()
	var result := {"status": "RESTORED", "batches": 0, "instances": 0, "remaining_batches": 0, "failures": [], "elapsed_ms": 0.0}
	if root == null:
		result.status = "FAIL"
		result.failures.append("missing_root")
		return result
	var context := _context()
	var paths: Dictionary = {}
	for batch: MultiMeshInstance3D in _owned_batches(root):
		var data: Dictionary = batch.get_meta(META)
		if data.get("root_id", "") != str(root.get_instance_id()):
			result.failures.append("owned_batch_root_mismatch")
			continue
		# Restoration deliberately works even after a generated transform is
		# corrupted; it touches only the recorded visibility and owned draw node.
		batch.visible = false
		for old: Dictionary in data.get("records", []):
			var path := str(old.path)
			if paths.has(path): result.failures.append("duplicate_restore_coverage:" + path)
			paths[path] = true
			var source := root.get_node_or_null(NodePath(path)) as MeshInstance3D
			if source == null or source != old.source:
				result.failures.append("source_unavailable_for_restore:" + path)
				continue
			source.visible = bool(old.visible)
			result.instances += 1
			var fresh := _read_source(source, root, old.allow_entry, context)
			if not str(fresh.reason).is_empty():
				result.failures.append("restored_source_recheck:" + path + ":" + str(fresh.reason))
				continue
			if source.visible != bool(old.visible) or fresh.identity_bytes != old.identity_bytes or fresh.main.bytes != old.main.bytes or fresh.shadow.bytes != old.shadow.bytes or fresh.render != old.render or fresh.material_bytes != old.material_bytes or var_to_bytes(fresh.main.native_arrays) != var_to_bytes(old.main.native_arrays) or var_to_bytes(fresh.shadow.native_arrays) != var_to_bytes(old.shadow.native_arrays): result.failures.append("restored_source_content_changed:" + path)
		batch.remove_meta(META)
		batch.free()
		result.batches += 1
	result.remaining_batches = _owned_batches(root).size()
	if int(result.remaining_batches) != 0: result.failures.append("owned_batches_remain_after_restore")
	if not result.failures.is_empty(): result.status = "FAIL"
	result.elapsed_ms = (Time.get_ticks_usec() - started) / 1000.0
	return result

static func _owned_batches(root: Node) -> Array:
	var result: Array = []
	if root == null: return result
	for batch: MultiMeshInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
		if not batch.has_meta(META): continue
		var data: Variant = batch.get_meta(META)
		if data is Dictionary and data.get("owner", "") == OWNER: result.append(batch)
	return result

static func _covered_paths(root: Node) -> Dictionary:
	var result: Dictionary = {}
	for batch: MultiMeshInstance3D in _owned_batches(root):
		var data: Dictionary = batch.get_meta(META)
		for record: Dictionary in data.get("records", []): result[str(record.path)] = true
	return result

static func _batch_excluded() -> Array:
	return INSTANCE_EXCLUDED + ["multimesh", "metadata/" + META]

static func _metrics() -> Dictionary:
	return {"main_vertices": 0, "shadow_vertices": 0, "main_index_references": 0, "shadow_index_references": 0, "max_position_error": 0.0, "max_normal_error": 0.0, "max_tangent_error": 0.0, "max_bitangent_error": 0.0, "max_bounds_outside": 0.0, "handedness_changes": 0, "source_tangent_orthogonality_error": 0.0, "main_control_max_error": 0.0, "limit": LIMIT, "main_control_limit": READBACK_LIMIT, "main_positions": "native_surface_get_arrays", "shadow_positions": "read_only_native_buffer_decode", "frames_reencoded": false, "engine_shadow_vertex_readback_fixed": false}

static func _merge_metrics(total: Dictionary, part: Dictionary) -> void:
	for field: String in ["main_vertices", "shadow_vertices", "main_index_references", "shadow_index_references", "handedness_changes"]: total[field] += int(part[field])
	for field: String in ["max_position_error", "max_normal_error", "max_tangent_error", "max_bitangent_error", "max_bounds_outside", "source_tangent_orthogonality_error", "main_control_max_error"]: total[field] = maxf(float(total[field]), float(part[field]))

static func _context() -> Dictionary:
	return {"meshes": {}, "materials": {}, "paths": {}, "material_checks": {}, "motion_checks": {}}

static func _engine_ok() -> bool:
	var version := Engine.get_version_info()
	return DisplayServer.get_name() != "headless" and str(version.get("hash", "")).begins_with(COMMIT) and RenderingServer.get_current_rendering_method() == "gl_compatibility"

static func _hash(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()

static func _count(counts: Dictionary, reason: String, amount: int = 1) -> void:
	counts[reason] = int(counts.get(reason, 0)) + amount

static func _rejected(reason: String) -> Dictionary:
	return {"status": "REJECTED", "reason": reason, "instances": 0, "batches": 0, "skipped": {}, "rejected_batches": [], "elapsed_ms": 0.0}

static func _outside(bounds: AABB, point: Vector3) -> float:
	var maximum := 0.0
	for axis in 3: maximum = maxf(maximum, maxf(bounds.position[axis] - point[axis], point[axis] - bounds.end[axis]))
	return maximum

static func _aabb_error(a: AABB, b: AABB) -> float:
	return maxf(a.position.distance_to(b.position), a.size.distance_to(b.size))

static func _array_types(arrays: Array) -> Array:
	var result: Array = []
	for index in arrays.size(): result.append([index, type_string(typeof(arrays[index]))])
	return result
