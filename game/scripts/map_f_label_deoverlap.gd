class_name MapFLabelDeoverlap extends RefCounted

## Kimi-returned generic utility, reviewed for edge rules and deterministic output.

static func visible_indices(
	rects: Array[Rect2],
	priorities: Array[float],
	viewport: Rect2,
	obstacles: Array[Rect2],
	gap: float = 4.0
) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()

	if rects.size() != priorities.size():
		return result

	if not viewport.has_area() or not viewport.position.is_finite() or not viewport.size.is_finite():
		return result

	var effective_gap: float = gap
	if not is_finite(effective_gap) or is_nan(effective_gap):
		return result
	if effective_gap < 0.0:
		effective_gap = 0.0

	var half_gap: float = effective_gap * 0.5

	var candidates: Array[Dictionary] = []
	for i: int in range(rects.size()):
		var r: Rect2 = rects[i]
		var p: float = priorities[i]

		if not is_finite(r.position.x) or is_nan(r.position.x):
			continue
		if not is_finite(r.position.y) or is_nan(r.position.y):
			continue
		if not is_finite(r.size.x) or is_nan(r.size.x):
			continue
		if not is_finite(r.size.y) or is_nan(r.size.y):
			continue
		if not is_finite(p) or is_nan(p):
			continue
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue

		var grown: Rect2 = r.grow(half_gap)
		if not viewport.encloses(r):
			continue

		candidates.append({"index": i, "priority": p, "rect": r})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["priority"] > b["priority"]:
			return true
		if a["priority"] < b["priority"]:
			return false
		return a["index"] < b["index"]
	)

	var accepted: Array[Rect2] = []

	for c: Dictionary in candidates:
		var idx: int = c["index"]
		var r: Rect2 = c["rect"]
		var grown: Rect2 = r.grow(half_gap)

		var blocked: bool = false
		for other: Rect2 in accepted:
			if grown.intersects(other.grow(half_gap)):
				blocked = true
				break
		if blocked:
			continue

		for obs: Rect2 in obstacles:
			if not obs.has_area():
				continue
			if not is_finite(obs.position.x) or is_nan(obs.position.x):
				continue
			if not is_finite(obs.position.y) or is_nan(obs.position.y):
				continue
			if not is_finite(obs.size.x) or is_nan(obs.size.x):
				continue
			if not is_finite(obs.size.y) or is_nan(obs.size.y):
				continue

			if grown.intersects(obs.grow(half_gap)):
				blocked = true
				break
		if blocked:
			continue

		accepted.append(r)
		result.append(idx)

	result.sort()
	return result

