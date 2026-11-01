extends Control

## Presentation memory only. The controller supplies already public strings.
signal expanded_changed(expanded: bool)

const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")
const ProtocolButton = preload("res://scripts/map_f_protocol_button.gd")
const MAX_ENTRIES: int = 30
const PANEL_WIDTH: float = 448.0
const COLLAPSED_HEIGHT: float = 64.0
const EXPANDED_HEIGHT: float = 448.0

var _entries: Array[Dictionary] = []
var _expanded: bool = false
var _toggle: Button
var _details: VBoxContainer
var _body: RichTextLabel
var _older: Button
var _newer: Button
var _render_revision: int = 0

func _ready() -> void:
	name = "MatchJournalHud"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	theme = UiTheme.build()
	UiTheme.place(self, Rect2(Layout.SAFE_MARGIN, Layout.SAFE_MARGIN + 64 + Layout.GAP, PANEL_WIDTH, COLLAPSED_HEIGHT))
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var surface := UiTheme.panel(Color("232b30f5"), UiTheme.EDGE, 0, Layout.SMALL_GAP)
	surface.border_width_left = 3
	surface.border_color = UiTheme.ACCENT
	panel.add_theme_stylebox_override("panel", surface)
	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", Layout.SMALL_GAP)
	panel.add_child(stack)
	_toggle = ProtocolButton.new()
	_toggle.name = "JournalToggle"
	_toggle.focus_mode = Control.FOCUS_ALL
	_toggle.custom_minimum_size = Vector2(0, Layout.COMPACT_HEIGHT)
	UiTheme.button(_toggle, false, false, 23)
	_toggle.pressed.connect(_on_toggle_pressed)
	stack.add_child(_toggle)
	_details = VBoxContainer.new()
	_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation", Layout.SMALL_GAP)
	stack.add_child(_details)
	var hint: Label = Label.new()
	hint.text = "最近 30 条公开结果 · 新记录在上"
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color("c9d0d4"))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details.add_child(hint)
	_body = RichTextLabel.new()
	_body.name = "JournalPublicEntries"
	_body.custom_minimum_size = Vector2(0, 260)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.bbcode_enabled = false
	_body.scroll_active = true
	_body.scroll_following = false
	_body.selection_enabled = false
	_body.focus_mode = Control.FOCUS_NONE
	_body.mouse_filter = Control.MOUSE_FILTER_STOP
	_body.add_theme_font_size_override("normal_font_size", 22)
	_body.add_theme_color_override("default_color", Color("eef2f3"))
	_details.add_child(_body)
	var paging: HBoxContainer = HBoxContainer.new()
	paging.add_theme_constant_override("separation", Layout.SMALL_GAP)
	_details.add_child(paging)
	_newer = _scroll_button("向上回看", paging, -1.0)
	_older = _scroll_button("向下回看", paging, 1.0)
	_details.hide()
	_render()

func clear_journal() -> void:
	_entries.clear()
	set_expanded(false)
	_render()

func append_entry(day: int, public_names: String, public_text: String, event_key: String = "") -> void:
	var text: String = public_text.strip_edges()
	if text.is_empty():
		return
	if not event_key.is_empty():
		for record: Dictionary in _entries:
			if str(record.get("key", "")) == event_key:
				return
	_entries.append({"day": maxi(1, day), "names": public_names.strip_edges(), "text": text.left(240), "key": event_key})
	while _entries.size() > MAX_ENTRIES:
		_entries.pop_front()
	_render()

func set_expanded(expanded: bool) -> void:
	var changed: bool = _expanded != expanded
	_expanded = expanded
	size = Vector2(PANEL_WIDTH, EXPANDED_HEIGHT if _expanded else COLLAPSED_HEIGHT)
	if _details != null:
		_details.visible = _expanded
	_update_toggle()
	if changed:
		expanded_changed.emit(_expanded)

func is_expanded() -> bool:
	return _expanded

func _on_toggle_pressed() -> void:
	set_expanded(not _expanded)

func _scroll_button(caption: String, host: HBoxContainer, direction: float) -> Button:
	var button: Button = ProtocolButton.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(0, Layout.COMPACT_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.button(button, false, false, 21)
	button.pressed.connect(_scroll_by_page.bind(direction))
	host.add_child(button)
	return button

func _scroll_by_page(direction: float) -> void:
	if _body == null:
		return
	var bar: VScrollBar = _body.get_v_scroll_bar()
	bar.value += direction * maxf(40.0, bar.page * 0.8)

func _update_toggle() -> void:
	if _toggle == null:
		return
	_toggle.text = "公开记录  %02d / 30   %s" % [_entries.size(), "−" if _expanded else "+"]
	_toggle.tooltip_text = "只记已公开结果；不会暂停对局。按此按钮展开或收起。"

func _render() -> void:
	_update_toggle()
	if _body == null:
		return
	var old_scroll: float = _body.get_v_scroll_bar().value
	_render_revision += 1
	_body.clear()
	if _entries.is_empty():
		_body.push_color(Color("b8c2c8"))
		_body.add_text("公开结果将在这里留下记录。\n\n新局和读档开始后重新记录，不回读存档历史。")
		_body.pop()
	else:
		for index in range(_entries.size() - 1, -1, -1):
			var record: Dictionary = _entries[index]
			var names: String = str(record.get("names", ""))
			_body.push_color(UiTheme.ACCENT)
			_body.push_font_size(18)
			_body.add_text("第 %d 日%s\n" % [int(record.day), " · " + names if not names.is_empty() else " · 对局公开结果"])
			_body.pop()
			_body.pop()
			_body.push_font_size(22)
			_body.add_text(str(record.text) + "\n\n")
			_body.pop()
	_newer.disabled = _entries.is_empty()
	_older.disabled = _entries.is_empty()
	call_deferred("_restore_scroll", old_scroll, _render_revision)

func _restore_scroll(value: float, revision: int) -> void:
	if _body == null or revision != _render_revision:
		return
	_body.get_v_scroll_bar().value = value
