extends RefCounted
# Explicit candidate terrain reconstruction around a complete basin, no source
# object clipping and no edits to formal map/gameplay data.
static func cut(rect:Rect2,hole:Rect2)->Array[Rect2]:
	if not rect.intersects(hole):return [rect]
	var overlap=rect.intersection(hole);var pieces:Array[Rect2]=[]
	for part in [Rect2(rect.position,Vector2(overlap.position.x-rect.position.x,rect.size.y)),Rect2(Vector2(overlap.end.x,rect.position.y),Vector2(rect.end.x-overlap.end.x,rect.size.y)),Rect2(Vector2(overlap.position.x,rect.position.y),Vector2(overlap.size.x,overlap.position.y-rect.position.y)),Rect2(Vector2(overlap.position.x,overlap.end.y),Vector2(overlap.size.x,rect.end.y-overlap.end.y))]:
		if part.size.x>.0001 and part.size.y>.0001:pieces.append(part)
	return pieces
static func patch(parent:Node3D,rect:Rect2,y:float,depth:float,material:Material,label:String)->void:
	var o=MeshInstance3D.new();o.name=label;var box=BoxMesh.new();box.size=Vector3(rect.size.x,depth,rect.size.y);o.mesh=box;o.position=Vector3(rect.get_center().x,y,rect.get_center().y);o.material_override=material;o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(o)
static func apply(bridge:MapFVisualBridge,centre:Vector2=Vector2(-12.125,-17.75),upper_pool:bool=false)->Dictionary:
	var terrain=bridge._base.get_node("Terrain");var west=terrain.get_node("ValleyTerrain") as MeshInstance3D;var foundation=terrain.get_node("IslandFoundation") as MeshInstance3D
	var holes:Array[Rect2]=[Rect2(centre+Vector2(-2.615,-2.015),Vector2(5.23,3.33)),Rect2(centre+Vector2(-.915,1.315),Vector2(3.53,.70))]
	if upper_pool:holes.append(Rect2(Vector2(-8.43,-22.75)-Vector2(.785,.685),Vector2(1.57,1.37)))
	var group=Node3D.new();group.name="AK_ExplicitExcavatedTerrain";terrain.add_child(group)
	var sea=terrain.get_node("SurroundingWater") as MeshInstance3D
	for source in [west,foundation,sea]:
		var bounds=source.global_transform*source.get_aabb();var parts:Array[Rect2]=[Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))]
		for hole in holes:
			var next:Array[Rect2]=[]
			for rect in parts:next.append_array(cut(rect,hole))
			parts=next
		source.hide()
		for rect in parts:patch(group,rect,source.position.y,bounds.size.y,source.material_override,"AK_TerrainSurface" if source==west else ("AK_IslandFoundation" if source==foundation else "AK_SeaOutsideBasin"))
	# Ground-level basin offset -.09 plus native floor lower face -.90.
	var mat=StandardMaterial3D.new();mat.albedo_color=Color(.35,.39,.36);mat.roughness=.95
	patch(group,Rect2(centre-Vector2(2.615,2.015),Vector2(5.23,4.03)),-1.065,.15,mat,"AK_CompleteBasinBearingFoundation")
	if upper_pool:patch(group,holes[-1],-.805,.15,mat,"AK_UpperPoolCompleteBearingFoundation")
	return {"node":group,"holes":holes,"scope":"Candidate west terrain and island foundation explicitly rebuilt around L-shaped complete basin; source assets and gameplay unchanged."}
