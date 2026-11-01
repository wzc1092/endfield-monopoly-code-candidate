extends RefCounted
## Decorative modules only; immutable catalog occupancy is always authoritative.
const CATALOG := "res://data/asset7_environment.json"
static func build(base: Node3D, host: Node3D) -> Dictionary:
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	var protected: Array[Rect2] = []
	for cell in base._layout.cells:
		if str(cell.kind) == "OPEN_TERRAIN": continue
		var world: Vector3 = base._world_for_cell(cell)
		protected.append(Rect2(Vector2(world.x,world.z)-Vector2.ONE*.65,Vector2.ONE*1.3))
	var used: Array[Rect2] = []
	for existing in host.get_children():
		var radius := 3.08 if str(existing.name).begins_with("Landmark") else 1.5
		used.append(Rect2(Vector2(existing.position.x,existing.position.z)-Vector2.ONE*radius,Vector2.ONE*2.0*radius))
	var records: Array = []
	var missing: Array[String] = []
	var module_index := 0
	var anchors := _street_anchors(base)
	for item in rows:
		module_index += 1
		var scene := load(str(item.lod0)) as PackedScene
		if scene == null:
			missing.append(str(item.asset_id)); continue
		var bmin := Vector3(float(item.minimum[0]),float(item.minimum[1]),float(item.minimum[2]))
		var bsize := Vector3(float(item.maximum[0]),float(item.maximum[1]),float(item.maximum[2])) - bmin
		var placed := false
		var candidates: Array = Array(anchors[str(item.region)]).duplicate()
		var desired_row := 2 + posmod(module_index * 7, 29)
		candidates.sort_custom(func(a, b):
			var score_a := absf(float(a.distance) - 2.5) + absf(float(a.y - desired_row)) * .14
			var score_b := absf(float(b.distance) - 2.5) + absf(float(b.y - desired_row)) * .14
			if not is_equal_approx(score_a, score_b): return score_a < score_b
			if a.y != b.y: return a.y < b.y
			return a.x < b.x)
		# Prefer useful street margins, with the same protected/used envelopes.
		# Every candidate remains an existing OPEN_TERRAIN cell.
		for candidate in candidates:
			var y := int(candidate.y)
			var x := int(candidate.x)
			var world: Vector3 = base._world_for_cell({"col":x,"row":y})
			var rect := Rect2(Vector2(world.x+bmin.x,world.z+bmin.z),Vector2(bsize.x,bsize.z)).grow(.18)
			if not base._ground_rect_clear(rect,protected) or not base._ground_rect_clear(rect,used): continue
			var node := Node3D.new()
			node.name = "Asset7_" + str(item.asset_id)
			node.position = world + Vector3(0, -.02-bmin.y,0)
			node.set_meta("scenic_only",true)
			node.set_meta("asset7_environment",item.duplicate(true))
			node.set_meta("grid_center",Vector2i(x,y))
			var near_model := scene.instantiate() as Node3D
			near_model.name = "LOD0"
			node.add_child(near_model)
			var far_scene := load(str(item.lod1)) as PackedScene
			if far_scene == null: missing.append(str(item.asset_id)+":lod1")
			else:
				var far_model := far_scene.instantiate() as Node3D
				far_model.name = "LOD1"
				far_model.hide()
				node.add_child(far_model)
			host.add_child(node)
			used.append(rect.grow(.12))
			records.append({"asset_id":item.asset_id,"path":item.lod0,"position":[node.position.x,node.position.y,node.position.z],"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"protected_overlap":false})
			placed = true
			break
		if not placed: missing.append(str(item.asset_id))
	return {"placed":records.size(),"records":records,"missing":missing,"mutates_gameplay":false}

static func _street_anchors(base: Node3D) -> Dictionary:
	var result := {"VALLEY_IV":[], "WULING":[]}
	var roads: Array[Vector2] = []
	for cell in base._layout.cells:
		if bool(cell.get("walkable", false)):
			roads.append(Vector2(float(cell.col), float(cell.row)))
	for cell in base._layout.cells:
		var x := int(cell.col); var y := int(cell.row)
		if str(cell.kind) != "OPEN_TERRAIN" or y < 2 or y > 30: continue
		if not ((x >= 2 and x < 26) or (x >= 29 and x < 52)): continue
		var point := Vector2(x,y)
		var distance_squared := INF
		for road in roads: distance_squared = minf(distance_squared, point.distance_squared_to(road))
		var region := "VALLEY_IV" if x < 27 else "WULING"
		result[region].append({"x":x,"y":y,"distance":sqrt(distance_squared)*base.CELL_SIZE})
	return result
