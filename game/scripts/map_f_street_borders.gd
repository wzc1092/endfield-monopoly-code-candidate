extends RefCounted
## Low street contours, using existing source meshes on immutable OPEN cells.
const Gardens = preload("res://scripts/map_f_street_gardens.gd")
const RECIPES := {
	"VALLEY_IV": [
		["ASSET6-04-016",Vector3(0,0,-.25),1.8],
		["ASSET6-04-010",Vector3(0,0,.13),2.6],
	],
	"WULING": [
		["WL_ENV_013",Vector3(0,0,.05),1.6],
		["WL_ENV_015",Vector3(-.28,.28,.03),1.2],
		["WL_ENV_015",Vector3(.28,.28,.03),1.2],
	],
}

static func build(base: Node3D, host: Node3D, blocked: Array[Rect2]) -> Dictionary:
	var catalog := {}
	for row in JSON.parse_string(FileAccess.get_file_as_string(Gardens.CATALOG)):
		catalog[str(row.asset_id)]=row
	var roads := {}
	for cell in base._layout.cells:
		if bool(cell.get("walkable",false)): roads[Vector2i(int(cell.col),int(cell.row))]=true
	var chains: Array[Dictionary] = []; var counts := {"VALLEY_IV":0,"WULING":0}
	var placed_centers: Array[Vector2] = []
	for region in ["VALLEY_IV","WULING"]:
		var prototype := _prototype(region,catalog)
		var bounds := Gardens.local_bounds(prototype)
		var candidates := {}
		for cell in base._layout.cells:
			var point := Vector2i(int(cell.col),int(cell.row))
			if str(cell.kind)!="OPEN_TERRAIN" or point.y<2 or point.y>30 or point.x<2 or point.x>52: continue
			if (point.x<27)!=(region=="VALLEY_IV"): continue
			var nearest := Vector2i.ZERO; var distance := INF
			for road in roads:
				var value := Vector2(point).distance_squared_to(Vector2(road))
				if value<distance: distance=value; nearest=road
			var meters: float = sqrt(distance)*base.CELL_SIZE
			if meters<1.8 or meters>5.0: continue
			var horizontal := int(roads.has(nearest+Vector2i.LEFT))+int(roads.has(nearest+Vector2i.RIGHT))
			var vertical := int(roads.has(nearest+Vector2i.UP))+int(roads.has(nearest+Vector2i.DOWN))
			if not ((horizontal==2 and vertical==0) or (vertical==2 and horizontal==0)): continue
			var axis := "X" if horizontal==2 else "Z"
			var rotation: float = 0.0 if axis=="X" else PI*.5
			var world: Vector3 = base._world_for_cell(cell)
			var actual: AABB = Transform3D(Basis(Vector3.UP,rotation),world)*bounds
			var rect := Rect2(Vector2(actual.position.x,actual.position.z),Vector2(actual.size.x,actual.size.z)).grow(.07)
			if not base._ground_rect_clear(rect,blocked): continue
			candidates[point]={"point":point,"axis":axis,"road_line":nearest.y if axis=="X" else nearest.x,
				"rotation":rotation,"world":world,"rect":rect,"distance":meters}
		for slot in range(4):
			var best: Array[Dictionary] = []; var best_score := INF
			for start in candidates:
				var first: Dictionary = candidates[start]
				var direction := Vector2i.RIGHT if first.axis=="X" else Vector2i.DOWN
				var run: Array[Dictionary] = []
				for step in range(6):
					var point: Vector2i = start+direction*step
					if not candidates.has(point): break
					var unit: Dictionary = candidates[point]
					if unit.axis!=first.axis or unit.road_line!=first.road_line or not base._ground_rect_clear(unit.rect,blocked): break
					run.append(unit)
				if run.size()<3: continue
				var center: Vector3 = (Vector3(run.front().world)+Vector3(run.back().world))*.5
				var center_grid: float = (float(run.front().point.y)+float(run.back().point.y))*.5
				var separation := 0.0
				for prior in placed_centers: separation+=maxf(0,6.0-prior.distance_to(Vector2(center.x,center.z)))*2.0
				var score: float = absf(center_grid-float(3+slot*8))*.4+absf(float(first.distance)-3.0)*.6-float(run.size())*.6+separation
				if score<best_score: best=run; best_score=score
			if best.is_empty(): break
			var records: Array[Dictionary] = []
			for index in range(best.size()):
				var unit: Dictionary = best[index]
				var node := prototype.duplicate() as Node3D
				node.name="StreetBorder_%s_%02d_%02d" % [region,slot,index]
				node.position=Vector3(unit.world)+Vector3(0,-.07-bounds.position.y,0)
				node.rotation.y=float(unit.rotation)
				node.set_meta("street_border",region); node.set_meta("scenic_only",true)
				node.set_meta("grid_center",unit.point)
				host.add_child(node)
				blocked.append(Rect2(unit.rect).grow(.18))
				records.append({"name":str(node.name),"grid_center":[unit.point.x,unit.point.y],
					"source_assets":RECIPES[region].map(func(part): return str(part[0]))})
			var center: Vector3 = (Vector3(best.front().world)+Vector3(best.back().world))*.5
			placed_centers.append(Vector2(center.x,center.z))
			chains.append({"region":region,"axis":best.front().axis,"units":records})
			counts[region]=int(counts[region])+1
		prototype.free()
	return {"chains":chains,"by_region":counts,"mutates_gameplay":false}

static func _prototype(region: String, catalog: Dictionary) -> Node3D:
	var root := Node3D.new()
	for lod in ["lod0","lod1"]:
		var host := Node3D.new(); host.name=lod.to_upper(); root.add_child(host)
		for index in range(RECIPES[region].size()):
			var part: Array = RECIPES[region][index]
			var source: Dictionary = catalog[str(part[0])]
			var scene := load(str(source[lod])) as PackedScene
			var model := scene.instantiate() as Node3D
			model.name="Part_%02d_%s" % [index,str(part[0])]
			model.position=Vector3(part[1])-Vector3(0,float(source.minimum[1])*float(part[2]),0)
			model.scale=Vector3.ONE*float(part[2]); model.set_meta("source_asset",str(part[0]))
			host.add_child(model)
		host.visible=lod=="lod0"
	return root

static func set_lod(host: Node3D, far: bool) -> void:
	for child in host.get_children():
		if not child.has_meta("street_border"): continue
		child.get_node("LOD0").visible=not far; child.get_node("LOD1").visible=far
