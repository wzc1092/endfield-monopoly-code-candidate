extends RefCounted

## Complete-geometry merge for frozen, static scenery paths only.
## Failed native readback leaves every original visible and unchanged.
const Guards = preload("res://scripts/map_f_unit_box_batches_r8.gd")
const ALLOWLIST_PATH := "res://data/static-mesh-merge-r8-observed-paths.json"
const BRIDGE_SCRIPT := "res://scripts/map_f_visual_bridge.gd"
const META := "static_mesh_merge_r8_mapping"
const MAX_EXTENT := 8.0
const LIMIT := 0.0001
const MIN_INSTANCES := 3
const MAX_VERTICES := 65535
const MAX_INDICES := 393216
const VERSION_MASK := RenderingServer.ARRAY_FLAG_FORMAT_VERSION_MASK << RenderingServer.ARRAY_FLAG_FORMAT_VERSION_SHIFT
const SUPPORTED_CHANNELS := Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_INDEX
static var _observed_paths: Dictionary = {}

static func build_and_record(scenery: Node3D) -> void:
	var receipt := build(scenery)
	var receipts: Array = scenery.get_meta("static_mesh_merge_r8_receipts",[])
	receipts.append(receipt)
	scenery.set_meta("static_mesh_merge_r8_receipts",receipts)

static func build(scenery: Node3D) -> Dictionary:
	var path_root: Node = scenery
	while path_root != null:
		var script: Script = path_root.get_script() as Script
		if script != null and script.resource_path == BRIDGE_SCRIPT: break
		path_root = path_root.get_parent()
	if path_root == null: return {"status":"SKIPPED_NO_AUDITED_BRIDGE","merged_instances":0,"batches":0}
	# Never broaden the call into the gameplay/bridge tree.
	if scenery == path_root: return {"status":"SKIPPED_WHOLE_BRIDGE","merged_instances":0,"batches":0}
	if _observed_paths.is_empty():
		var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(ALLOWLIST_PATH))
		if not decoded is Dictionary or not decoded.get("entries",null) is Array:
			return {"status":"SKIPPED_INVALID_ALLOWLIST","merged_instances":0,"batches":0}
		for entry: Dictionary in decoded.entries:
			if entry.has_all(["path","mesh_class","mesh_resource","surface_vertices","surface_indices"]):
				_observed_paths[str(entry.path)] = entry
	return _build_observed(scenery,path_root,_observed_paths)

## Explicit native-fixture seam. Production only supplies the frozen inventory.
static func _build_observed(scenery: Node3D,path_root: Node,observed: Dictionary) -> Dictionary:
	var receipt := {"status":"BUILT","examined":0,"eligible":0,"merged_instances":0,"batches":0,"vertices":0,"triangles":0,"skipped":{},"rejected_batches":[]}
	if scenery == path_root or not path_root.is_ancestor_of(scenery) or _protected_path(str(path_root.get_path_to(scenery)),false):
		receipt.status="SKIPPED_UNSAFE_SUBTREE"
		return receipt
	var engine: Dictionary = Engine.get_version_info()
	if int(engine.major)!=4 or int(engine.minor)!=7 or RenderingServer.get_current_rendering_method()!="gl_compatibility":
		receipt.status="SKIPPED_UNAUDITED_ENGINE_OR_RENDERER"
		return receipt
	var lighting := _lighting(path_root)
	if not str(lighting.reason).is_empty():
		receipt.status=str(lighting.reason)
		return receipt
	var fill: OmniLight3D = lighting.light
	var material_checks: Dictionary = {}
	var motion_checks: Dictionary = {}
	var geometry_cache: Dictionary = {}
	var groups: Dictionary = {}
	for raw in scenery.find_children("*","MeshInstance3D",true,false):
		var original := raw as MeshInstance3D
		if not original.is_visible_in_tree() or original.mesh == null or original.has_meta(META): continue
		receipt.examined += 1
		var path: String = str(path_root.get_path_to(original))
		var reason := "unobserved_path"
		if observed.has(path): reason=_instance_reason(original,path_root,material_checks,motion_checks)
		if not reason.is_empty():
			_skip(receipt,reason)
			continue
		var mesh_id: int = original.mesh.get_instance_id()
		if not geometry_cache.has(mesh_id): geometry_cache[mesh_id]=_geometry(original.mesh)
		var geometry: Dictionary = geometry_cache[mesh_id]
		if not str(geometry.reason).is_empty():
			_skip(receipt,str(geometry.reason))
			continue
		var entry: Variant = observed[path]
		if not entry is Dictionary or not entry.has_all(["mesh_class","mesh_resource","surface_vertices","surface_indices"]):
			_skip(receipt,"invalid_observed_identity")
			continue
		if str(entry.mesh_class)!=original.mesh.get_class() or str(entry.mesh_resource)!=original.mesh.resource_path or int(entry.surface_vertices)!=int(geometry.vertex_count) or int(entry.surface_indices)!=int(geometry.original_index_count):
			_skip(receipt,"observed_geometry_identity_changed")
			continue
		var material := original.get_active_material(0) as StandardMaterial3D
		if material.normal_enabled and (int(geometry.channel_mask) & (Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV)) != (Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV):
			_skip(receipt,"normal_map_channels_missing")
			continue
		var parent := original.get_parent() as Node3D
		var local_bounds: AABB = original.transform*original.get_aabb()
		var world_bounds: AABB = parent.global_transform*local_bounds
		if not _within_limit(world_bounds):
			_skip(receipt,"large_or_invalid_bound")
			continue
		receipt.eligible += 1
		var centre: Vector3 = world_bounds.get_center()
		var cell := Vector3i(floori(centre.x/MAX_EXTENT),floori(centre.y/MAX_EXTENT),floori(centre.z/MAX_EXTENT))
		var key_parts: Array = [parent.get_instance_id(),material.get_rid().get_id(),int(geometry.channel_mask)&~Mesh.ARRAY_FORMAT_INDEX,cell]
		for field in Guards.GEOMETRY_DEFAULTS: key_parts.append(original.get(field))
		var key: String = var_to_bytes(key_parts).hex_encode()
		if not groups.has(key): groups[key]=[]
		var packs: Array = groups[key]
		var item := {"original":original,"geometry":geometry}
		var placed := false
		for pack: Dictionary in packs:
			var bounds: AABB = pack.bounds.merge(local_bounds)
			if int(pack.vertices)+int(geometry.vertex_count)<=MAX_VERTICES and int(pack.indices)+geometry.indices.size()<=MAX_INDICES and _within_limit(parent.global_transform*bounds):
				pack.items.append(item);pack.bounds=bounds
				pack.vertices+=int(geometry.vertex_count);pack.indices+=geometry.indices.size()
				placed=true
				break
		if not placed:
			packs.append({"parent":parent,"material":material,"bounds":local_bounds,"vertices":int(geometry.vertex_count),"indices":geometry.indices.size(),"items":[item]})
	for packs: Array in groups.values():
		for pack: Dictionary in packs:
			if pack.items.size()<MIN_INSTANCES: continue
			if not Guards._inside_common_fill((pack.parent as Node3D).global_transform*pack.bounds,fill):
				_skip(receipt,"fill_volume_boundary",pack.items.size())
				continue
			var built := _make_batch(pack)
			if not bool(built.accepted):
				_skip(receipt,"native_readback_rejected",pack.items.size())
				receipt.rejected_batches.append(built)
				continue
			receipt.batches+=1;receipt.merged_instances+=pack.items.size()
			receipt.vertices+=int(pack.vertices);receipt.triangles+=int(pack.indices)/3
	receipt["potential_source_submission_reduction"]=int(receipt.merged_instances)-int(receipt.batches)
	receipt["scope"]="Complete native geometry, validated before originals hide; no measured GPU savings."
	return receipt

static func _skip(receipt: Dictionary,reason: String,count: int=1) -> void:
	receipt.skipped[reason]=int(receipt.skipped.get(reason,0))+count

static func _protected_path(path: String,check_water_leaf: bool=true) -> bool:
	for segment in path.to_lower().split("/"):
		for token: String in ["mapfstaticfoundation","originalruntimeroad","ownership","property","player","character","pawn","actor","building","parcel"]:
			if token in segment: return true
	if check_water_leaf:
		var leaf: String=path.get_file().to_lower()
		for token: String in ["water","river","foam","pond","pool"]:
			if token in leaf: return true
	return false

static func _lighting(path_root: Node) -> Dictionary:
	for kind: String in ["SpotLight3D","LightmapGI","VoxelGI","ReflectionProbe"]:
		if not path_root.find_children("*",kind,true,false).is_empty(): return {"reason":"SKIPPED_LOCAL_LIGHT_OR_PROBE","light":null}
	var lights: Array = path_root.find_children("*","OmniLight3D",true,false)
	if lights.size()!=1 or str(path_root.get_path_to(lights[0]))!="MapFStaticFoundation/WarmFill": return {"reason":"SKIPPED_UNAUDITED_LOCAL_LIGHTS","light":null}
	var fill := lights[0] as OmniLight3D
	if fill.get_script()!=null or fill.global_transform.basis!=Basis.IDENTITY or not fill.is_visible_in_tree() or (fill.light_cull_mask & 1)==0 or not is_finite(fill.omni_range) or fill.omni_range<=0:
		return {"reason":"SKIPPED_UNAUDITED_FILL_STATE","light":null}
	return {"reason":"","light":fill}

static func _uniform_basis(basis: Basis) -> bool:
	if not Guards._positive_orthogonal(basis): return false
	var sizes:=Vector3(basis.x.length(),basis.y.length(),basis.z.length())
	var largest:=maxf(sizes.x,maxf(sizes.y,sizes.z))
	return maxf(absf(sizes.x-sizes.y),absf(sizes.y-sizes.z))<=largest*0.000001

static func _within_limit(bounds: AABB) -> bool:
	return bounds.position.is_finite() and bounds.size.is_finite() and minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))>=0.0 and maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))<=MAX_EXTENT

static func _instance_reason(original: MeshInstance3D,path_root: Node,material_checks: Dictionary,motion_checks: Dictionary) -> String:
	if _protected_path(str(path_root.get_path_to(original))): return "protected_path"
	if original.get_class()!="MeshInstance3D" or original.get_script()!=null: return "scripted_instance"
	if not original.get_parent() is Node3D or original.get_child_count()!=0 or original.is_set_as_top_level(): return "special_hierarchy"
	if original.skin!=null or original.skeleton not in [NodePath(),NodePath("..")]: return "skin_or_skeleton"
	if not original.visibility_parent.is_empty() or original.custom_aabb!=AABB() or original.material_overlay!=null: return "custom_instance_bounds_or_overlay"
	if original.mesh==null or original.mesh.get_class() not in ["BoxMesh","ArrayMesh"] or original.mesh.get_script()!=null: return "unsupported_or_scripted_mesh"
	if original.mesh.get_surface_count()!=1 or original.get_surface_override_material(0)!=null: return "multiple_surfaces_or_override"
	var fields: Dictionary=Guards._fields(original)
	for field in Guards.GEOMETRY_DEFAULTS:
		if not fields.has(field) or original.get(field)!=Guards.GEOMETRY_DEFAULTS[field]: return "instance_state:"+str(field)
	if not _uniform_basis(original.global_transform.basis) or not _uniform_basis((original.get_parent() as Node3D).global_transform.basis): return "nonuniform_reflected_or_sheared_basis"
	var motion_key: int=original.get_parent().get_instance_id()
	if not motion_checks.has(motion_key): motion_checks[motion_key]=Guards._motion_reason(original.get_parent(),path_root)
	if bool(original.get_meta("scenery_motion",false)) or not str(motion_checks[motion_key]).is_empty(): return "motion_or_interaction"
	var material: Material=original.get_active_material(0)
	if material==null or material.get_class()!="StandardMaterial3D" or material.get_script()!=null: return "non_native_standard_material"
	var material_key: int=material.get_instance_id()
	if not material_checks.has(material_key): material_checks[material_key]=Guards._material_reason(material as StandardMaterial3D)
	return str(material_checks[material_key])

static func _format_reason(format: int) -> String:
	if (format & VERSION_MASK)!=(RenderingServer.ARRAY_FLAG_FORMAT_CURRENT_VERSION & VERSION_MASK): return "unknown_native_surface_version"
	if (format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)!=0: return "compressed_attributes"
	if (format & ~(SUPPORTED_CHANNELS | VERSION_MASK))!=0: return "unsupported_format_channels_or_flags"
	if (format & Mesh.ARRAY_FORMAT_VERTEX)==0: return "missing_vertices"
	return ""

static func _geometry(mesh: Mesh) -> Dictionary:
	if mesh.get_class() not in ["BoxMesh","ArrayMesh"] or mesh.get_script()!=null: return {"reason":"unsupported_or_scripted_mesh"}
	if mesh.get_surface_count()!=1: return {"reason":"multiple_surfaces"}
	if mesh.get("custom_aabb")!=AABB() or mesh.lightmap_size_hint!=Vector2i.ZERO: return {"reason":"custom_mesh_bounds_or_lightmap"}
	if mesh is ArrayMesh and (mesh as ArrayMesh).shadow_mesh!=null: return {"reason":"separate_shadow_mesh"}
	if RenderingServer.mesh_get_blend_shape_count(mesh.get_rid())!=0: return {"reason":"blend_shapes"}
	var descriptor: Dictionary=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	if not descriptor.has_all(["primitive","format","vertex_data","vertex_count","aabb","uv_scale"]) or typeof(descriptor.format)!=TYPE_INT or typeof(descriptor.vertex_count)!=TYPE_INT or typeof(descriptor.vertex_data)!=TYPE_PACKED_BYTE_ARRAY or descriptor.vertex_data.is_empty() or int(descriptor.vertex_count)<=0:
		return {"reason":"unknown_native_surface_descriptor"}
	# Verified 4.7 _mesh_get_surface emits these keys iff data is nonempty.
	# This branch is only reached after complete descriptor/version validation.
	var format: int=int(descriptor.format)
	var format_reason:=_format_reason(format)
	if not format_reason.is_empty(): return {"reason":format_reason}
	for field: String in ["lods","skin_data","bone_aabbs","blend_shape_data"]:
		if descriptor.has(field): return {"reason":"native_"+field}
	if int(descriptor.primitive)!=Mesh.PRIMITIVE_TRIANGLES: return {"reason":"non_triangle_primitive"}
	var arrays: Array=mesh.surface_get_arrays(0)
	if arrays.size()!=Mesh.ARRAY_MAX: return {"reason":"unknown_native_array_layout"}
	var count: int=int(descriptor.vertex_count)
	if count>MAX_VERTICES: return {"reason":"mesh_exceeds_batch_vertex_budget"}
	var types: Dictionary={Mesh.ARRAY_VERTEX:TYPE_PACKED_VECTOR3_ARRAY,Mesh.ARRAY_NORMAL:TYPE_PACKED_VECTOR3_ARRAY,Mesh.ARRAY_TANGENT:TYPE_PACKED_FLOAT32_ARRAY,Mesh.ARRAY_COLOR:TYPE_PACKED_COLOR_ARRAY,Mesh.ARRAY_TEX_UV:TYPE_PACKED_VECTOR2_ARRAY,Mesh.ARRAY_TEX_UV2:TYPE_PACKED_VECTOR2_ARRAY,Mesh.ARRAY_INDEX:TYPE_PACKED_INT32_ARRAY}
	for channel in Mesh.ARRAY_MAX:
		var declared: bool=(format & (1 << channel))!=0
		if not declared:
			if arrays[channel]!=null: return {"reason":"undeclared_channel_data"}
			continue
		if not types.has(channel) or typeof(arrays[channel])!=int(types[channel]): return {"reason":"unsupported_channel_type"}
		if channel!=Mesh.ARRAY_INDEX and arrays[channel].size()!=count*(4 if channel==Mesh.ARRAY_TANGENT else 1): return {"reason":"channel_length_mismatch"}
	var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	for point in vertices:
		if not point.is_finite(): return {"reason":"nonfinite_vertex"}
	for channel in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
		if arrays[channel]!=null:
			for uv in arrays[channel]:
				if not uv.is_finite(): return {"reason":"nonfinite_uv"}
	if arrays[Mesh.ARRAY_COLOR]!=null:
		for color: Color in arrays[Mesh.ARRAY_COLOR]:
			if not is_finite(color.r) or not is_finite(color.g) or not is_finite(color.b) or not is_finite(color.a): return {"reason":"nonfinite_color"}
	var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
	var tangents: PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
	# Missing normals use implicit object-space shader defaults; baking the
	# object rotation would change those defaults, so never infer a safe frame.
	if normals.is_empty() or tangents.is_empty(): return {"reason":"missing_tangent_frame"}
	if normals.is_empty()!=tangents.is_empty(): return {"reason":"incomplete_tangent_frame"}
	for i in normals.size():
		var normal: Vector3=normals[i]
		var tangent:=Vector3(tangents[i*4],tangents[i*4+1],tangents[i*4+2])
		if not normal.is_finite() or not tangent.is_finite() or normal.length_squared()<0.5 or tangent.length_squared()<0.5 or absf(absf(tangents[i*4+3])-1.0)>0.000001: return {"reason":"invalid_tangent_frame"}
		if absf(normal.normalized().dot(tangent.normalized()))>LIMIT: return {"reason":"source_tangent_not_orthogonal"}
	var indices:=PackedInt32Array()
	var original_index_count:=0
	if arrays[Mesh.ARRAY_INDEX]!=null:
		indices=arrays[Mesh.ARRAY_INDEX]
		original_index_count=indices.size()
		if not descriptor.has("index_count") or int(descriptor.index_count)!=indices.size(): return {"reason":"unknown_native_index_count"}
	else:
		if descriptor.has("index_count") or descriptor.has("index_data"): return {"reason":"unexpected_native_index_data"}
		indices.resize(count)
		for i in count: indices[i]=i
	if indices.is_empty() or indices.size()%3!=0 or indices.size()>MAX_INDICES: return {"reason":"invalid_or_oversize_triangle_list"}
	for index in indices:
		if index<0 or index>=count: return {"reason":"invalid_triangle_index"}
	return {"reason":"","arrays":arrays,"indices":indices,"vertex_count":count,"original_index_count":original_index_count,"format":format,"channel_mask":format & SUPPORTED_CHANNELS,"source_arrays_sha256":_digest(arrays)}

static func _digest(arrays: Array) -> String:
	var hasher:=HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(var_to_bytes(arrays))
	return hasher.finish().hex_encode()

static func _make_batch(pack: Dictionary) -> Dictionary:
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var tangents:=PackedFloat32Array()
	var colors:=PackedColorArray()
	var uv1:=PackedVector2Array()
	var uv2:=PackedVector2Array()
	var indices:=PackedInt32Array()
	var mappings: Array=[]
	for item: Dictionary in pack.items:
		var original: MeshInstance3D=item.original
		var geometry: Dictionary=item.geometry
		var source: Array=geometry.arrays
		var vertex_offset: int=vertices.size()
		var index_offset: int=indices.size()
		var transform: Transform3D=original.transform
		var normal_matrix: Basis=transform.basis.inverse().transposed()
		for point: Vector3 in source[Mesh.ARRAY_VERTEX]: vertices.append(transform*point)
		if source[Mesh.ARRAY_NORMAL]!=null:
			var source_normals: PackedVector3Array=source[Mesh.ARRAY_NORMAL]
			var source_tangents: PackedFloat32Array=source[Mesh.ARRAY_TANGENT]
			for i in source_normals.size():
				var normal: Vector3=(normal_matrix*source_normals[i]).normalized()
				var tangent: Vector3=transform.basis*Vector3(source_tangents[i*4],source_tangents[i*4+1],source_tangents[i*4+2])
				tangent=(tangent-normal*normal.dot(tangent)).normalized()
				normals.append(normal)
				tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,source_tangents[i*4+3]]))
		if source[Mesh.ARRAY_COLOR]!=null: colors.append_array(source[Mesh.ARRAY_COLOR])
		if source[Mesh.ARRAY_TEX_UV]!=null: uv1.append_array(source[Mesh.ARRAY_TEX_UV])
		if source[Mesh.ARRAY_TEX_UV2]!=null: uv2.append_array(source[Mesh.ARRAY_TEX_UV2])
		for index: int in geometry.indices: indices.append(vertex_offset+index)
		mappings.append({"path":str((pack.parent as Node3D).get_path_to(original)),"vertex_offset":vertex_offset,"vertex_count":int(geometry.vertex_count),"index_offset":index_offset,"index_count":geometry.indices.size(),"original_index_count":int(geometry.original_index_count),"source_format":int(geometry.format),"source_arrays_sha256":str(geometry.source_arrays_sha256),"local_transform":original.transform,"world_transform":original.global_transform,"local_aabb":original.get_aabb(),"mesh_rid":original.mesh.get_rid().get_id(),"material_rid":original.get_active_material(0).get_rid().get_id()})
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_INDEX]=indices
	if not normals.is_empty(): arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TANGENT]=tangents
	if not colors.is_empty(): arrays[Mesh.ARRAY_COLOR]=colors
	if not uv1.is_empty(): arrays[Mesh.ARRAY_TEX_UV]=uv1
	if not uv2.is_empty(): arrays[Mesh.ARRAY_TEX_UV2]=uv2
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},0)
	if mesh.get_surface_count()!=1: return {"accepted":false,"reason":"native_surface_creation_failed","source_instances":pack.items.size()}
	mesh.custom_aabb=pack.bounds
	var batch:=MeshInstance3D.new()
	batch.name="SceneryMergedR8_%d"%(pack.parent as Node3D).get_child_count()
	batch.mesh=mesh;batch.material_override=pack.material;batch.visible=false
	for field in Guards.GEOMETRY_DEFAULTS: batch.set(field,(pack.items[0].original as MeshInstance3D).get(field))
	batch.set_meta(META,mappings)
	(pack.parent as Node3D).add_child(batch)
	var checked:=_check_readback(batch,mappings)
	if not bool(checked.accepted):
		batch.free()
		return checked
	batch.set_meta("static_mesh_merge_r8_native_check",checked)
	batch.show()
	for item: Dictionary in pack.items: (item.original as MeshInstance3D).hide()
	return checked

static func _check_readback(batch: MeshInstance3D,mappings: Array) -> Dictionary:
	var actual: Array=batch.mesh.surface_get_arrays(0)
	if actual.size()!=Mesh.ARRAY_MAX: return {"accepted":false,"reason":"native_output_arrays_unavailable"}
	var actual_vertices: PackedVector3Array=actual[Mesh.ARRAY_VERTEX]
	var actual_indices: PackedInt32Array=actual[Mesh.ARRAY_INDEX]
	var actual_faces: PackedVector3Array=batch.mesh.get_faces()
	if actual_faces.size()!=actual_indices.size(): return {"accepted":false,"reason":"native_expanded_triangle_count_changed"}
	var maximum_position:=0.0
	var maximum_direction:=0.0
	var seen_vertices:=0
	var seen_indices:=0
	for mapping: Dictionary in mappings:
		var original: MeshInstance3D=batch.get_parent().get_node(NodePath(str(mapping.path))) as MeshInstance3D
		var source: Array=original.mesh.surface_get_arrays(0)
		if _digest(source)!=str(mapping.source_arrays_sha256): return {"accepted":false,"reason":"source_arrays_changed_during_merge"}
		var count: int=int(mapping.vertex_count)
		var offset: int=int(mapping.vertex_offset)
		if offset!=seen_vertices or int(mapping.index_offset)!=seen_indices or offset+count>actual_vertices.size(): return {"accepted":false,"reason":"noncontiguous_native_mapping"}
		var old_vertices: PackedVector3Array=source[Mesh.ARRAY_VERTEX]
		var old_world: Transform3D=original.global_transform
		var new_world: Transform3D=batch.global_transform
		var old_bases: Array=[old_world.basis,old_world.basis.inverse().transposed()]
		var new_bases: Array=[new_world.basis,new_world.basis.inverse().transposed()]
		for i in count: maximum_position=maxf(maximum_position,(old_world*old_vertices[i]).distance_to(new_world*actual_vertices[offset+i]))
		for channel in [Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
			if source[channel]==null:
				if actual[channel]!=null: return {"accepted":false,"reason":"unexpected_output_channel"}
			elif actual[channel]==null or var_to_bytes(source[channel])!=var_to_bytes(actual[channel].slice(offset,offset+count)):
				return {"accepted":false,"reason":"native_attribute_changed:"+str(channel)}
		for channel in [Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2,Mesh.ARRAY_CUSTOM3,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
			if actual[channel]!=null: return {"accepted":false,"reason":"unexpected_custom_or_skin_output"}
		if source[Mesh.ARRAY_NORMAL]!=null:
			if actual[Mesh.ARRAY_NORMAL]==null or actual[Mesh.ARRAY_TANGENT]==null: return {"accepted":false,"reason":"native_tangent_frame_missing"}
			var old_normals: PackedVector3Array=source[Mesh.ARRAY_NORMAL]
			var old_tangents: PackedFloat32Array=source[Mesh.ARRAY_TANGENT]
			var new_normals: PackedVector3Array=actual[Mesh.ARRAY_NORMAL]
			var new_tangents: PackedFloat32Array=actual[Mesh.ARRAY_TANGENT]
			for i in count:
				var old_t:=Vector3(old_tangents[i*4],old_tangents[i*4+1],old_tangents[i*4+2])
				var j: int=offset+i
				var new_t:=Vector3(new_tangents[j*4],new_tangents[j*4+1],new_tangents[j*4+2])
				if old_tangents[i*4+3]!=new_tangents[j*4+3]: return {"accepted":false,"reason":"native_tangent_handedness_changed"}
				if absf(new_normals[j].normalized().dot(new_t.normalized()))>LIMIT: return {"accepted":false,"reason":"native_tangent_not_orthogonal"}
				var old_directions: Array=[old_normals[i],old_t,old_normals[i].cross(old_t)*old_tangents[i*4+3]]
				var new_directions: Array=[new_normals[j],new_t,new_normals[j].cross(new_t)*new_tangents[j*4+3]]
				for k in 3:
					for old_basis: Basis in old_bases:
						for new_basis: Basis in new_bases:
							maximum_direction=maxf(maximum_direction,(old_basis*old_directions[k]).normalized().distance_to((new_basis*new_directions[k]).normalized()))
		elif actual[Mesh.ARRAY_NORMAL]!=null or actual[Mesh.ARRAY_TANGENT]!=null: return {"accepted":false,"reason":"unexpected_tangent_frame"}
		var old_indices: PackedInt32Array=source[Mesh.ARRAY_INDEX] if source[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if seen_indices+int(mapping.index_count)>actual_indices.size(): return {"accepted":false,"reason":"native_index_count_changed"}
		for i in int(mapping.index_count):
			var source_index: int=old_indices[i] if not old_indices.is_empty() else i
			if actual_indices[seen_indices+i]!=offset+source_index: return {"accepted":false,"reason":"native_triangle_mapping_changed"}
		# Validate the engine-expanded triangle stream as well as surface arrays.
		# TriangleMesh expansion can introduce an additional positional error.
		var source_faces: PackedVector3Array=original.mesh.get_faces()
		if source_faces.size()!=int(mapping.index_count): return {"accepted":false,"reason":"native_expanded_source_triangle_count_changed"}
		for i in source_faces.size():
			var triangle_error: float=original.to_global(source_faces[i]).distance_to(batch.to_global(actual_faces[seen_indices+i]))
			if not is_finite(triangle_error) or triangle_error>LIMIT:
				return {"accepted":false,"reason":"native_expanded_triangle_precision_limit","source_path":str(mapping.path),"max_position_error":maxf(maximum_position,triangle_error),"max_direction_error":maximum_direction}
			maximum_position=maxf(maximum_position,triangle_error)
		seen_vertices+=count;seen_indices+=int(mapping.index_count)
	if seen_vertices!=actual_vertices.size() or seen_indices!=actual_indices.size(): return {"accepted":false,"reason":"extra_native_geometry"}
	if not is_finite(maximum_position) or not is_finite(maximum_direction) or maximum_position>LIMIT or maximum_direction>LIMIT:
		return {"accepted":false,"reason":"native_precision_limit","max_position_error":maximum_position,"max_direction_error":maximum_direction}
	return {"accepted":true,"source_instances":mappings.size(),"vertices":seen_vertices,"indices":seen_indices,"max_position_error":maximum_position,"max_direction_error":maximum_direction}
