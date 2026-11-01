extends Node3D

## Public-state presentation only. Ground portraits never float or change cells
## to avoid HUD; only the readable text badge may choose a nearby screen slot.
const Portraits = preload("res://scripts/map_f_divine_portraits.gd")
const Cull = preload("res://scripts/map_f_label_deoverlap.gd")
var base: Node3D
var players: Node3D
var focus_marker: Node3D
var hud_obstacles: Array[Rect2] = []
var _entities: Dictionary = {}
var _nodes: Dictionary = {}
var _screen_occupied: Array[Rect2] = []
var _ground_textures:Dictionary={}
var _connector_material:StandardMaterial3D
var _last_layout_context:Array=[]

func _ready() -> void:
	# Pawn tweens run after idle processing. Synchronize presentation once more
	# immediately before drawing, so ground decals use the rendered pawn pose.
	RenderingServer.frame_pre_draw.connect(_sync_render_pose)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_sync_render_pose):RenderingServer.frame_pre_draw.disconnect(_sync_render_pose)

func _sync_render_pose() -> void:
	_process(0)

func _ground_texture(profile:String) -> Texture2D:
	if _ground_textures.has(profile):return _ground_textures[profile]
	var source:=Portraits.deity_portrait(profile)
	if source==null:return null
	# Receding ground planes need mipmaps; keep the original portrait pixels.
	var bitmap:=source.get_image()
	if bitmap==null or bitmap.is_empty():return source
	if bitmap.is_compressed():bitmap.decompress()
	bitmap.generate_mipmaps()
	var texture:=ImageTexture.create_from_image(bitmap);_ground_textures[profile]=texture
	return texture

func set_entities(entities: Dictionary) -> void:
	if entities == _entities: return
	var arrivals: Array[String] = []
	_entities = entities.duplicate(true)
	for id in _nodes.keys():
		if not entities.has(id) or bool(entities[id].get("retired",false)):
			var old: Node = _nodes[id]
			# Only an explicit retirement plays departure; scene resets stay quiet.
			if entities.has(id) and bool(entities[id].get("retired", false)) and old is Node3D and old.visible:
				var profile: String = str(old.get_meta("profile", ""))
				var colour := Color("edc768") if profile in ["WEALTH", "FORTUNE", "LAND", "MARTIAL"] else Color("a8cedd")
				preload("res://scripts/map_f_world_effects.gd").divine_departure(self, old.global_position, colour)
			remove_child(old); old.queue_free(); _nodes.erase(id)
	for id in entities:
		var entity: Dictionary = entities[id]
		if bool(entity.get("retired",false)): continue
		if not _nodes.has(id):
			arrivals.append(str(id))
			var node := Node3D.new(); node.name = "Divine_"+str(id).replace(":","_")
			node.set_meta("entity_id",str(id)); node.set_meta("presentation_only",true)
			add_child(node); _nodes[id]=node
			var border:=MeshInstance3D.new();border.name="GroundPortraitBorder"
			var backing:=PlaneMesh.new();backing.size=Vector2(1.26,1.26);border.mesh=backing
			var edge:=StandardMaterial3D.new();edge.albedo_color=Color("d7aa4a");edge.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			border.material_override=edge;border.position.y=.135;border.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(border)
			var face:=MeshInstance3D.new();face.name="Portrait"
			var plane:=PlaneMesh.new();plane.size=Vector2(1.15,1.15);face.mesh=plane
			face.position.y=.15;face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(face)
			var label:=Label3D.new();label.name="Identity";label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			label.font_size=64;label.pixel_size=.0072;label.outline_size=12
			label.modulate=Color("fff4ce");label.outline_modulate=Color("183039");label.no_depth_test=true
			node.add_child(label)
			var connector:=MeshInstance3D.new();connector.name="NameConnector";connector.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(connector)
		var node:Node3D=_nodes[id]
		var profile:=str(entity.get("profile_id",""))
		var material:=StandardMaterial3D.new()
		material.albedo_texture=_ground_texture(profile)
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold=.03
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
		# Depth stays enabled: this is actually on the road, not a floating overlay.
		material.no_depth_test=false
		node.get_node("Portrait").material_override=material
		var attached:=int(entity.get("attached_seat",-1))>=0
		var label:Label3D=node.get_node("Identity")
		label.text="%s\n%s%s" % [Portraits.card_title(profile),Portraits.display_name(profile)," · 同行" if attached else ""]
		if attached:
			label.text += "\n" + Portraits.countdown(int(entity.get("remaining_move_gates", 0)))
		node.set_meta("profile",profile)
	_process(0)
	for arrival in arrivals:
		var visitor := _nodes[arrival] as Node3D
		if visitor.visible:
			var profile: String = str(_entities[arrival].get("profile_id", ""))
			var colour := Color("edc768") if profile in ["WEALTH", "FORTUNE", "LAND", "MARTIAL"] else Color("a8cedd")
			preload("res://scripts/map_f_world_effects.gd").divine_arrival(self, visitor.global_position, colour)

func _process(_delta:float) -> void:
	if base==null:return
	# Synchronize portraits on every call, including immediately before draw.
	# A stable camera/entity/HUD context can reuse already validated label slots.
	var camera:Camera3D=base.get_node_or_null("MapCamera")
	var context:Array=[hud_obstacles.duplicate()]
	if camera!=null:
		context.append_array([camera.global_transform,camera.projection,camera.size,camera.fov,camera.near,camera.far,camera.h_offset,camera.v_offset,camera.keep_aspect,camera.get_viewport().get_visible_rect()])
	for id in _nodes:
		var entity:Dictionary=_entities[id];var node:Node3D=_nodes[id]
		var seat:=int(entity.get("attached_seat",-1))
		if seat>=0:
			node.visible=players!=null and seat<players.get_child_count()
			if node.visible:
				var actor:Node3D=players.get_child(seat)
				node.global_position=Vector3(actor.global_position.x,0,actor.global_position.z)+Vector3(.70,0,.60)
		else:
			var cell:=str(entity.get("road_cell_id",""));node.visible=not cell.is_empty()
			if node.visible:node.global_position=base.to_global(base.get_world_position_for_cell_id(cell))
		var label:Label3D=node.get_node("Identity")
		context.append_array([id,seat,node.visible,node.global_position,label.text,label.get_aabb(),label.font_size,label.pixel_size])
	if players!=null:
		for actor in players.get_children():
			if actor is Node3D:context.append_array([actor.visible,actor.global_position])
	if context==_last_layout_context:return
	_last_layout_context=context.duplicate(true)
	_screen_occupied.clear()
	for attached in [true,false]:
		for id in _nodes:
			var entity:Dictionary=_entities[id]
			var node:Node3D=_nodes[id]
			var seat:=int(entity.get("attached_seat",-1))
			if (seat>=0)!=attached:continue
			if attached:
				node.visible=players!=null and seat<players.get_child_count()
				if node.visible:
					var actor:Node3D=players.get_child(seat)
					node.global_position=Vector3(actor.global_position.x,.0,actor.global_position.z)+Vector3(.70,0,.60)
			else:
				var cell:=str(entity.get("road_cell_id",""))
				node.visible=not cell.is_empty()
				if node.visible:node.global_position=base.to_global(base.get_world_position_for_cell_id(cell))
			if node.visible:_layout_name(node)

func _billboard_rect(label:Label3D,camera:Camera3D) -> Rect2:
	var box:=label.get_aabb()
	var center:=label.global_position+camera.global_basis.x*box.get_center().x+camera.global_basis.y*box.get_center().y
	var top:=camera.unproject_position(center-camera.global_basis.x*box.size.x*.5+camera.global_basis.y*box.size.y*.5)
	var bottom:=camera.unproject_position(center+camera.global_basis.x*box.size.x*.5-camera.global_basis.y*box.size.y*.5)
	return Rect2(top,bottom-top).abs()

func _layout_name(node:Node3D) -> void:
	var camera:=base.get_node_or_null("MapCamera") as Camera3D
	var label:=node.get_node("Identity") as Label3D
	var connector:=node.get_node("NameConnector") as MeshInstance3D
	connector.hide()
	label.position=Vector3(0,.28,-.90)
	if camera==null or camera.is_position_behind(node.global_position):label.hide();return
	var original:=camera.unproject_position(label.global_position)
	var depth:=-camera.to_local(label.global_position).z
	var anchor:=camera.unproject_position(node.global_position+Vector3(0,.17,0))
	var group:=_billboard_rect(label,camera)
	var shifts:=[Vector2.ZERO,Vector2(0,-60),Vector2(90,-40),Vector2(-90,-40),Vector2(0,60),Vector2(0,-120),Vector2(140,-100),Vector2(-140,-100),Vector2(0,120),Vector2(180,0),Vector2(-180,0),Vector2(180,100),Vector2(-180,100),Vector2(0,-200)]
	for y in range(-320,241,70):
		for x in range(-350,351,70):shifts.append(Vector2(x,y))
	# Prefer the previous legal relative slot during movement, avoiding needless
	# jumps while retaining exact HUD/pawn/name collision tests each frame.
	var previous:Vector2=node.get_meta("name_slot",Vector2.ZERO)
	if not shifts.has(previous):shifts.append(previous)
	var boxes:Array[Rect2]=[];var priorities:Array[float]=[]
	for shift in shifts:
		var box:=Rect2(group.position+shift,group.size)
		boxes.append(box);priorities.append(-_slot_cost(box,anchor))
	var obstacles:Array[Rect2]=hud_obstacles.duplicate();obstacles.append_array(_screen_occupied)
	if players!=null:
		for actor in players.get_children():
			if actor is Node3D and actor.visible:
				var head:=camera.unproject_position(actor.global_position+Vector3(0,1.15,0))
				obstacles.append(Rect2(head-Vector2(28,20),Vector2(56,75)))
	var legal:=Cull.visible_indices(boxes,priorities,camera.get_viewport().get_visible_rect().grow(-8),obstacles,4)
	label.visible=not legal.is_empty()
	if legal.is_empty():return
	# The shared culler returns accepted original indices in index order.
	# Select the strongest scalar priority explicitly after geometric culling.
	var best:int=legal[0]
	for index in legal:
		if priorities[index]>priorities[best]:best=index
	var chosen:Vector2=shifts[best]
	var prior_boxes:Array[Rect2]=[Rect2(group.position+previous,group.size)]
	var prior_priority:Array[float]=[0.0]
	var prior_legal:=Cull.visible_indices(prior_boxes,prior_priority,camera.get_viewport().get_visible_rect().grow(-8),obstacles,4)
	if not prior_legal.is_empty() and _slot_cost(prior_boxes[0],anchor)<=_slot_cost(Rect2(group.position+chosen,group.size),anchor)+45.0:chosen=previous
	label.global_position=camera.project_position(original+chosen,depth)
	node.set_meta("name_slot",chosen)
	var rect:=_billboard_rect(label,camera)
	_screen_occupied.append(rect)
	var origin:=camera.unproject_position(node.global_position+Vector3(0,.17,0))
	var end:=Vector2(clampf(origin.x,rect.position.x,rect.end.x),clampf(origin.y,rect.position.y,rect.end.y))
	if origin.distance_to(end)<30.0:return
	var start:=origin+origin.direction_to(end)*25.0
	for hud in hud_obstacles:
		for i in range(17):
			if hud.has_point(start.lerp(end,float(i)/16.0)):return
	var old_points:Array=node.get_meta("connector_points",[])
	if old_points.size()==2 and old_points[0].distance_to(start)<.1 and old_points[1].distance_to(end)<.1:
		connector.show();return
	var perpendicular:=Vector2(-(end-start).y,(end-start).x).normalized()*1.2
	var vertices:=[start-perpendicular,start+perpendicular,end+perpendicular,end-perpendicular]
	if _connector_material==null:
		_connector_material=StandardMaterial3D.new();_connector_material.albedo_color=Color("e7c870");_connector_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;_connector_material.no_depth_test=true;_connector_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var line:=ImmediateMesh.new();line.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_connector_material)
	for index in [0,1,2,0,2,3]:line.surface_add_vertex(node.to_local(camera.project_position(vertices[index],depth)))
	line.surface_end();connector.mesh=line;connector.show()
	node.set_meta("connector_points",[start,end])
	node.set_meta("connector_length_px",start.distance_to(end))

func _slot_cost(rect:Rect2,anchor:Vector2) -> float:
	var edge:=Vector2(clampf(anchor.x,rect.position.x,rect.end.x),clampf(anchor.y,rect.position.y,rect.end.y))
	return edge.distance_to(anchor)+rect.get_center().distance_to(anchor)*.08

func get_visible_entity_ids() -> Array:return _nodes.keys()
func get_attachment_screen_rects() -> Array[Rect2]:return _visible_label_screen_rects(true)
func get_visible_label_screen_rects() -> Array[Rect2]:return _visible_label_screen_rects(false)

func _visible_label_screen_rects(only_attached:bool) -> Array[Rect2]:
	var result:Array[Rect2]=[]
	if base==null:return result
	var camera:=base.get_node_or_null("MapCamera") as Camera3D
	if camera==null:return result
	for id in _nodes:
		if only_attached and int(_entities[id].get("attached_seat",-1))<0:continue
		var node:Node3D=_nodes[id]
		var label:=node.get_node("Identity") as Label3D
		if node.is_visible_in_tree() and label.is_visible_in_tree():result.append(_billboard_rect(label,camera))
	return result

func present_confirmed_step(seat:int,cell:String,receipts:Array) -> void:
	for receipt in receipts:
		if str(receipt.get("kind",""))!="ATTACHED" or int(receipt.get("seat",-1))!=seat:continue
		var id:=str(receipt.get("entity_id",""))
		if not _entities.has(id):continue
		var visitor:Dictionary=_entities[id]
		if bool(visitor.get("retired",false)) or int(visitor.get("attached_seat",-1))>=0 or str(visitor.get("road_cell_id",""))!=cell:continue
		var staged:=_entities.duplicate(true)
		for existing in staged.values():
			if int(existing.get("attached_seat",-1))==seat:existing["retired"]=true
		staged[id]["attached_seat"]=seat;staged[id]["road_cell_id"]=""
		staged[id]["remaining_move_gates"]=int(receipt.get("remaining_move_gates",3))
		set_entities(staged)
