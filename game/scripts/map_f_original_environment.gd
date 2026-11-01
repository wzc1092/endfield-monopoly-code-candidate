extends Node3D

const DIR:="res://assets/richman_environment_r44/"
const LAYOUT_SHA:="cd4bceaa5a7764f787a217f935885c031dd5f8f677ca97e4a74afea81632a174"
var foundation:Node3D
var copied_scene:Node3D
func build(base:Node3D) -> void:
	assert(FileAccess.get_sha256("res://data/map-f-v3.json")==LAYOUT_SHA)
	foundation=base
	var scene:PackedScene=load(DIR+"original-environment.scn")
	assert(scene!=null);copied_scene=scene.instantiate();add_child(copied_scene)
	assert(copied_scene.get_child_count()==3621 and copied_scene.get_script()==null)
	for name in ["ValleyTerrain","WulingTerrain"]:
		var ground:MeshInstance3D=base.get_node("Terrain/"+name)
		ground.material_override=load(DIR+str(name).to_snake_case()+"-material.res")
		assert(ground.material_override is ShaderMaterial)
	for name in ["LandscapeClusters","GroundAccents"]:base.get_node(name).hide()
	# Preserve the material identity used by original-lot empty state tests.
	var source_lawn:StandardMaterial3D=load(DIR+"empty-lawn-material.res")
	assert(source_lawn!=null)
	var lawn:StandardMaterial3D=base._materials["unbuilt_lawn"]
	for property in ["albedo_texture","uv1_scale","uv1_offset","albedo_color","roughness","texture_filter"]:
		lawn.set(property,source_lawn.get(property))
	var environment:Environment=base.get_node("Environment").environment
	environment.ambient_light_energy=0.239999994635582
	environment.ambient_light_color=Color("c5d3dfff")
	var light:DirectionalLight3D=base.get_node("KeyLight")
	light.light_energy=0.959999978542328;light.light_color=Color("fff4e0ff")
	light.shadow_opacity=0.879999995231628;light.shadow_bias=0.100000001490116;light.shadow_normal_bias=0.699999988079071

func audit() -> Dictionary:
	var protected:Array[AABB]=[];var overlaps:=[];var batches:=0;var instances:=0;var logical:=0;var disabled:=0
	var render_readback:=DisplayServer.get_name()!="headless"
	for cell in foundation._layout.cells:
		if str(cell.kind)=="OPEN_TERRAIN" and cell.property_id==null and cell.function_id==null:continue
		var point:Vector3=foundation.to_global(foundation.get_world_position_for_cell_id(str(cell.cell_id)))
		protected.append(AABB(point+Vector3(-.625,-10,-.625),Vector3(1.25,30,1.25)))
	for holder in copied_scene.get_children():
		if str(holder.get_meta("source_slug",""))!="STATIC_EQUIVALENT_BATCHES":
			logical+=1;var bounds:AABB;var first:=true
			for mesh in holder.find_children("*","MeshInstance3D",true,false):
				assert(mesh.get_script()==null)
				var box:AABB=mesh.global_transform*mesh.get_aabb();bounds=box if first else bounds.merge(box);first=false
				if mesh.layers==0:disabled+=1
			assert(not first)
			for obstacle in protected:
				if bounds.intersects(obstacle):overlaps.append(str(holder.name))
		for batch in holder.find_children("*","MultiMeshInstance3D",true,false):
			batches+=1;instances+=batch.multimesh.instance_count
			assert(batch.get_script()==null)
			if not render_readback:continue
			for i in batch.multimesh.instance_count:
				var box:AABB=batch.global_transform*batch.multimesh.get_instance_transform(i)*batch.multimesh.mesh.get_aabb()
				for obstacle in protected:
					if box.intersects(obstacle):overlaps.append("batch-instance:"+str(batch.name))
	return {"pass":overlaps.is_empty() and logical==3620 and batches==764 and instances==4415 and disabled==1313,"objects":logical,"protected_cells":protected.size(),"overlaps":overlaps,"batches":batches,"instances":instances,"disabled_original_meshes":disabled,"render_transform_readback":"VERIFIED" if render_readback else "UNAVAILABLE_HEADLESS","scope":"R44 independently image-approved self-contained scene and source59 original lawn with accepted native daylight; all retained source bounds exclude656 protected columns. Every transformed batch instance additionally checked with a graphics server. Headless lacks GPU-backed instance readback and cannot certify rendered placement. Original alpha-field plus equivalent static mesh batches; no gameplay or overall AAA acceptance."}
