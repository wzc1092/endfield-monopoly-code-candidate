extends RefCounted

## Presentation mask derived from existing road and property footprints.
## It never creates or changes a cell, edge, lot or function in the layout.
static func build(layout: Dictionary, cell_size: float, margin: float) -> Dictionary:
	var grid: Dictionary = layout.get("grid", {})
	var width := int(grid.get("width", 0))
	var height := int(grid.get("height", 0))
	var padding := ceili(margin / cell_size)
	var size := Vector2i(width + padding * 2, height + padding * 2)
	var occupied: Dictionary = {}
	var by_id: Dictionary = {}
	for value in layout.get("cells", []):
		var cell: Dictionary = value
		var coordinate := Vector2i(int(cell.col), int(cell.row))
		by_id[str(cell.cell_id)] = coordinate
		if bool(cell.get("walkable", false)):
			occupied[coordinate] = true
	for value in layout.get("properties", []):
		var property: Dictionary = value
		for id in property.get("visual_lot_cell_ids", []):
			if by_id.has(str(id)):
				occupied[by_id[str(id)]] = true
	var image := Image.create(size.x, size.y, false, Image.FORMAT_R8)
	var search_radius := ceili(5.0 / cell_size + 0.5)
	var nonzero := 0
	for y in range(size.y):
		for x in range(size.x):
			var coordinate := Vector2i(x - padding, y - padding)
			var distance_squared := 25.0
			if occupied.has(coordinate):
				distance_squared = 0.0
			else:
				for oy in range(-search_radius, search_radius + 1):
					for ox in range(-search_radius, search_radius + 1):
						if not occupied.has(coordinate + Vector2i(ox, oy)): continue
						var delta := Vector2(maxf(absf(float(ox)) - 0.5, 0.0), maxf(absf(float(oy)) - 0.5, 0.0)) * cell_size
						distance_squared = minf(distance_squared, delta.length_squared())
			var normalized := sqrt(distance_squared) / 5.0
			image.set_pixel(x, y, Color(normalized, 0, 0, 1))
			if normalized > 0: nonzero += 1
	var world_size := Vector2(size) * cell_size
	return {"texture":ImageTexture.create_from_image(image),"image":image,"world_min":-world_size * 0.5,"world_size":world_size,"padding":padding,"size":size,"occupied":occupied,"nonzero_samples":nonzero}
