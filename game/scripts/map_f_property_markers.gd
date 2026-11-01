extends Control

## Screen-space labels are presentation only. Ownership remains in Match state.
const Cull = preload("res://scripts/map_f_label_deoverlap.gd")
const UIIcons = preload("res://scripts/map_f_ui_icons.gd")
const COLORS := [Color("f3bd60"), Color("65bfdc"), Color("c394dc"), Color("84c2a6")]
const PROPERTY_OFFSETS: Array[Vector2] = [Vector2.ZERO, Vector2(66,0), Vector2(-66,0), Vector2(0,-48), Vector2(66,-48), Vector2(-66,-48), Vector2(0,48), Vector2(110,-48),Vector2(-110,-48),Vector2(0,-112),Vector2(110,0),Vector2(-110,0)]
const FUNCTION_OFFSETS: Array[Vector2] = [Vector2(-60.0, -40.0), Vector2(60.0, -40.0), Vector2(0.0, 40.0), Vector2(0.0, -95.0)]
const PROPERTY_PILL_SIZE := Vector2(76, 40)
const PROPERTY_LABEL_BUDGET_1280: int = 5
const PROPERTY_LABEL_BUDGET_1920: int = 7
const FUNCTION_PILL_HEIGHT: float = 30.0
const FUNCTION_FONT_SIZE: int = 16
const EMPTY_LABEL_BUDGET: int = 1
const EMPTY_FOCUS_RADIUS: float = 3.75
var camera: Camera3D
var actors: Node3D
var divine_presence: Node3D
var items: Array[Dictionary] = []
var empty_items: Array[Dictionary] = []
var focus_cell_id := ""
var focus_world := Vector3.ZERO
var functions: Array[Dictionary] = []
var obstacles: Array[Rect2] = []
var overview := false
var visible_rows: Array[Dictionary] = []
var function_visible: Array[Dictionary] = []
var empty_visible: Array[Dictionary] = []
var _clock := .0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	_clock += delta
	if _clock >= .08:
		_clock = .0
		refresh_layout()

func refresh_layout() -> void:
	visible_rows.clear()
	function_visible.clear()
	empty_visible.clear()
	if camera == null or overview:
		queue_redraw(); return
	var candidates: Array[Dictionary] = []
	var marker_scale := _marker_scale()
	var exclusions: Array[Rect2] = obstacles.duplicate()
	if divine_presence != null:
		exclusions.append_array(divine_presence.get_visible_label_screen_rects())
	if actors != null:
		for actor in actors.get_children():
			if not actor is Node3D or not actor.is_visible_in_tree(): continue
			var head: Vector3 = actor.global_position + Vector3(0, 1.15, 0)
			if camera.is_position_behind(head): continue
			var actor_point := camera.unproject_position(head)
			exclusions.append(Rect2(actor_point - Vector2(30, 24) * marker_scale, Vector2(60, 88) * marker_scale))
	# Reserve nearby service names before building grades and optional empty words.
	_place_functions(exclusions, marker_scale)
	for item in items:
		var point: Vector3 = item.anchor
		var distance := camera.global_position.distance_to(point)
		if distance > 26.0 or camera.is_position_behind(point): continue
		var screen_point := camera.unproject_position(point)
		var copy := item.duplicate(); copy["distance"] = distance; copy["screen_anchor"] = screen_point
		copy["focused"] = not focus_cell_id.is_empty() and focus_cell_id in Array(item.get("landing_cell_ids", []))
		copy["focus_distance"] = Vector2(point.x, point.z).distance_to(Vector2(focus_world.x, focus_world.z))
		candidates.append(copy)
	# Current landing first, then nearby lots. Most distant built lots retain
	# their owner-coloured bases without filling the whole board with UI pills.
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.focused) != bool(b.focused): return bool(a.focused)
		if not focus_cell_id.is_empty() and not is_equal_approx(float(a.focus_distance), float(b.focus_distance)):
			return float(a.focus_distance) < float(b.focus_distance)
		return float(a.distance) < float(b.distance))
	for property_row in candidates:
		if visible_rows.size() >= _property_label_budget(): break
		var slot_rects: Array[Rect2] = []
		var slot_priorities: Array[float] = []
		var screen_point: Vector2 = property_row.screen_anchor
		for offset in PROPERTY_OFFSETS:
			slot_rects.append(Rect2(screen_point - Vector2(PROPERTY_PILL_SIZE.x * .5, 43) * marker_scale + offset * marker_scale, PROPERTY_PILL_SIZE * marker_scale))
			slot_priorities.append(-float(slot_rects.size()-1))
		var legal_slots: PackedInt32Array = Cull.visible_indices(slot_rects,slot_priorities,get_viewport_rect(),exclusions,6.0 * marker_scale)
		if legal_slots.is_empty(): continue
		var chosen: int = int(legal_slots[0])
		property_row["rect"] = slot_rects[chosen]
		property_row["offset"] = PROPERTY_OFFSETS[chosen] * marker_scale
		visible_rows.append(property_row)
		exclusions.append(slot_rects[chosen])

	_place_empty_labels(exclusions, marker_scale)
	queue_redraw()

func _place_functions(exclusions: Array[Rect2], marker_scale: float) -> void:
	var ordered: Array[Dictionary] = functions.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_current: bool = str(a.get("landing_cell_id", "")) == focus_cell_id
		var b_current: bool = str(b.get("landing_cell_id", "")) == focus_cell_id
		if a_current != b_current: return a_current
		return focus_world.distance_squared_to(a.anchor) < focus_world.distance_squared_to(b.anchor))
	for function_row in ordered:
		if function_visible.size() >= 6:
			break
		var anchor_value: Variant = function_row.get("anchor", Vector3.ZERO)
		if not anchor_value is Vector3:
			continue
		var point: Vector3 = anchor_value
		var distance: float = camera.global_position.distance_to(point)
		if distance > 26.0 or camera.is_position_behind(point):
			continue
		var screen_anchor: Vector2 = camera.unproject_position(point)
		var function_type: String = str(function_row.get("function_type", ""))
		var label: String = _function_label(function_type)
		var slot_rects: Array[Rect2] = []
		var slot_priorities: Array[float] = []
		for offset in FUNCTION_OFFSETS:
			var slot_center: Vector2 = screen_anchor + offset * marker_scale
			slot_rects.append(_function_box(slot_center, label))
			slot_priorities.append(-float(slot_rects.size() - 1))
		var legal_slots: PackedInt32Array = Cull.visible_indices(slot_rects, slot_priorities, get_viewport_rect(), exclusions, 6.0 * marker_scale)
		if legal_slots.is_empty():
			continue
		var chosen_slot: int = int(legal_slots[0])
		var chosen_box: Rect2 = slot_rects[chosen_slot]
		var visible_function: Dictionary = function_row.duplicate(true)
		visible_function["rect"] = chosen_box
		visible_function["screen_anchor"] = screen_anchor
		visible_function["label"] = label
		visible_function["offset"] = FUNCTION_OFFSETS[chosen_slot] * marker_scale
		function_visible.append(visible_function)
		exclusions.append(chosen_box)

func _place_empty_labels(exclusions: Array[Rect2], marker_scale: float) -> void:
	if focus_cell_id.is_empty(): return
	var ordered: Array[Dictionary] = []
	for item in empty_items:
		var point: Vector3 = item.anchor
		var focused: bool = focus_cell_id in Array(item.get("landing_cell_ids", []))
		var distance: float = Vector2(point.x, point.z).distance_to(Vector2(focus_world.x, focus_world.z))
		if (not focused and distance > EMPTY_FOCUS_RADIUS) or camera.is_position_behind(point): continue
		var row: Dictionary = item.duplicate()
		row["focused"] = focused; row["distance"] = distance
		row["screen_anchor"] = camera.unproject_position(point)
		ordered.append(row)
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.focused) != bool(b.focused): return bool(a.focused)
		return float(a.distance) < float(b.distance))
	for row in ordered:
		if empty_visible.size() >= EMPTY_LABEL_BUDGET: break
		var label: String = "待售" if int(row.owner) < 0 else "%d号·空地" % (int(row.owner) + 1)
		var text_size: Vector2 = ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, roundi(16 * marker_scale))
		var pill_size := Vector2(maxf(62 * marker_scale, text_size.x + 16 * marker_scale), 30 * marker_scale)
		var slots: Array[Rect2] = []; var priorities: Array[float] = []
		for offset in PROPERTY_OFFSETS:
			slots.append(Rect2(row.screen_anchor - Vector2(pill_size.x * .5, 38 * marker_scale) + offset * marker_scale, pill_size))
			priorities.append(-float(slots.size()-1))
		var legal: PackedInt32Array = Cull.visible_indices(slots, priorities, get_viewport_rect(), exclusions, 6 * marker_scale)
		if legal.is_empty(): continue
		row["rect"] = slots[legal[0]]; row["label"] = label
		empty_visible.append(row); exclusions.append(row.rect)

func _draw() -> void:
	var font := ThemeDB.fallback_font
	if overview and camera != null and actors != null:
		var seat := 0
		for actor in actors.get_children():
			if not actor is Node3D: continue
			var point: Vector3 = actor.global_position + Vector3(0, 1.15, 0)
			if not camera.is_position_behind(point):
				var at := camera.unproject_position(point) + Vector2((seat % 2) * 28, -(seat / 2) * 28)
				var colour: Color = actor.get_meta("ui_seat_color", COLORS[seat % COLORS.size()])
				draw_circle(at, 13, colour)
				draw_arc(at, 13, 0, TAU, 32, Color("263b36"), 2, true)
				draw_string(font, at + Vector2(-5, 6), str(seat + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("263b36"))
			seat += 1
		return
	var marker_scale := _marker_scale()
	for row in empty_visible:
		var box: Rect2 = row.rect
		var accent := Color("dacb9d") if int(row.owner) < 0 else Color.from_string(str(row.owner_color), COLORS[int(row.owner) % COLORS.size()])
		var style := StyleBoxFlat.new()
		style.bg_color = Color("443f30"); style.border_color = accent
		style.set_border_width_all(maxi(1, roundi(marker_scale))); style.set_corner_radius_all(roundi(5 * marker_scale))
		draw_style_box(style, box)
		draw_string(font, box.position + Vector2(8, 21) * marker_scale, str(row.label), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 16 * marker_scale, roundi(16 * marker_scale), Color("fff8df"))
		draw_line(_function_leader_point(box, row.screen_anchor), row.screen_anchor, accent, marker_scale)
	for row in visible_rows:
		var box: Rect2 = row.rect
		var owner := int(row.owner)
		var accent: Color = Color.from_string(str(row.get("owner_color", "")), COLORS[owner] if owner >= 0 and owner < COLORS.size() else Color("cfdddd"))
		var style := StyleBoxFlat.new()
		style.bg_color = accent.darkened(.60)
		style.border_color = accent
		style.set_border_width_all(maxi(1, roundi(marker_scale))); style.set_corner_radius_all(roundi(6 * marker_scale))
		draw_style_box(style, box)
		draw_string(font, box.position + Vector2(8, 32) * marker_scale, str(int(row.level)), HORIZONTAL_ALIGNMENT_LEFT, 26 * marker_scale, roundi(30 * marker_scale), Color("fff8df"))
		draw_string(font, box.position + Vector2(39, 16) * marker_scale, "级", HORIZONTAL_ALIGNMENT_LEFT, 33 * marker_scale, roundi(14 * marker_scale), Color("fff8df"))
		draw_string(font, box.position + Vector2(39, 33) * marker_scale, "%d号" % (owner+1) if owner >= 0 else "无主", HORIZONTAL_ALIGNMENT_LEFT, 33 * marker_scale, roundi(14 * marker_scale), Color("eff7f7"))
		draw_line(_function_leader_point(box, row.screen_anchor), row.screen_anchor, accent, marker_scale)
	for row in function_visible:
		var box: Rect2 = row.rect
		var function_type: String = str(row.get("function_type", ""))
		var accent: Color = _function_color(function_type)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("102831")
		style.border_color = accent
		style.set_border_width_all(maxi(1, roundi(marker_scale))); style.set_corner_radius_all(roundi(7 * marker_scale))
		draw_style_box(style, box)
		var icon := UIIcons.get_icon(function_type.to_lower())
		if icon != null: draw_texture_rect(icon,Rect2(box.position+Vector2(3,6) * marker_scale,Vector2(18,18) * marker_scale),false)
		else: draw_circle(box.position + Vector2(12, FUNCTION_PILL_HEIGHT * 0.5) * marker_scale, 4 * marker_scale, accent)
		var label: String = str(row.get("label", _function_label(function_type)))
		draw_string(font, box.position + Vector2(24, 21) * marker_scale, label, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 28.0 * marker_scale, roundi(FUNCTION_FONT_SIZE * marker_scale), Color("eff7f7"))
		var screen_anchor: Vector2 = row.screen_anchor
		draw_line(_function_leader_point(box, screen_anchor), screen_anchor, accent, marker_scale)

func _marker_scale() -> float:
	# The board is drawn in its own viewport, outside the 1920 design frame.
	# Scale its labels with that viewport so a larger output retains readable
	# ownership and facility names. Small windows keep the readable base size.
	return clampf(get_viewport_rect().size.x / 1280.0, 1.0, 1.5)

func _property_label_budget() -> int:
	return PROPERTY_LABEL_BUDGET_1920 if get_viewport_rect().size.x >= 1700.0 else PROPERTY_LABEL_BUDGET_1280

func get_layout_receipt() -> Dictionary:
	return {"visible":visible_rows.duplicate(true), "function_visible":function_visible.duplicate(true), "empty_visible":empty_visible.duplicate(true), "property_budget":_property_label_budget(), "empty_budget":EMPTY_LABEL_BUDGET, "focus_cell_id":focus_cell_id, "obstacles":obstacles.duplicate(), "overview":overview}

func _function_label(function_type: String) -> String:
	match function_type:
		"CARD_SHOP": return "卡店"
		"BANK": return "银行"
		"MAGIC_HOUSE": return "魔法屋"
		"RANDOM_EVENT": return "事件"
		"START": return "起点"
		_: return function_type

func _function_color(function_type: String) -> Color:
	match function_type:
		"CARD_SHOP": return Color("65bde6")
		"BANK": return Color("6ac49d")
		"MAGIC_HOUSE": return Color("c394dc")
		"RANDOM_EVENT": return Color("ee756b")
		"START": return Color("f3bd60")
		_: return Color("cfdddd")

func _function_box(center: Vector2, label: String) -> Rect2:
	var font := ThemeDB.fallback_font
	var marker_scale := _marker_scale()
	var text_size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, roundi(FUNCTION_FONT_SIZE * marker_scale))
	var width: float = maxf(68.0 * marker_scale, text_size.x + 34.0 * marker_scale)
	return Rect2(center - Vector2(width * 0.5, FUNCTION_PILL_HEIGHT * marker_scale * 0.5), Vector2(width, FUNCTION_PILL_HEIGHT * marker_scale))

func _function_leader_point(box: Rect2, anchor: Vector2) -> Vector2:
	var center: Vector2 = box.get_center()
	var delta: Vector2 = anchor - center
	if absf(delta.x) > absf(delta.y):
		var edge_x: float = box.end.x if delta.x > 0.0 else box.position.x
		return Vector2(edge_x, clampf(anchor.y, box.position.y + 4.0, box.end.y - 4.0))
	var edge_y: float = box.end.y if delta.y > 0.0 else box.position.y
	return Vector2(clampf(anchor.x, box.position.x + 4.0, box.end.x - 4.0), edge_y)
