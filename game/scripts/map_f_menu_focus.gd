extends RefCounted

## Focus stays inside the visible menu. Transactions remain owned by buttons.
## Native OptionButton popups and ItemList navigation keep their own input.
func candidates(scope: Control) -> Array[Control]:
	var found: Array[Control] = []
	_collect(scope, found)
	return found

func _collect(node: Node, found: Array[Control]) -> void:
	if node is Control:
		if not node.is_visible_in_tree() or node.is_queued_for_deletion(): return
		if node.focus_mode == Control.FOCUS_ALL and not (node is BaseButton and node.disabled):
			found.append(node)
	for child in node.get_children(): _collect(child, found)

func has_native_popup(scope: Node) -> bool:
	if scope is OptionButton and scope.get_popup().visible: return true
	if scope is Popup and scope.visible: return true
	for child in scope.get_children():
		if has_native_popup(child): return true
	return false

func focus_inside(scope: Control, current: Control, command: String) -> bool:
	var items := candidates(scope)
	if items.is_empty(): return false
	var index := items.find(current)
	if index < 0:
		items[0].grab_focus()
		return true
	if command in ["MENU_NEXT", "MENU_PREVIOUS"]:
		items[posmod(index + (1 if command == "MENU_NEXT" else -1), items.size())].grab_focus()
		return true
	var direction := Vector2.ZERO
	match command:
		"ROUTE_NORTH": direction = Vector2.UP
		"ROUTE_SOUTH": direction = Vector2.DOWN
		"ROUTE_WEST": direction = Vector2.LEFT
		"ROUTE_EAST": direction = Vector2.RIGHT
	if direction == Vector2.ZERO: return false
	var origin := current.get_global_rect().get_center()
	var best: Control = null
	var best_score := INF
	for item in items:
		if item == current: continue
		var offset := item.get_global_rect().get_center() - origin
		var forward := offset.dot(direction)
		if forward <= 1.0: continue
		var side := absf(offset.cross(direction))
		var score := forward + side * 3.0
		if score < best_score:
			best = item
			best_score = score
	if best != null: best.grab_focus()
	# At an edge consume the direction instead of leaking to the board below.
	return true
