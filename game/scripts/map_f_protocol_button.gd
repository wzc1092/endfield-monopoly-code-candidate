class_name MapFProtocolButton
extends Button

## A native Button throughout: text, focus, shortcuts and pressed/toggled signals
## belong to Button. Only the engineering shell and geometric glyph are drawn.
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")

var glyph: String = ""
var subtitle: String = ""
var primary: bool = false
var selected: bool = false
var large: bool = false
var detail_font_size: int = 13
var _surface: Control
var _subtitle_label: Label

func configure(label: String, symbol := "", detail := "", is_primary := false, is_selected := false, font_size := 24) -> void:
	text = label
	glyph = symbol
	subtitle = detail
	primary = is_primary
	selected = is_selected
	large = not detail.is_empty()
	add_theme_font_size_override("font_size", font_size)
	_apply_native_style()
	queue_redraw()

func set_emphasis(is_primary: bool, is_selected := false, font_size := 24) -> void:
	primary = is_primary
	selected = is_selected
	add_theme_font_size_override("font_size", font_size)
	_apply_native_style()
	queue_redraw()

func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	_surface = Control.new()
	_surface.name = "ProtocolSurface"
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.show_behind_parent = true
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_surface)
	_surface.draw.connect(_draw_surface)
	_subtitle_label = Label.new()
	_subtitle_label.name = "ProtocolSubtitle"
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_label.add_theme_font_size_override("font_size", detail_font_size)
	_subtitle_label.clip_text = true
	add_child(_subtitle_label)
	for event_signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		event_signal.connect(queue_redraw)
	resized.connect(_apply_native_style)
	_apply_native_style()

func _apply_native_style() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT if not glyph.is_empty() else HORIZONTAL_ALIGNMENT_CENTER
	var content := StyleBoxEmpty.new()
	content.content_margin_left = (124.0 if large else 52.0) if not glyph.is_empty() else float(Layout.COMPACT_PADDING)
	content.content_margin_right = float(Layout.PANEL_PADDING if large else Layout.COMPACT_PADDING)
	content.content_margin_top = Layout.SMALL_GAP
	content.content_margin_bottom = 32.0 if large else float(Layout.SMALL_GAP)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, content)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		add_theme_color_override(state, UiTheme.INK)
	add_theme_color_override("font_disabled_color", UiTheme.MUTED)
	if _subtitle_label != null:
		_subtitle_label.text = subtitle
		_subtitle_label.visible = not subtitle.is_empty()
		_subtitle_label.position = Vector2(content.content_margin_left, size.y * 0.5 + 20.0)
		_subtitle_label.size = Vector2(maxf(0.0, size.x - content.content_margin_left - content.content_margin_right), 22.0)
		_subtitle_label.add_theme_color_override("font_color", UiTheme.MUTED if disabled else UiTheme.INK)
	queue_redraw()

func _draw() -> void:
	if _surface != null: _surface.queue_redraw()
	if _subtitle_label != null:
		var color: Color = UiTheme.MUTED if disabled else UiTheme.INK
		if _subtitle_label.get_theme_color("font_color") != color:
			_subtitle_label.add_theme_color_override("font_color", color)

func _outline(rect: Rect2, cut: float) -> PackedVector2Array:
	var p := rect.position
	var e := rect.end
	return PackedVector2Array([Vector2(p.x + cut, p.y), Vector2(e.x - cut * 0.55, p.y), Vector2(e.x, p.y + cut * 0.55), Vector2(e.x, e.y - cut), Vector2(e.x - cut, e.y), Vector2(p.x + cut * 0.55, e.y), Vector2(p.x, e.y - cut * 0.55), Vector2(p.x, p.y + cut)])

func _stroke(points: PackedVector2Array, color: Color, width := 1.0) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	_surface.draw_polyline(closed, color, width, true)

func _draw_surface() -> void:
	if size.x < 12.0 or size.y < 12.0: return
	var pressed: bool = is_pressed()
	var active: bool = selected or (toggle_mode and button_pressed)
	var fill: Color = UiTheme.ACCENT if primary else UiTheme.SELECTED if active else UiTheme.PANEL
	var ink: Color = UiTheme.MUTED if disabled else UiTheme.INK
	if disabled: fill = Color("bdc5c8")
	elif pressed: fill = fill.darkened(0.12)
	elif is_hovered(): fill = fill.lightened(0.08)
	var cut: float = minf(30.0 if large else 15.0, size.y * 0.28)
	var rect := Rect2(Vector2(2, 2), size - Vector2(4, 4))
	var points := _outline(rect, cut)
	_surface.draw_colored_polygon(points, fill)
	_stroke(points, Color("20272b"), 1.5)
	_stroke(_outline(rect.grow(-5.0), maxf(cut - 3.0, 2.0)), Color(ink.r, ink.g, ink.b, 0.48), 1.0)
	if has_focus() and not disabled:
		_stroke(_outline(rect.grow(-8.0), maxf(cut - 5.0, 2.0)), UiTheme.INK if primary else UiTheme.FOCUS, 2.5)
		_surface.draw_rect(Rect2(12, size.y * 0.5 - 8, 4, 16), UiTheme.INK if primary else UiTheme.ACCENT)
	if active and not primary:
		_surface.draw_rect(Rect2(cut + 8, 7, maxf(16.0, size.x - cut * 2.0 - 16.0), 3), UiTheme.INK)
	# Short parallel engineering hatches, bounded to the lower-right corner.
	for index in range(4):
		var x: float = size.x - cut - 9.0 - float(index) * 5.0
		_surface.draw_line(Vector2(x, size.y - 10), Vector2(x + 8, size.y - 22), Color(ink.r, ink.g, ink.b, 0.25), 1.0, true)
	if not glyph.is_empty():
		var side: float = 66.0 if large else minf(28.0, size.y - 22.0)
		var origin := Vector2(35.0 if large else 18.0, (size.y - side) * 0.5)
		_surface.draw_set_transform(origin, 0.0, Vector2.ONE * (side / 64.0))
		_draw_glyph(ink)
		_surface.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _line(from: Vector2, to: Vector2, color: Color, width := 5.0) -> void:
	_surface.draw_line(from, to, color, width, true)

func _poly(points: Array, color: Color) -> void:
	_surface.draw_colored_polygon(PackedVector2Array(points), color)

func _draw_glyph(ink: Color) -> void:
	match glyph:
		"start", "arrow":
			_poly([Vector2(6, 8), Vector2(6, 56), Vector2(48, 32)], ink)
			_surface.draw_rect(Rect2(50, 14, 7, 36), ink)
		"continue", "save":
			_poly([Vector2(5, 13), Vector2(24, 13), Vector2(30, 20), Vector2(56, 20), Vector2(56, 24), Vector2(17, 24), Vector2(7, 53), Vector2(5, 53)], ink)
			_poly([Vector2(20, 28), Vector2(62, 28), Vector2(49, 55), Vector2(10, 55)], ink)
		"manual":
			_poly([Vector2(5, 9), Vector2(24, 13), Vector2(29, 19), Vector2(29, 56), Vector2(22, 50), Vector2(5, 46)], ink)
			_poly([Vector2(35, 19), Vector2(40, 13), Vector2(59, 9), Vector2(59, 46), Vector2(42, 50), Vector2(35, 56)], ink)
			for row in range(3):
				_line(Vector2(11, 21 + row * 8), Vector2(23, 24 + row * 8), UiTheme.PANEL, 2)
			_line(Vector2(32, 20), Vector2(32, 56), ink, 2)
		"settings":
			_surface.draw_rect(Rect2(4, 7, 46, 34), ink, false, 5)
			_line(Vector2(24, 42), Vector2(24, 52), ink, 5)
			_line(Vector2(12, 53), Vector2(32, 53), ink, 5)
			_surface.draw_circle(Vector2(47, 45), 13, ink, false, 5, true)
			for index in range(8):
				var direction := Vector2.from_angle(float(index) * TAU / 8.0)
				_line(Vector2(47, 45) + direction * 13, Vector2(47, 45) + direction * 18, ink, 5)
		"exit":
			_line(Vector2(27, 7), Vector2(54, 7), ink, 6)
			_line(Vector2(54, 7), Vector2(54, 57), ink, 6)
			_line(Vector2(54, 57), Vector2(27, 57), ink, 6)
			_poly([Vector2(4, 32), Vector2(21, 17), Vector2(21, 26), Vector2(40, 26), Vector2(40, 38), Vector2(21, 38), Vector2(21, 47)], ink)
		"overview":
			for index in range(4):
				_surface.draw_rect(Rect2(6 + (index % 2) * 29, 6 + floori(float(index) / 2.0) * 29, 21, 21), ink, index != 1, 4 if index == 1 else -1)
		"follow":
			_surface.draw_circle(Vector2(32, 32), 18, ink, false, 5, true)
			_surface.draw_circle(Vector2(32, 32), 6, ink)
			for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				_line(Vector2(32, 32) + direction * 22, Vector2(32, 32) + direction * 30, ink, 4)
		"map":
			_poly([Vector2(6, 12), Vector2(22, 6), Vector2(22, 49), Vector2(6, 56)], ink)
			_poly([Vector2(26, 7), Vector2(40, 14), Vector2(40, 57), Vector2(26, 49)], ink)
			_poly([Vector2(44, 14), Vector2(59, 7), Vector2(59, 49), Vector2(44, 57)], ink)
		"menu":
			for index in range(3):
				_surface.draw_rect(Rect2(8, 12 + index * 16, 7, 7), ink)
				_surface.draw_rect(Rect2(23, 12 + index * 16, 34, 7), ink)
		"die":
			_poly([Vector2(32, 2), Vector2(59, 17), Vector2(32, 33), Vector2(5, 17)], ink)
			_poly([Vector2(5, 22), Vector2(29, 36), Vector2(29, 62), Vector2(5, 48)], ink)
			_poly([Vector2(35, 36), Vector2(59, 22), Vector2(59, 48), Vector2(35, 62)], ink)
			var pip: Color = UiTheme.ACCENT if primary else UiTheme.PANEL
			for point in [Vector2(25, 13), Vector2(39, 21), Vector2(13, 33), Vector2(23, 49), Vector2(46, 44)]: _surface.draw_circle(point, 3, pip)
		"return":
			_poly([Vector2(6, 31), Vector2(26, 12), Vector2(26, 24), Vector2(57, 24), Vector2(57, 38), Vector2(26, 38), Vector2(26, 50)], ink)
		_:
			_poly([Vector2(10, 7), Vector2(33, 32), Vector2(10, 57), Vector2(23, 57), Vector2(47, 32), Vector2(23, 7)], ink)
