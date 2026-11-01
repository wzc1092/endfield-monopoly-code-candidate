extends RefCounted

## Larger non-purchasable district silhouettes, assembled from approved
## environment assets. The occupancy filter keeps the playable board intact.
const Gardens = preload("res://scripts/map_f_street_gardens.gd")
const RECIPES := {
	"VALLEY_IV": [
		["ASSET6-04-019", Vector3(0, 0, 0), 2.55],
		["ASSET6-04-013", Vector3(-.92, 0, .28), 2.05],
		["ASSET6-04-010", Vector3(.84, 0, .45), 2.40],
		["ASSET6-04-016", Vector3(.62, 0, -.63), 2.10],
		["ASSET6-04-018", Vector3(-.88, 0, -.56), 1.85],
	],
	"WULING": [
		["WL_ENV_021", Vector3(0, 0, 0), 2.45],
		["WL_ENV_016", Vector3(-.68, 0, .34), 2.20],
		["WL_ENV_013", Vector3(.64, 0, .36), 2.10],
		["WL_ENV_009", Vector3(.58, 0, -.45), 2.00],
		["WL_ENV_018", Vector3(-.62, 0, -.50), 2.00],
	],
}

static func build(base: Node3D, host: Node3D, blocked: Array[Rect2]) -> Dictionary:
	var catalog := {}
	for row in JSON.parse_string(FileAccess.get_file_as_string(Gardens.CATALOG)):
		catalog[str(row.asset_id)] = row
	var roads := {}
	for cell in base._layout.cells:
		if bool(cell.get("walkable", false)):
			roads[Vector2i(int(cell.col), int(cell.row))] = true
	var records: Array = []
	var counts := {"VALLEY_IV":0, "WULING":0}
	for region in ["VALLEY_IV", "WULING"]:
		var prototype := _prototype(region, catalog)
		var bounds: AABB = Gardens.local_bounds(prototype)
		var candidates: Array[Dictionary] = []
		for cell in base._layout.cells:
			var point := Vector2i(int(cell.col), int(cell.row))
			if str(cell.kind) != "OPEN_TERRAIN" or point.y < 2 or point.y > 31: continue
			if point.x < 2 or point.x > 52 or (point.x < 27) != (region == "VALLEY_IV"): continue
			var nearest := Vector2i.ZERO
			var distance := INF
			for road in roads:
				var value := Vector2(point).distance_squared_to(Vector2(road))
				if value < distance:
					distance = value
					nearest = road
			var meters: float = sqrt(distance) * base.CELL_SIZE
			if meters < 2.0 or meters > 7.5: continue
			var horizontal := int(roads.has(nearest + Vector2i.LEFT)) + int(roads.has(nearest + Vector2i.RIGHT))
			var vertical := int(roads.has(nearest + Vector2i.UP)) + int(roads.has(nearest + Vector2i.DOWN))
			var rotation: float = PI * .5 if vertical > horizontal else 0.0
			var world: Vector3 = base._world_for_cell(cell)
			var actual: AABB = Transform3D(Basis(Vector3.UP, rotation), world) * bounds
			var rect := Rect2(Vector2(actual.position.x, actual.position.z), Vector2(actual.size.x, actual.size.z)).grow(.18)
			if not base._ground_rect_clear(rect, blocked): continue
			candidates.append({"point":point, "world":world, "rotation":rotation, "rect":rect, "distance":meters})
		for index in range(4):
			var desired_row := 5 + index * 8
			var desired_col := (13 if index % 2 == 0 else 21) if region == "VALLEY_IV" else (35 if index % 2 == 0 else 44)
			candidates.sort_custom(func(a, b):
				var score_a := absf(float(a.point.y - desired_row)) * .45 + absf(float(a.point.x - desired_col)) * .22 + absf(float(a.distance) - 4.5) * .35
				var score_b := absf(float(b.point.y - desired_row)) * .45 + absf(float(b.point.x - desired_col)) * .22 + absf(float(b.distance) - 4.5) * .35
				if not is_equal_approx(score_a, score_b): return score_a < score_b
				if a.point.y != b.point.y: return a.point.y < b.point.y
				return a.point.x < b.point.x)
			for candidate in candidates:
				var rect: Rect2 = candidate.rect
				if not base._ground_rect_clear(rect, blocked): continue
				var copy := prototype.duplicate() as Node3D
				copy.name = "DistrictLandmark_%s_%02d" % [region, index]
				copy.position = Vector3(candidate.world) + Vector3(0, -.07 - bounds.position.y, 0)
				copy.rotation.y = float(candidate.rotation)
				copy.set_meta("scenic_only", true)
				copy.set_meta("district_landmark", region)
				copy.set_meta("grid_center", candidate.point)
				host.add_child(copy)
				blocked.append(rect.grow(.55))
				counts[region] = int(counts[region]) + 1
				var point: Vector2i = candidate.point
				records.append({"name":str(copy.name), "region":region, "grid_center":[point.x, point.y],
					"rotation":copy.rotation.y, "rect":[rect.position.x, rect.position.y, rect.size.x, rect.size.y],
					"source_assets":RECIPES[region].map(func(part): return str(part[0]))})
				break
		prototype.free()
	return {"placed":records.size(), "by_region":counts, "records":records, "mutates_gameplay":false}

static func _prototype(region: String, catalog: Dictionary) -> Node3D:
	var root := Node3D.new()
	for lod in ["lod0", "lod1"]:
		var host := Node3D.new()
		host.name = lod.to_upper()
		root.add_child(host)
		for index in range(RECIPES[region].size()):
			var part: Array = RECIPES[region][index]
			var source: Dictionary = catalog[str(part[0])]
			var scene := load(str(source[lod])) as PackedScene
			var model := scene.instantiate() as Node3D
			model.name = "Part_%02d_%s" % [index, str(part[0])]
			model.position = Vector3(part[1]) - Vector3(0, float(source.minimum[1]) * float(part[2]), 0)
			model.scale = Vector3.ONE * float(part[2])
			model.set_meta("source_asset", str(part[0]))
			host.add_child(model)
		host.visible = lod == "lod0"
	return root

static func set_lod(host: Node3D, far: bool) -> void:
	for child in host.get_children():
		if not child.has_meta("district_landmark"): continue
		child.get_node("LOD0").visible = not far
		child.get_node("LOD1").visible = far
