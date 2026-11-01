extends RefCounted
static func meshes(n:Node)->Array[MeshInstance3D]:
	var out:Array[MeshInstance3D]=[]
	if n is MeshInstance3D:out.append(n)
	for c in n.get_children():out.append_array(meshes(c))
	return out
static func clip_y(poly:Array,level:float,below:bool)->Array:
	var out:Array=[]
	for i in range(poly.size()):
		var a:Vector3=poly[i];var b:Vector3=poly[(i+1)%poly.size()];var inside_a=a.y<=level if below else a.y>=level;var inside_b=b.y<=level if below else b.y>=level
		if inside_a:out.append(a)
		if inside_a!=inside_b:out.append(a.lerp(b,(level-a.y)/(b.y-a.y)))
	return out
static func low_rect(m:MeshInstance3D,top:float)->Variant:
	var low=Vector2(INF,INF);var high=Vector2(-INF,-INF);var faces=m.mesh.get_faces()
	for i in range(0,faces.size(),3):
		var poly=clip_y([m.global_transform*faces[i],m.global_transform*faces[i+1],m.global_transform*faces[i+2]],-.091,false)
		if poly.is_empty():continue
		poly=clip_y(poly,top,true)
		for p in poly:low=low.min(Vector2(p.x,p.z));high=high.max(Vector2(p.x,p.z))
	return null if not is_finite(low.x) else Rect2(low,high-low)
static func apply(stage:Node3D,previous:Node3D,protected:Array,holes:Array)->Dictionary:
	var all=meshes(stage);var full:Array[Rect2]=[];var low:Array[Rect2]=[]
	for m in meshes(previous):
		var b=m.global_transform*m.get_aabb();full.append(Rect2(Vector2(b.position.x,b.position.z),Vector2(b.size.x,b.size.z)))
	low.append_array(full)
	for m in all:
		var b=m.global_transform*m.get_aabb();var rect=Rect2(Vector2(b.position.x,b.position.z),Vector2(b.size.x,b.size.z))
		if String(m.name).contains("ReferenceGardenWalkway"):low.append(rect.grow(.22));full.append(rect.grow(.22));continue
		var sliced=low_rect(m,.55)
		if sliced!=null:low.append(sliced)
		var parent=m.get_parent();var garden_object=false
		while parent!=stage and parent!=null:
			if String(parent.name).begins_with("AK_Garden_"):garden_object=true;break
			parent=parent.get_parent()
		if garden_object:
			if sliced!=null:full.append(sliced)
		else:full.append(rect)
	var specifications=[["multi-stem-purple-flowering-tree-native",Vector2(-29,-24.1)],["multi-stem-purple-flowering-tree-native",Vector2(-8.4,-20)]]
	for i in range(20):specifications.append(["layered-understory-cluster-native",Vector2(-28.4+(i%5)*2.7,-23.4-float(i/5)*-1.8)])
	for change in [[6,Vector2(-26.4,-22.7)],[11,Vector2(-27.8,-22.6)],[21,Vector2(-10.5,-20.6)]]:specifications[change[0]][1]=change[1]
	var offsets:Array[Vector2]=[]
	for x in range(-8,9):
		for z in range(-8,9):offsets.append(Vector2(x,z)*.4)
	offsets.sort_custom(func(a,b):return a.length_squared()<b.length_squared())
	var rows:Array=[];var failures:Array=[];var added:Array[Rect2]=[]
	for item in specifications:
		var asset=load("res://assets/scheme1_candidates/S1AK-"+item[0]+".glb").instantiate();stage.add_child(asset);asset.scale=Vector3.ONE*12;asset.name="AK_Dense_"+str(rows.size())+"_"+item[0]
		var bounds:AABB;var first=true
		for m in meshes(asset):
			for v in m.mesh.get_faces():
				var p=m.global_transform*v;bounds=AABB(p,Vector3.ZERO) if first else bounds.expand(p);first=false
		var choices=full if item[0].contains("tree") else low;var chosen:Variant=null
		for offset in offsets:
			var p:Vector2=item[1]+offset;var rect=Rect2(Vector2(bounds.position.x+p.x,bounds.position.z+p.y),Vector2(bounds.size.x,bounds.size.z))
			if rect.position.x< -30 or rect.end.x> -7.5 or rect.position.y< -24.9 or rect.end.y> -14:continue
			var valid=true
			for reserved in protected+holes+choices+added:
				if rect.intersects(reserved):valid=false;break
			if valid:chosen=p;added.append(rect.grow(.03));break
		if chosen==null:failures.append({"unplaced":item[0],"desired":str(item[1])});chosen=item[1]
		asset.position=Vector3(chosen.x,-.09-bounds.position.y,chosen.y);rows.append({"name":asset.name,"asset":item[0],"position":[asset.position.x,asset.position.y,asset.position.z]})
	return {"placements":rows,"failures":failures,"low_body_height_world_m":.55,"scope":"22complete native plants at native size,26old objects preserved. Readonly triangle height clipping used only for low-body collision analysis, no scenery geometry removed. Protected cells, holes, previous full bounds and paths+.22m preserved. New tall trees use full bounds; understory uses actual-.091..+.55m existing body envelope. Actual grounding/visual density separate."}
