extends RefCounted

## Place the existing Blender courts in genuinely empty district interiors.
## Decorative occupancy is separate from the frozen movement/property graph.
static func select_courts(cells: Array, per_region := 5) -> Array[Vector2i]:
	var open: Dictionary = {}
	for cell in cells:
		if str(cell.get("kind", "")) == "OPEN_TERRAIN":
			open[Vector2i(int(cell.col), int(cell.row))] = true
	var selected: Array[Vector2i] = []
	var reserved: Dictionary = {}
	for region in range(2):
		var low := 2 if region == 0 else 29
		var high := 25 if region == 0 else 51
		for _slot in range(per_region):
			var best := Vector2i(-1, -1)
			var best_score := -INF
			for y in range(2, 32):
				for x in range(low, high + 1):
					var center := Vector2i(x, y)
					if not clear_square(center, open, reserved): continue
					# Prefer useful interior focal points, then distribute across
					# different streets instead of lining up display samples.
					var separation := 12.0
					for prior in selected:
						if (prior.x < 27) == (region == 0):
							separation = minf(separation, Vector2(center).distance_to(Vector2(prior)))
					var inward := minf(minf(x-low, high-x), minf(y-4, 28-y))
					var score := separation * 3.0 + inward - absf(float(y)-16.0)*.08
					if score > best_score:
						best = center; best_score = score
			if best.x < 0: break
			selected.append(best)
			for dy in range(-3, 4):
				for dx in range(-3, 4): reserved[best+Vector2i(dx,dy)] = true
	return selected

static func clear_square(center: Vector2i, open: Dictionary, reserved: Dictionary) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var cell := center+Vector2i(dx,dy)
			if not open.has(cell) or reserved.has(cell): return false
	return true
