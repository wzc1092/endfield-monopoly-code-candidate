extends "res://scripts/map_f_lot_render_batches.gd"
## Render-only original runtime rounded frames; legacy nodes/state retained.
const DIRECTORY:="res://assets/richman_runtime_surfaces/"
var base_node:Node3D
var frame_mesh:ArrayMesh
var center_mesh:ArrayMesh
var frame_original:StandardMaterial3D
var center_original:StandardMaterial3D
var copied_groups:Dictionary={}
var copied_materials:Dictionary={}
var copied_rows:Array=[]
var copied_context:Array=[]
var copy_failures:Array=[]
func _check(ok:bool,label:String) -> void:
	if not ok:copy_failures.append(label);push_error("ORIGINAL_LOT "+label)
func _mesh(slug:String,expected:String) -> MeshInstance3D:
	var resource_hashes:Dictionary={"original-road-gray": "6bfde891608c599838f8f688efbb0e97de6efc350e9d993204a181c6969a0019", "original-property-frame": "b421832078fa0775838cc719bd90583cdfee473a61672b06f5573d13135334b2", "original-property-center": "6c1229206d33fe608bff23b2ceb8795582b9dccdb7716d18487a30c159a6a705"}
	_check(FileAccess.get_sha256(DIRECTORY+slug+".res")==resource_hashes[slug],"frozen source resource "+slug)
	var mesh:ArrayMesh=load(DIRECTORY+slug+".res");_check(mesh!=null,"load original resource "+slug)
	var result:=MeshInstance3D.new();result.mesh=mesh
	result.set_meta("original_glb_sha256",expected);return result

func build(base:Node3D) -> void:
	base_node=base
	super.build(base)
	var frame:=_mesh("original-property-frame","f1e0345f94089a4ca965bdf30ce1955b108727e3e739f8a96e1590d240ecf045")
	var center:=_mesh("original-property-center","7eb11bcbf49c231a45c9d5e9a792b003ef3925bdd41b48dab6972fcbf85d18ad")
	frame_mesh=frame.mesh;center_mesh=center.mesh;frame_original=frame.get_active_material(0);center_original=center.get_active_material(0)
	for material in [frame_original,center_original]:_check(material.albedo_texture.get_image().has_mipmaps(),"original source mipmaps")
	frame.free();center.free();copied_context.clear();sync()
func _copied_material(kind:String,color:Color) -> StandardMaterial3D:
	var key:=kind+str(color)
	if not copied_materials.has(key):
		var mat:StandardMaterial3D=(frame_original if kind=="frame" else center_original).duplicate();mat.albedo_color=color;mat.metallic=0.;mat.roughness=.9;copied_materials[key]=mat
	return copied_materials[key]
func sync() -> void:
	super.sync()
	if frame_mesh==null:return
	# Hide legacy base groups only; retain original entrance marker/sign/labels.
	for batch in groups.values():
		var source_rows:Array=batch.get_meta("source_rows")
		batch.visible=str(source_rows[0].source.name)!="EmptyLotBase"
	var context:Array=[]
	for lot in base_node.get_node("Lots").get_children():context.append_array([lot.get_node("EmptyLotBase").material_override.get_instance_id(),lot.is_visible_in_tree()])
	if context==copied_context:return
	copied_context=context;copied_rows.clear();var buckets:Dictionary={}
	for lot in base_node.get_node("Lots").get_children():
		var original:MeshInstance3D=lot.get_node("EmptyLotBase");var id:=str(lot.get_meta("property_id"));var size:Vector3=original.mesh.size
		var empty:bool=original.material_override==base_node._materials["unbuilt_lawn"]
		var color:Color=Color("b0b5ad") if empty else original.material_override.albedo_color
		var scale:float=size.x/frame_mesh.get_aabb().size.x
		for kind in ["frame","center"]:
			var mesh:ArrayMesh=frame_mesh if kind=="frame" else center_mesh
			var position:Vector3=lot.position
			position.y=.12-frame_mesh.get_aabb().end.y*scale if kind=="frame" else .10-center_mesh.get_aabb().end.y*scale
			var transform:=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale),position)
			var box:AABB=transform*mesh.get_aabb()
			_check(box.size.x<=size.x+.00001 and box.size.z<=size.z+.0001,"frozen lot footprint "+id)
			_check(absf(box.get_center().x-lot.position.x)<.00001 and absf(box.get_center().z-lot.position.z)<.00001,"exact lot center "+id)
			var mat:Material=original.material_override if kind=="center" and empty else _copied_material(kind,color)
			var key:="%s|%s|%s|%s" % [kind,str(size.x),str(Vector2i(floori(position.x/12.),floori(position.z/12.))),str(mat.get_instance_id())]
			if not buckets.has(key):buckets[key]=[]
			buckets[key].append({"property_id":id,"kind":kind,"transform":transform,"bounds":box,"mesh":mesh,"material":mat,"empty":empty})
	for key in copied_groups.keys():
		if not buckets.has(key):var old:Node3D=copied_groups[key];remove_child(old);old.free();copied_groups.erase(key)
	for key in buckets:
		var selected:Array=buckets[key];var first:Dictionary=selected[0];var batch:MultiMeshInstance3D
		if copied_groups.has(key):batch=copied_groups[key]
		else:
			batch=MultiMeshInstance3D.new();batch.name="OriginalLotBatch_%03d" % get_child_count();add_child(batch);batch.multimesh=MultiMesh.new();batch.multimesh.transform_format=MultiMesh.TRANSFORM_3D;batch.multimesh.mesh=first.mesh;batch.material_override=first.material;copied_groups[key]=batch
		batch.multimesh.instance_count=selected.size();var box:AABB=selected[0].bounds
		for i in selected.size():
			batch.multimesh.set_instance_transform(i,selected[i].transform);box=box.merge(selected[i].bounds);copied_rows.append({"batch":batch,"index":i,"row":selected[i]})
		batch.multimesh.custom_aabb=box
func audit() -> Dictionary:
	var result:=super.audit();var errors:Array=[];var unique:Dictionary={};var empty_count:=0
	for item in copied_rows:
		var row:Dictionary=item.row;unique[row.property_id]=true
		if row.kind=="center" and row.empty:empty_count+=1
		if DisplayServer.get_name()!="headless" and not item.batch.multimesh.get_instance_transform(item.index).is_equal_approx(row.transform):errors.append(row.property_id+":"+row.kind)
		if item.batch.material_override!=row.material or item.batch.multimesh.mesh!=row.mesh:errors.append("material/mesh")
	result["original_lot_frames"]={"pass":copy_failures.is_empty() and errors.is_empty() and unique.size()==241 and copied_rows.size()==482,"render_transform_readback":"VERIFIED" if DisplayServer.get_name()!="headless" else "UNAVAILABLE_HEADLESS","failures":copy_failures,"mismatches":errors,"properties":unique.size(),"instances":copied_rows.size(),"empty_grass_centers":empty_count,"batches":copied_groups.size(),"scope":"Original rounded frame400tri and center20tri geometry/UV/unit normals/source diffuse. Uniform footprint fitting; frame top.12, lawn/owner center.10. Original source shaders/dyeing not reproduced. Existing grass material for unbuilt centers, current owner color for built; entrance marker, Chinese labels/sign, property IDs and state preserved. Legacy base render intentionally replaced, other logical/GPU instances retained."}
	result["pass"]=result.pass and result.original_lot_frames.pass
	return result
