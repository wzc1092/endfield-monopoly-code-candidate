class_name MapFCardTile
extends Button
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")

## Card shell with shared reference-led vector symbols. It only exposes the
## existing Button signal; the controller remains the owner of card use.

var card_id := ""
var card_name := "空槽"
var status_text := "等待获得"
var available := false
var icon_only := false

func _ready() -> void:
	flat = true
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	# Six cards remain simultaneously reachable in the compact in-game tray.
	# Shop glyphs keep their original fixed square footprint.
	custom_minimum_size = Vector2(80, 80) if icon_only else Vector2(180, 132)
	queue_redraw()

func configure(next_card_id: String, next_name: String, tooltip: String, can_use: bool, wait_hint := "") -> void:
	card_id = next_card_id
	card_name = next_name
	available = can_use
	status_text = "可立即使用" if can_use else ("等待时机" if not next_card_id.is_empty() else "等待获得")
	if not can_use and not next_card_id.is_empty() and not wait_hint.is_empty(): status_text = wait_hint
	tooltip_text = tooltip
	disabled = not can_use
	queue_redraw()

func _draw() -> void:
	if icon_only:
		_draw_icon(Rect2(Vector2.ZERO, size), UiTheme.INK)
		return
	var highlighted := available and (has_focus() or is_hovered())
	var fill := UiTheme.SELECTED if highlighted else UiTheme.PANEL if available else Color("bfc7ca")
	if is_pressed() and available: fill = UiTheme.ACCENT
	var shape := PackedVector2Array([Vector2(1,1),Vector2(size.x-15,1),Vector2(size.x-1,15),Vector2(size.x-1,size.y-1),Vector2(15,size.y-1),Vector2(1,size.y-15)])
	draw_colored_polygon(shape, fill)
	draw_polyline(shape + PackedVector2Array([shape[0]]), UiTheme.FOCUS if highlighted else UiTheme.EDGE, 3.0 if highlighted else 1.0, true)
	draw_rect(Rect2(12, 9, 4, 15), UiTheme.ACCENT if available else UiTheme.MUTED)
	draw_line(Vector2(12,94),Vector2(size.x-12,94),Color("929da2"),1.0)
	_draw_icon(Rect2(10, 36, 48, 48), UiTheme.INK)
	var font := get_theme_default_font()
	if font == null: return
	var text_color := UiTheme.INK if available else UiTheme.MUTED
	draw_string(font, Vector2(24, 23), "行动卡", HORIZONTAL_ALIGNMENT_LEFT, 100, 18, UiTheme.MUTED)
	draw_string(font, Vector2(66, 66), card_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 74, 22, text_color)
	var short_status := status_text
	while font.get_string_size(short_status, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > size.x - 24 and short_status.length() > 2:
		short_status = short_status.left(short_status.length() - 2) + "…"
	draw_string(font, Vector2(12, 120), short_status, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 18, UiTheme.MUTED)

func _draw_icon(box: Rect2, tint: Color) -> void:
	# All card glyphs are fitted to the passed slot, never to fixed 45px art.
	var safe_box := box.grow(-3.0)
	var semantic_icon := MapFUIIcons.get_icon(card_id.to_lower())
	if semantic_icon != null:
		var icon_side: float = minf(safe_box.size.x, safe_box.size.y)
		var icon_rect: Rect2 = Rect2(safe_box.get_center() - Vector2.ONE * icon_side * .5, Vector2.ONE * icon_side)
		draw_texture_rect(semantic_icon, icon_rect, false, UiTheme.INK)
		return
	draw_circle(safe_box.get_center(), minf(safe_box.size.x,safe_box.size.y) * .32, Color("14191c"))

