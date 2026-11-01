extends RefCounted
static func meshes(n:Node)->Array[MeshInstance3D]:
	var out:Array[MeshInstance3D]=[]
	if n is MeshInstance3D:out.append(n)
	for child in n.get_children():out.append_array(meshes(child))
	return out
static func apply(stage:Node3D,previous:Node3D,protected:Array,holes:Array)->Dictionary:
	var occupied:Array[Rect2]=[]
	var low_occupied:Array[Rect2]=[]
	var layer_helper=preload("res://scripts/scheme1_ak_dense_planting.gd")
	for m in meshes(stage)+meshes(previous):
		var b=m.global_transform*m.get_aabb();var r=Rect2(Vector2(b.position.x,b.position.z),Vector2(b.size.x,b.size.z))
		occupied.append(r.grow(.12) if String(m.name).contains("ALGardenWalk_") or String(m.name).contains("ApproachStep") else r)
		var low=layer_helper.low_rect(m,.55)
		if low!=null:low_occupied.append(low.grow(.12) if String(m.name).contains("ALGardenWalk_") or String(m.name).contains("ApproachStep") else low)
	var specs=[]
	for p in [Vector2(-36,-23.6),Vector2(-33,-23.9),Vector2(-36,-12.8)]:specs.append(["S1AK-mixed-green-broadleaf-native",p])
	for p in [Vector2(-36.9,-19.6),Vector2(-36.9,-18.4),Vector2(-31.4,-23.9),Vector2(-32,-14.5)]:specs.append(["S1AJ-layered-pine-native",p])
	for i in range(8):specs.append(["S1AK-layered-understory-cluster-native",Vector2(-36.3+(i%2)*1.0,-23.6+float(i/2)*2.0)])
	specs[11][1]=Vector2(-36.7,-12.6)
	specs[12][1]=Vector2(-35.1,-12.6)
	var offsets:Array[Vector2]=[]
	for x in range(-12,13):
		for z in range(-12,13):offsets.append(Vector2(x,z)*.25)
	offsets.sort_custom(func(a,b):return a.length_squared()<b.length_squared())
	var rows=[];var failures=[]
	for item in specs:
		var asset=load("res://assets/scheme1_candidates/"+str(item[0])+".glb").instantiate();stage.add_child(asset);asset.scale=Vector3.ONE*12
		var lo=Vector3(INF,INF,INF);var hi=Vector3(-INF,-INF,-INF)
		for m in meshes(asset):
			for v in m.mesh.get_faces():
				var p=stage.global_transform.affine_inverse()*(m.global_transform*v);lo=lo.min(p);hi=hi.max(p)
		var chosen:Variant=null
		for offset in offsets:
			var p:Vector2=item[1]+offset;var r=Rect2(Vector2(lo.x+p.x,lo.z+p.y),Vector2(hi.x-lo.x,hi.z-lo.z))
			if r.position.x< -38.3 or r.end.x> -29 or r.position.y< -24.99 or r.end.y> -11.5:continue
			var valid=true
			var reservations=low_occupied if String(item[0]).contains("understory") else occupied
			for reserved in reservations+protected+holes:
				if r.intersects(reserved):valid=false;break
			if valid:chosen=p;occupied.append(r.grow(.04));break
		var position:Vector2=item[1] if chosen==null else chosen
		asset.position=Vector3(position.x-stage.global_position.x,-lo.y,position.y-stage.global_position.z)
		asset.name="AL_Garden_"+str(rows.size())+"_"+str(item[0])
		for m in meshes(asset):
			var low=layer_helper.low_rect(m,.55)
			if low!=null:low_occupied.append(low.grow(.04))
		if chosen==null:failures.append({"unplaced":str(item[0]),"desired":[position.x,position.y]})
		rows.append({"asset":str(item[0]),"position":[asset.global_position.x,asset.global_position.y,asset.global_position.z],"placed":chosen!=null})
	return {"placements":rows,"failures":failures,"scope":"15 complete native forest/understory objects, explicit north/south broadleaf beds and bounded3m packing inside original map frame, native dimensions retained, full footprints avoid old scenery/protected/canal/path. Failed objects remain visible and fail result. Ground and source density/art acceptance separate."}
