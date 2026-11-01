extends Control
## Read-only numbered field cards. Supplied text and parent actions stay intact.
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")
const UIIcons = preload("res://scripts/map_f_ui_icons.gd")

var _grid: GridContainer
var _entry_count := 0
var _columns := 2

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit_cards)

func configure(entries: Array, columns := 2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(_grid):
		remove_child(_grid)
		_grid.queue_free()
	_entry_count = entries.size()
	_columns = maxi(1, columns)
	_grid = GridContainer.new()
	_grid.name = "GuideSections"
	_grid.columns = _columns
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_grid.add_theme_constant_override("h_separation", Layout.GAP)
	_grid.add_theme_constant_override("v_separation", Layout.GAP)
	add_child(_grid)
	for index in range(entries.size()):
		var item: Dictionary = Dictionary(entries[index])
		var card := PanelContainer.new()
		card.name = "GuideSection_%02d" % (index + 1)
		card.theme = UiTheme.build()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UiTheme.panel(Color("e3e9ea"), Color("91a0a7"), 0, 0))
		_grid.add_child(card)
		var layout := HBoxContainer.new()
		layout.add_theme_constant_override("separation", 0)
		layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(layout)
		var rail := PanelContainer.new()
		rail.name = "GuideSectionIndex"
		rail.custom_minimum_size = Vector2(82, 0)
		rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rail.add_theme_stylebox_override("panel", UiTheme.panel(Color("273138"), Color("273138"), 0, Layout.COMPACT_PADDING))
		layout.add_child(rail)
		var rail_stack := VBoxContainer.new()
		rail_stack.add_theme_constant_override("separation", Layout.GAP)
		rail.add_child(rail_stack)
		var number := Label.new()
		number.text = "%02d" % (index + 1)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.add_theme_font_size_override("font_size", 34)
		number.add_theme_color_override("font_color", UiTheme.ACCENT)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rail_stack.add_child(number)
		var marker := ColorRect.new()
		marker.color = UiTheme.ACCENT
		marker.custom_minimum_size = Vector2(0, 3)
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rail_stack.add_child(marker)
		var code := Label.new()
		code.text = "FILE"
		code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		code.add_theme_font_size_override("font_size", 13)
		code.add_theme_color_override("font_color", Color("b6c4cb"))
		rail_stack.add_child(code)
		var margin := MarginContainer.new()
		margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for edge in ["margin_left", "margin_right", "margin_top", "margin_bottom"]: margin.add_theme_constant_override(edge, Layout.PANEL_PADDING)
		layout.add_child(margin)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", Layout.GAP)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(stack)
		var heading := HBoxContainer.new()
		heading.add_theme_constant_override("separation", Layout.GAP)
		stack.add_child(heading)
		var title := Label.new()
		title.name = "GuideTitle"
		title.text = str(item.get("title", ""))
		title.add_theme_color_override("font_color", UiTheme.INK)
		title.add_theme_font_size_override("font_size", 30)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heading.add_child(title)
		var icon_id := str(item.get("icon", ""))
		if not icon_id.is_empty():
			var icon := TextureRect.new()
			icon.texture = UIIcons.get_icon(icon_id.to_lower())
			icon.modulate = UiTheme.INK
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size = Vector2(48, 48)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			heading.add_child(icon)
		var rule := ColorRect.new()
		rule.color = Color("a5b2b8")
		rule.custom_minimum_size = Vector2(0, 1)
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(rule)
		var scroll := ScrollContainer.new()
		scroll.name = "GuideBodyScroll"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.focus_mode = Control.FOCUS_NONE
		stack.add_child(scroll)
		var body := Label.new()
		body.name = "GuideBody"
		body.text = str(item.get("body", ""))
		body.add_theme_color_override("font_color", UiTheme.INK)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", 25)
		body.add_theme_constant_override("line_spacing", 5)
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scroll.add_child(body)
	_fit_cards()

func _fit_cards() -> void:
	if not is_instance_valid(_grid) or _entry_count == 0: return
	var rows := ceili(float(_entry_count) / float(_columns))
	var card_width := maxf(0.0, (size.x - float(Layout.GAP) * float(_columns - 1)) / float(_columns))
	var card_height := maxf(0.0, (size.y - float(Layout.GAP) * float(rows - 1)) / float(rows))
	_grid.size = size
	for child in _grid.get_children():
		(child as Control).custom_minimum_size = Vector2(card_width, card_height)

