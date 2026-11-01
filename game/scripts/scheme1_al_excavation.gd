extends RefCounted
static func apply(earth:Dictionary,centre:Vector2)->Dictionary:
	var helper=preload("res://scripts/scheme1_ak_excavation.gd")
	var hole=Rect2(centre-Vector2(1.93,3.60),Vector2(3.86,7.20))
	var holes:Array[Rect2]=[Rect2(centre+Vector2(-1.93,-3.60),Vector2(3.86,1.88)),Rect2(centre+Vector2(-1.83,-1.72),Vector2(3.66,3.44)),Rect2(centre+Vector2(-1.93,1.72),Vector2(3.86,1.88))]
	var group=Node3D.new();group.name="AL_ExplicitCanalExcavation";earth.node.add_child(group)
	var originals=earth.node.find_children("*","MeshInstance3D",true,false)
	for source in originals:
		if not source.is_visible_in_tree() or not source.mesh is BoxMesh:continue
		var bounds=source.global_transform*source.get_aabb();var rect=Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
		if not rect.intersects(hole):continue
		source.hide()
		var pieces:Array[Rect2]=[rect]
		for opening in holes:
			var next:Array[Rect2]=[]
			for piece in pieces:next.append_array(helper.cut(piece,opening))
			pieces=next
		for piece in pieces:helper.patch(group,piece,bounds.get_center().y,bounds.size.y,source.material_override,"AL_OutsideCanal_"+str(source.name))
	var mat=StandardMaterial3D.new();mat.albedo_color=Color(.35,.39,.36);mat.roughness=.95
	helper.patch(group,hole,-.995,.15,mat,"AL_CompleteCanalBearingFoundation")
	return {"node":group,"holes":holes,"scope":"Existing candidate ground/foundation/sea patches rebuilt around actual folded coping outline, retaining ground beside narrower centre banks. Full foundation top -.92 meets native bed bottom -.83 plus ground offset -.09. Source scenery not cut."}
