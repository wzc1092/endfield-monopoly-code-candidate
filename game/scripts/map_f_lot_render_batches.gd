extends Node3D

## Equivalent presentation draw grouping for the existing BoxMesh lot bases/front strips.
## Original nodes retain visibility/material state. Only their render layers
## are disabled while equivalent instances draw; rule/property data untouched.
var sources:Array[MeshInstance3D]=[]
var entries:Array[Dictionary]=[]
var groups:Dictionary={}
var material_signatures:Dictionary={}
var last_context:Array=[]
var enabled:=true

func _ready() -> void:pass
func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(sync):RenderingServer.frame_pre_draw.disconnect(sync)
	for row in entries:
		if is_instance_valid(row.source):row.source.layers=row.layers
func build(base:Node3D) -> void:
	assert(entries.is_empty())
	for lot in base.get_node("Lots").get_children():
		for part in ["EmptyLotBase","RoadFacingEmptyLotMarker"]:
			var source:MeshInstance3D=lot.get_node(part)
			assert(source.mesh is BoxMesh and source.material_override is StandardMaterial3D)
			assert(source.mesh.subdivide_width==0 and source.mesh.subdivide_height==0 and source.mesh.subdivide_depth==0)
			var local:=global_transform.affine_inverse()*source.global_transform
			var chunk:=Vector2i(floori(local.origin.x/12.0),floori(local.origin.z/12.0))
			entries.append({"source":source,"layers":source.layers,"transform":local,"geometry":str(source.mesh.size),"chunk":str(chunk),"shadows":source.cast_shadow})
			sources.append(source);source.layers=0
	assert(entries.size()==482)
	sync()
func _material_signature(material:StandardMaterial3D) -> String:
	var id:=material.get_instance_id()
	if material_signatures.has(id):return material_signatures[id]
	var properties:Dictionary={}
	for property in material.get_property_list():
		if int(property.usage)&PROPERTY_USAGE_STORAGE==0:continue
		var key:String=str(property.name)
		if key in ["resource_path","resource_name","resource_local_to_scene","script"]:continue
		var value=material.get(key)
		properties[key]=value.get_instance_id() if value is Resource else value
	var context:=HashingContext.new()
	var started:=context.start(HashingContext.HASH_SHA256)
	var updated:=context.update(var_to_bytes(properties))
	if started!=OK or updated!=OK:
		push_error("Lot material hashing failed")
		return "HASH_ERROR"
	var signature:=context.finish().hex_encode();material_signatures[id]=signature;return signature
func set_enabled(value:bool) -> void:
	enabled=value;visible=value
	for row in entries:row.source.layers=0 if value else row.layers
	if value:last_context.clear();sync()
func sync() -> void:
	if not enabled or entries.is_empty():return
	var context:Array=[]
	for row in entries:context.append_array([row.source.material_override.get_instance_id(),row.source.is_visible_in_tree()])
	if context==last_context:return
	last_context=context
	material_signatures.clear()
	var selected:Dictionary={}
	for row in entries:
		if not row.source.is_visible_in_tree():continue
		var key:String="%s|%s|%s|%s|%s" % [row.chunk,row.geometry,_material_signature(row.source.material_override),row.shadows,row.layers]
		if not selected.has(key):selected[key]=[]
		selected[key].append(row)
	for key in groups.keys():
		if not selected.has(key):
			var old:Node3D=groups[key];remove_child(old);old.free();groups.erase(key)
	for key in selected:
		var rows:Array=selected[key];var first:Dictionary=rows[0]
		var batch:MultiMeshInstance3D
		if groups.has(key):batch=groups[key]
		else:
			batch=MultiMeshInstance3D.new();batch.name="LotDrawBatch_%03d" % get_child_count();add_child(batch);groups[key]=batch
			batch.multimesh=MultiMesh.new();batch.multimesh.transform_format=MultiMesh.TRANSFORM_3D
			batch.multimesh.mesh=first.source.mesh;batch.material_override=first.source.material_override
			batch.cast_shadow=first.shadows;batch.layers=first.layers
		var data:MultiMesh=batch.multimesh;data.instance_count=rows.size()
		var bounds:AABB;var initial:=true
		for i in rows.size():
			data.set_instance_transform(i,rows[i].transform)
			# The dummy renderer does not retain MultiMesh transform readback.
			# Validate authored transforms everywhere, GPU readback only with a renderer.
			assert((global_transform*rows[i].transform).is_equal_approx(rows[i].source.global_transform))
			if DisplayServer.get_name() != "headless":
				assert((global_transform*data.get_instance_transform(i)).is_equal_approx(rows[i].source.global_transform))
			assert(_material_signature(batch.material_override)==_material_signature(rows[i].source.material_override))
			var box:AABB=rows[i].transform*rows[i].source.get_aabb();bounds=box if initial else bounds.merge(box);initial=false
		data.custom_aabb=bounds;data.visible_instance_count=rows.size();batch.set_meta("source_rows",rows)
func audit() -> Dictionary:
	var count:=0;var mismatches:=[]
	var render_readback:=DisplayServer.get_name()!="headless"
	for batch in groups.values():
		var rows:Array=batch.get_meta("source_rows")
		for i in rows.size():
			var source:MeshInstance3D=rows[i].source;count+=1
			if not source.is_visible_in_tree() or source.layers!=0 or not (global_transform*rows[i].transform).is_equal_approx(source.global_transform):mismatches.append(str(source.name))
			if render_readback and not (batch.global_transform*batch.multimesh.get_instance_transform(i)).is_equal_approx(source.global_transform):mismatches.append("render-transform:"+str(source.name))
			if _material_signature(batch.material_override)!=_material_signature(source.material_override):mismatches.append("material:"+str(source.name))
	return {"pass":mismatches.is_empty() and count==sources.filter(func(source):return source.is_visible_in_tree()).size(),"source_boxes":sources.size(),"visible_instances":count,"draw_batches":groups.size(),"mismatches":mismatches,"render_transform_readback": "VERIFIED" if render_readback else "UNAVAILABLE_HEADLESS", "scope":"Existing lot BoxMesh base/front strips, source state/material/authored transform equality. GPU-backed instance readback only with a graphics server; headless cannot certify it. Billboard signs, labels, properties/Match/rules/IDs untouched."}
