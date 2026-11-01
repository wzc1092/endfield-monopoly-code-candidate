extends RefCounted

## Whole workshop moves into a fully rebuilt service excavation.
static func build(bridge: Node3D, earth: Dictionary) -> void:
	var helper = preload("res://scripts/scheme1_ak_excavation.gd")
	var holes: Array[Rect2] = [Rect2(19.3,-24.6,4.4,3.2), Rect2(20.95,-21.4,1.1,1.0)]
	var originals: Array = earth.node.find_children("*", "MeshInstance3D", true, false)
	var replacements := Node3D.new()
	replacements.name = "NorthWorkshopExcavatedServiceGround"
	earth.node.add_child(replacements)
	for raw in originals:
		var source := raw as MeshInstance3D
		if not source.is_visible_in_tree() or not source.mesh is BoxMesh:
			continue
		var bounds: AABB = source.global_transform * source.get_aabb()
		var rect := Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
		if not rect.intersects(holes[0]) and not rect.intersects(holes[1]):
			continue
		var pieces: Array[Rect2] = [rect]
		for hole in holes:
			var next: Array[Rect2] = []
			for piece in pieces:
				next.append_array(helper.cut(piece,hole))
			pieces = next
		source.hide()
		for piece in pieces:
			helper.patch(replacements,piece,bounds.get_center().y,bounds.size.y,source.material_override,"CompleteWorkshopTerrainReplacement")
	var bearing: Material = preload("res://scripts/map_f_western_waterfront.gd").material(Color("66756b"))
	for hole in holes:
		helper.patch(replacements,hole,-1.355,0.73,bearing,"CompleteDeepWorkshopBearing")
	preload("res://scripts/map_f_western_waterfront.gd").asset(bridge,"res://assets/environment/north_sunken_workshop/north_sunken_workshop.tscn",Vector3(21.5,-0.09,-23),0,false)
