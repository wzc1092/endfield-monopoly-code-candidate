extends RefCounted
static func meshes(n:Node)->Array[MeshInstance3D]:
	var out:Array[MeshInstance3D]=[]
	if n is MeshInstance3D:out.append(n)
	for c in n.get_children():out.append_array(meshes(c))
	return out
static func apply(stage:Node3D,previous:Node3D,protected:Array,dense:bool=false)->Dictionary:
	var occupied:Array[Rect2]=[]
	var has_paths=false
	for m in meshes(stage)+meshes(previous):
		var b=m.global_transform*m.get_aabb();var rect=Rect2(Vector2(b.position.x,b.position.z),Vector2(b.size.x,b.size.z))
		occupied.append(rect.grow(.22) if String(m.name).contains("ReferenceGardenWalkway") else rect)
		if String(m.name).contains("ReferenceGardenWalkway"):has_paths=true
	var specifications=[
		["S1AK-mixed-green-broadleaf-native",Vector2(-26,-22)], ["S1AK-mixed-green-broadleaf-native",Vector2(-24,-18)], ["S1AK-mixed-green-broadleaf-native",Vector2(-20,-17)],
		["S1AI-autumn-branch-tree-native",Vector2(-27,-19)], ["S1AI-autumn-branch-tree-native",Vector2(-22,-17)], ["S1AI-autumn-branch-tree-native",Vector2(-17,-17)],
		["S1AJ-layered-pine-native",Vector2(-25,-23)], ["S1AJ-layered-pine-native",Vector2(-24,-20)], ["S1AJ-layered-pine-native",Vector2(-16,-16)],
		["S1AJ-source-rock-76-capped-r1",Vector2(-9,-22)], ["S1AJ-source-rock-76-capped-r1",Vector2(-15,-18)], ["S1AJ-source-rock-76-capped-r1",Vector2(-21,-19)],
		["S1AJ-wide-planted-bed-native",Vector2(-19,-19)], ["S1AJ-square-planted-bed-native",Vector2(-25,-16)]]
	for i in range(12):specifications.append(["S1AK-purple-flowering-shrub-native",Vector2(-26+(i%6)*1.65,-16.25-float(i/6)*2.2)])
	# Southern candidate for this complete shrub had no legal footprint within
	# the bounded neighborhood. Relocate its intended bed to west forest margin.
	specifications[18][1]=Vector2(-28,-21)
	if has_paths:
		# Preserve whole objects while moving blocked intended beds/trees to the
		# west woodland and upper garden margin, rather than reducing footprints.
		for change in [[4,Vector2(-28.5,-20)],[8,Vector2(-28.5,-23)],[12,Vector2(-27,-24.1)],[17,Vector2(-29,-18.5)],[19,Vector2(-8.4,-20)],[22,Vector2(-22.5,-24.1)],[23,Vector2(-29,-22)],[25,Vector2(-8.3,-16.8)]]:specifications[change[0]][1]=change[1]
		if dense:specifications[19][1]=Vector2(-8.4,-24.2)
	var rows:Array=[];var failures:Array=[]
	for item in specifications:
		var asset=load("res://assets/scheme1_candidates/"+item[0]+".glb").instantiate();stage.add_child(asset);asset.scale=Vector3.ONE*12
		var bounds:AABB;var first=true
		for m in meshes(asset):
			for vertex in m.mesh.get_faces():
				var point=m.global_transform*vertex
				bounds=AABB(point,Vector3.ZERO) if first else bounds.expand(point);first=false
		var offsets:Array[Vector2]=[]
		for ix in range(-6,7):
			for iz in range(-6,7):offsets.append(Vector2(ix,iz)*.5)
		offsets.sort_custom(func(a,b):return a.length_squared()<b.length_squared())
		var chosen:Variant=null
		for offset in offsets:
			var p:Vector2=item[1]+offset;var rect=Rect2(Vector2(bounds.position.x+p.x,bounds.position.z+p.y),Vector2(bounds.size.x,bounds.size.z))
			if rect.position.x< -30 or rect.end.x> -7.5 or rect.position.y< -24.9 or rect.end.y> -14:continue
			var valid=true
			for reserved in protected+occupied:
				if rect.intersects(reserved):valid=false;break
			if valid:chosen=p;occupied.append(rect.grow(.04));break
		if chosen==null:
			failures.append({"unplaced_complete_asset":item[0],"desired":str(item[1])});asset.position=Vector3(item[1].x,-.09-bounds.position.y,item[1].y)
		else:asset.position=Vector3(chosen.x,-.09-bounds.position.y,chosen.y)
		asset.name="AK_Garden_"+str(rows.size())+"_"+item[0]
		rows.append({"asset":item[0],"position":[asset.position.x,asset.position.y,asset.position.z],"desired":str(item[1]),"placed":chosen!=null,"ground_lowest_y":-.09})
	return {"placements":rows,"failures":failures,"scope":"Complete native/reference garden assets positioned within bounded three metre neighborhood, native sizes unchanged. No source clipping/hidden failed asset; failed placement remains visible and fails result. Full object bbox avoids protected/previous/current assets. Actual ground rays/art separate."}
