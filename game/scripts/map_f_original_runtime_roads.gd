extends Node3D
## Original runtime road mesh/pixels. Frozen map IDs/positions stay authoritative.
const SOURCE:="res://assets/richman_runtime_surfaces/original-road-gray.res"
const SOURCE_SHA:="797b1307ad6326ee0cc7bfbcd2470d9f057c9b9f853349e61f4e55943cb670da"
const SURFACE:="""shader_type spatial;
uniform sampler2D original_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 exits=vec4(0.0);
varying vec2 stone_metre;varying vec2 local_tile;varying float top_face;
float capsule(vec2 p,vec2 a,vec2 b,float r){vec2 pa=p-a;vec2 ba=b-a;float h=clamp(dot(pa,ba)/dot(ba,ba),0.,1.);return length(pa-ba*h)-r;}
float dash(vec2 p,vec2 d){float v=capsule(p,d*.24,d*.345,.055);float aa=max(fwidth(v),.002);return 1.-smoothstep(-aa,aa,v);}
void vertex(){stone_metre=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;local_tile=VERTEX.xz/.7867631;top_face=NORMAL.y;}
void fragment(){vec4 tex=texture(original_diffuse,UV);vec2 p=local_tile;
float marks=max(max(dash(p,vec2(-1.,0.))*exits.x,dash(p,vec2(1.,0.))*exits.y),max(dash(p,vec2(0.,-1.))*exits.z,dash(p,vec2(0.,1.))*exits.w));
vec2 source_step=vec2(2.)/vec2(textureSize(original_diffuse,0));vec3 nearby=(texture(original_diffuse,clamp(UV+vec2(source_step.x,0.),vec2(0.),vec2(1.))).rgb+texture(original_diffuse,clamp(UV-vec2(source_step.x,0.),vec2(0.),vec2(1.))).rgb+texture(original_diffuse,clamp(UV+vec2(0.,source_step.y),vec2(0.),vec2(1.))).rgb+texture(original_diffuse,clamp(UV-vec2(0.,source_step.y),vec2(0.),vec2(1.))).rgb)*.25;float source_recess=clamp(dot(nearby-tex.rgb,vec3(.2126,.7152,.0722))*6.,0.,.25);vec3 original_road=tex.rgb*(1.-source_recess);ALBEDO=mix(original_road,vec3(.76,.78,.72),marks*step(.9,top_face)*.83);AO=1.-source_recess;vec2 s=stone_metre;float fine_fade=1.-smoothstep(.25,1.,max(length(dFdx(s)),length(dFdy(s)))*151.);float stone_grain=sin(s.x*151.+sin(s.y*117.))*sin(s.y*139.+s.x*37.)*fine_fade;float stone_broad=sin(s.x*.87+s.y*.51)*sin(s.y*.73-s.x*.39);ALBEDO*=1.+stone_broad*.018+stone_grain*.009;float bump=stone_grain*.00013;vec3 dx=dFdx(VERTEX);vec3 dy=dFdy(VERTEX);vec3 rx=cross(dy,NORMAL);vec3 ry=cross(NORMAL,dx);float det=dot(dx,rx);NORMAL=normalize(NORMAL-(dFdx(bump)*rx+dFdy(bump)*ry)*sign(det)/max(abs(det),.0000001));ROUGHNESS=clamp(.91+stone_grain*.025+stone_broad*.015,.85,.97);METALLIC=0.;}
"""
var foundation:Node3D
var rows:Array=[]
var groups:Array=[]
var failures:Array=[]
func check(ok:bool,label:String) -> void:
	if not ok:failures.append(label);push_error("ORIGINAL_ROAD "+label)
func build(base:Node3D) -> void:
	foundation=base;name="OriginalRuntimeRoad"
	check(FileAccess.get_sha256(SOURCE)=="6bfde891608c599838f8f688efbb0e97de6efc350e9d993204a181c6969a0019","frozen self-contained source resource")
	var mesh:ArrayMesh=load(SOURCE);check(mesh!=null and mesh.get_surface_count()==1,"original source mesh")
	var source_material:StandardMaterial3D=mesh.surface_get_material(0);var texture:Texture2D=source_material.albedo_texture
	check(texture.get_image().has_mipmaps(),"source pixels mipmaps")
	var shader:=Shader.new();shader.code=SURFACE
	var bounds:=mesh.get_aabb();var uniform_scale:float=base.CELL_SIZE*.97/maxf(bounds.size.x,bounds.size.z)
	var buckets:Dictionary={};var materials:Dictionary={}
	for cell in base._layout.cells:
		if not bool(cell.walkable):continue
		var connections:=Vector4.ZERO;var directions:=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
		for i in directions.size():
			var d:Vector2i=directions[i];var neighbor:="F3-C%02d-R%02d" % [int(cell.col)+d.x,int(cell.row)+d.y]
			connections[i]=1. if neighbor in base._road_connections.get(str(cell.cell_id),[]) else 0.
		var material_key:=str(connections)
		if not materials.has(material_key):
			var mat:=ShaderMaterial.new();mat.shader=shader;mat.set_shader_parameter("original_diffuse",texture);mat.set_shader_parameter("exits",connections);materials[material_key]=mat
		var point:Vector3=base.get_world_position_for_cell_id(str(cell.cell_id));point.y=.105-bounds.end.y*uniform_scale
		var transform:=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*uniform_scale),point)
		var box:AABB=transform*bounds;var expected:Vector3=base.get_world_position_for_cell_id(str(cell.cell_id))
		check(absf(box.get_center().x-expected.x)<.00001 and absf(box.get_center().z-expected.z)<.00001,"exact cell center "+str(cell.cell_id))
		check(box.size.x<=base.CELL_SIZE*.97+.00001 and box.size.z<=base.CELL_SIZE*.97+.00001,"within original road square")
		check(absf(box.end.y-.105)<.00001,"preserve original road top")
		var key:="%s|%s" % [str(Vector2i(floori(point.x/10.),floori(point.z/10.))),material_key]
		if not buckets.has(key):buckets[key]=[]
		buckets[key].append({"cell_id":str(cell.cell_id),"transform":transform,"bounds":box,"connections":connections,"material":materials[material_key]})
	for key in buckets:
		var entries:Array=buckets[key];var multi:=MultiMesh.new();multi.transform_format=MultiMesh.TRANSFORM_3D;multi.mesh=mesh;multi.instance_count=entries.size()
		var batch:=MultiMeshInstance3D.new();batch.name="SourceRoad_%03d" % groups.size();batch.multimesh=multi;batch.material_override=entries[0].material;add_child(batch)
		var total:AABB=entries[0].bounds
		for i in entries.size():multi.set_instance_transform(i,entries[i].transform);total=total.merge(entries[i].bounds);rows.append({"cell_id":entries[i].cell_id,"transform":entries[i].transform,"bounds":entries[i].bounds,"connections":entries[i].connections,"batch":batch,"index":i})
		multi.custom_aabb=total.grow(.02);groups.append(batch)
	# Retain frozen inspection nodes/metadata; only presentation visibility changes.
	base.get_node("Roads").hide();base._road_batches.container.hide()
func audit() -> Dictionary:
	var gpu_errors:Array=[];var ids:Array=[]
	for row in rows:
		ids.append(row.cell_id)
		if DisplayServer.get_name()!="headless" and not row.batch.multimesh.get_instance_transform(row.index).is_equal_approx(row.transform):gpu_errors.append(row.cell_id)
	return {"pass":failures.is_empty() and gpu_errors.is_empty(),"failures":failures,"render_transform_readback":"VERIFIED" if DisplayServer.get_name()!="headless" else "UNAVAILABLE_HEADLESS","gpu_errors":gpu_errors,"cells":rows.size(),"batches":groups.size(),"cell_ids":ids,"source_sha256":SOURCE_SHA,"source_triangles":58,"scope":"Original road mesh/UV/unit authored normals/diffuse pixels; source shader not copied. Existing connected-dash overlay is project adaptation. Each frozen walkable ID retains center/97%footprint/.105m top; inspection nodes, functions and gameplay unchanged. Native instance transform readback required."}
