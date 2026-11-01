extends RefCounted
## Street-side compositions reuse approved scenic meshes. No lot or road writes.
const CATALOG := "res://data/asset7_environment.json"
const RECIPES := {
	"VALLEY_IV": [
		["ASSET6-04-010", Vector3(-1.08, 0, .20), 3.0],
		["ASSET6-04-010", Vector3(-.10, 0, .20), 2.5],
		["ASSET6-04-018", Vector3(.98, 0, -.18), 2.0],
		["ASSET6-04-016", Vector3(.35, 0, .72), 2.0],
		["ASSET6-04-009", Vector3(-1.13, 0, -.50), 3.0],
	],
	"WULING": [
		["WL_ENV_016", Vector3(-1.05, 0, .14), 1.8],
		["WL_ENV_013", Vector3(.06, 0, .16), 1.8],
		["WL_ENV_009", Vector3(1.23, 0, -.17), 1.7],
		["WL_ENV_015", Vector3(.08, .315, .18), 1.8],
	],
}

static func build(base: Node3D, host: Node3D, blocked: Array[Rect2]) -> Dictionary:
	var catalog := {}
	for item in JSON.parse_string(FileAccess.get_file_as_string(CATALOG)):
		catalog[str(item.asset_id)] = item
	var roads := {}
	for cell in base._layout.cells:
		if bool(cell.get("walkable", false)): roads[Vector2i(int(cell.col), int(cell.row))] = true
	var records: Array = []
	var counts := {"VALLEY_IV":0, "WULING":0}
	for region in ["VALLEY_IV", "WULING"]:
		var prototype := _prototype(region, catalog)
		var bounds := local_bounds(prototype)
		var candidates: Array = []
		for cell in base._layout.cells:
			var point := Vector2i(int(cell.col), int(cell.row))
			if str(cell.kind) != "OPEN_TERRAIN" or point.y < 2 or point.y > 30: continue
			if (point.x < 27) != (region == "VALLEY_IV"): continue
			if point.x < 2 or point.x > 52: continue
			var nearest := Vector2i.ZERO
			var distance := INF
			for road in roads:
				var value := Vector2(point).distance_squared_to(Vector2(road))
				if value < distance:
					distance = value; nearest = road
			var meters: float = sqrt(distance) * base.CELL_SIZE
			if meters < 1.8 or meters > 5.0: continue
			var horizontal := int(roads.has(nearest+Vector2i.LEFT)) + int(roads.has(nearest+Vector2i.RIGHT))
			var vertical := int(roads.has(nearest+Vector2i.UP)) + int(roads.has(nearest+Vector2i.DOWN))
			candidates.append({"point":point, "distance":meters, "rotation":PI*.5 if vertical > horizontal else 0.0})
		for index in range(8):
			var desired_row := 3 + index * 4
			candidates.sort_custom(func(a, b):
				var score_a := absf(float(a.point.y-desired_row))*.55 + absf(float(a.distance)-3.75)
				var score_b := absf(float(b.point.y-desired_row))*.55 + absf(float(b.distance)-3.75)
				if not is_equal_approx(score_a, score_b): return score_a < score_b
				if a.point.y != b.point.y: return a.point.y < b.point.y
				return a.point.x < b.point.x)
			for candidate in candidates:
				var point: Vector2i = candidate.point
				var position: Vector3 = base._world_for_cell({"col":point.x,"row":point.y})
				var basis := Basis(Vector3.UP, float(candidate.rotation))
				var transformed: AABB = Transform3D(basis, position) * bounds
				var rect := Rect2(Vector2(transformed.position.x,transformed.position.z),Vector2(transformed.size.x,transformed.size.z)).grow(.14)
				if not base._ground_rect_clear(rect, blocked): continue
				var garden := prototype.duplicate() as Node3D
				garden.name = "StreetGarden_%s_%02d" % [region,index]
				garden.position = position + Vector3(0,-.07-bounds.position.y,0)
				garden.rotation.y = float(candidate.rotation)
				garden.set_meta("scenic_only",true)
				garden.set_meta("street_garden",region)
				garden.set_meta("grid_center",point)
				host.add_child(garden)
				blocked.append(rect.grow(.50))
				counts[region] = int(counts[region])+1
				records.append({"name":str(garden.name),"region":region,"grid_center":[point.x,point.y],
					"rotation":garden.rotation.y,"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],
					"source_assets":RECIPES[region].map(func(part): return str(part[0]))})
				break
		prototype.free()
	return {"placed":records.size(),"by_region":counts,"records":records,"mutates_gameplay":false}

static func _prototype(region: String, catalog: Dictionary) -> Node3D:
	var group := Node3D.new()
	for lod in ["lod0","lod1"]:
		var host := Node3D.new()
		host.name = lod.to_upper()
		group.add_child(host)
		for index in range(RECIPES[region].size()):
			var part: Array = RECIPES[region][index]
			var item: Dictionary = catalog[str(part[0])]
			var scene := load(str(item[lod])) as PackedScene
			var model := scene.instantiate() as Node3D
			model.name = "Part_%02d_%s" % [index,str(part[0])]
			model.position = part[1] - Vector3(0,float(item.minimum[1])*float(part[2]),0)
			model.scale = Vector3.ONE * float(part[2])
			model.set_meta("source_asset",str(part[0]))
			host.add_child(model)
		host.visible = lod == "lod0"
	return group

static func local_bounds(node: Node, transform: Transform3D = Transform3D.IDENTITY) -> AABB:
	var result := AABB()
	var initialized := false
	if node is MeshInstance3D:
		result = transform * node.get_aabb()
		initialized = true
	for child in node.get_children():
		var child_transform := transform
		if child is Node3D: child_transform *= child.transform
		var bounds := local_bounds(child,child_transform)
		if bounds.size == Vector3.ZERO: continue
		result = result.merge(bounds) if initialized else bounds
		initialized = true
	return result

static func set_lod(host: Node3D, far: bool) -> void:
	for child in host.get_children():
		if not child.has_meta("street_garden"): continue
		child.get_node("LOD0").visible = not far
		child.get_node("LOD1").visible = far
