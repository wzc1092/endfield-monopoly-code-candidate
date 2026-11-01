extends RefCounted
## Solve presentation spacing inside each 1.25m road square. No Match access.
const OFFSETS := [Vector2(-.58,-.58),Vector2(.58,-.58),Vector2(-.58,.58),Vector2(.58,.58),
	Vector2(-.58,0),Vector2(.58,0),Vector2(0,-.58),Vector2(0,.58)]
const CLEARANCE := .75

static func plan(points: Array[Vector2], current: Vector2, others: Array[Dictionary]) -> Dictionary:
	var initial: Array[Vector2] = []
	for other in others: initial.append(other.offset)
	var best := {"score":-INF,"moving":current,"offsets":initial,"gap":0.0}
	_evaluate(points,current,others,initial,current,best)
	if float(best.gap) >= CLEARANCE and float(best.other_gap) >= CLEARANCE and float(best.view_gap) >= .60: return _finite_result(best)
	var choices: Array[Vector2] = [current]
	choices.append_array(OFFSETS)
	for moving in choices:
		var chosen: Array[Vector2] = []
		_search(points,moving,others,chosen,current,best)
	return _finite_result(best)

static func _finite_result(best: Dictionary) -> Dictionary:
	for key in ["gap","other_gap","view_gap"]: best[key] = minf(float(best[key]),9.0)
	return best

static func _search(points: Array[Vector2], moving: Vector2, others: Array[Dictionary],
		chosen: Array[Vector2], original: Vector2, best: Dictionary) -> void:
	if chosen.size()==others.size():
		_evaluate(points,moving,others,chosen,original,best)
		return
	var choices: Array[Vector2] = [others[chosen.size()].offset]
	choices.append_array(OFFSETS)
	for candidate in choices:
		chosen.append(candidate)
		_search(points,moving,others,chosen,original,best)
		chosen.pop_back()

static func _evaluate(points: Array[Vector2], moving: Vector2, others: Array[Dictionary],
		chosen: Array[Vector2], original: Vector2, best: Dictionary) -> void:
	var gap := INF
	var other_gap := INF
	var view_gap := INF
	var cost := moving.distance_squared_to(original)
	for index in range(others.size()):
		var foot: Vector2 = others[index].center + chosen[index]
		cost += chosen[index].distance_squared_to(others[index].offset)
		for step in range(1,points.size()):
			var closest := Geometry2D.get_closest_point_to_segment(foot,points[step-1]+moving,points[step]+moving)
			gap = minf(gap,foot.distance_to(closest))
			var right: Vector3 = others[index].view_right
			var up: Vector3 = others[index].view_up
			var head := Vector3(foot.x,float(others[index].head_delta),foot.y)
			var start := Vector3(points[step-1].x+moving.x,0,points[step-1].y+moving.y)
			var finish := Vector3(points[step].x+moving.x,0,points[step].y+moving.y)
			var projected := Vector2(head.dot(right),head.dot(up))
			var projected_start := Vector2(start.dot(right),start.dot(up))
			var projected_finish := Vector2(finish.dot(right),finish.dot(up))
			var projected_closest := Geometry2D.get_closest_point_to_segment(projected,projected_start,projected_finish)
			view_gap = minf(view_gap,projected.distance_to(projected_closest))
		for prior in range(index):
			var other_foot: Vector2 = others[prior].center + chosen[prior]
			other_gap = minf(other_gap,foot.distance_to(other_foot))
	# Once spacing is sufficient, keep the original arrangement as closely as
	# possible. Never enlarge offsets to evade an unsatisfied crowd case.
	var score := minf(view_gap,.60)*100.0 + minf(gap,CLEARANCE)*25.0 + minf(other_gap,CLEARANCE)*10.0 - cost*.02
	if score > float(best.score)+.000001:
		best.score = score
		best.moving = moving
		best.offsets = chosen.duplicate()
		best.gap = gap
		best.other_gap = other_gap
		best.view_gap = view_gap
