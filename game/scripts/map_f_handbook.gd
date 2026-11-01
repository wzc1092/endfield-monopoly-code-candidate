extends Control
## Presentation-only pause handbook. Text and pause ownership remain in the parent.

const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")
const DesignFrame = preload("res://scripts/map_f_design_frame.gd")
const ProtocolButton = preload("res://scripts/map_f_protocol_button.gd")
const InputRouter = preload("res://scripts/map_f_input_router.gd")
const MenuFocus = preload("res://scripts/map_f_menu_focus.gd")
const PANEL_RECT := Rect2(144.0, 64.0, 1632.0, 952.0)

signal closed

var _router = InputRouter.new()
var _menu_focus = MenuFocus.new()
var _pages: Array[Dictionary] = []
var _page_index: int = 0
var _panel: PanelContainer
var _heading: Label
var _page_counter: Label
var _page_title: Label
var _body: RichTextLabel
var _previous_button: Button
var _next_button: Button
var _return_button: Button
var _scroll_axis: float = 0.0
var _chapters: VBoxContainer
var _chapter_buttons: Array[Button] = []
var _document_marker: Label
var _index_status: Label

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    InputRouter.install_menu_bindings()
    _build_ui()
    hide()

func present(pages: Array[Dictionary], heading: String = "玩法手册", return_label: String = "返回暂停") -> void:
    _pages.clear()
    for entry_value in pages:
        var entry: Dictionary = entry_value
        _pages.append({"title": str(entry.get("title", "")), "body": str(entry.get("body", ""))})
    _page_index = 0
    _scroll_axis = 0.0
    _router.reset()
    _heading.text = heading
    _return_button.text = return_label
    _rebuild_chapters()
    _update_page()
    show()
    # Focus alone never emits pressed or changes the page.
    _return_button.call_deferred("grab_focus")

func hide_handbook() -> void:
    var was_visible: bool = visible
    _scroll_axis = 0.0
    _router.reset()
    hide()
    if was_visible:
        closed.emit()

func _build_ui() -> void:
    var blocker := ColorRect.new()
    blocker.name = "HandbookBlocker"
    blocker.color = Color(0.025, 0.04, 0.055, 0.76)
    blocker.mouse_filter = Control.MOUSE_FILTER_STOP
    blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(blocker)
    var frame := DesignFrame.new()
    frame.name = "HandbookDesignFrame"
    frame.backdrop_enabled = false
    add_child(frame)
    _panel = PanelContainer.new()
    _panel.name = "HandbookPanel"
    _panel.mouse_filter = Control.MOUSE_FILTER_STOP
    _panel.theme = UiTheme.build()
    _panel.add_theme_stylebox_override("panel", UiTheme.panel(Color("232b30"), UiTheme.EDGE, 0, Layout.PANEL_PADDING))
    frame.add_child(_panel)
    UiTheme.place(_panel, PANEL_RECT)
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", Layout.GAP)
    _panel.add_child(content)
    var header := HBoxContainer.new()
    header.custom_minimum_size = Vector2(0, 52)
    header.add_theme_constant_override("separation", Layout.GAP)
    content.add_child(header)
    var marker := Label.new()
    marker.text = "FIELD MANUAL"
    marker.add_theme_font_size_override("font_size", 18)
    marker.add_theme_color_override("font_color", UiTheme.ACCENT)
    marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    header.add_child(marker)
    _heading = Label.new()
    _heading.name = "HandbookHeading"
    _heading.text = "玩法手册"
    _heading.add_theme_font_size_override("font_size", 30)
    _heading.add_theme_color_override("font_color", Color("edf1f0"))
    _heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(_heading)
    var header_hint := Label.new()
    header_hint.text = "章节索引  /  操作与规则"
    header_hint.add_theme_font_size_override("font_size", 18)
    header_hint.add_theme_color_override("font_color", Color("acb9bf"))
    header_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    header.add_child(header_hint)
    var reading_row := HBoxContainer.new()
    reading_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
    reading_row.add_theme_constant_override("separation", Layout.GAP)
    content.add_child(reading_row)
    var index_panel := PanelContainer.new()
    index_panel.custom_minimum_size = Vector2(342, 0)
    index_panel.add_theme_stylebox_override("panel", UiTheme.panel(Color("171e22"), Color("66757c"), 0, Layout.COMPACT_PADDING))
    reading_row.add_child(index_panel)
    var chapter_column := VBoxContainer.new()
    chapter_column.add_theme_constant_override("separation", Layout.GAP)
    index_panel.add_child(chapter_column)
    var chapter_label := Label.new()
    chapter_label.text = "目录  /  INDEX"
    chapter_label.add_theme_font_size_override("font_size", 22)
    chapter_label.add_theme_color_override("font_color", Color("edf1f0"))
    chapter_column.add_child(chapter_label)
    _index_status = Label.new()
    _index_status.add_theme_font_size_override("font_size", 17)
    _index_status.add_theme_color_override("font_color", Color("acb9bf"))
    chapter_column.add_child(_index_status)
    var chapter_scroll := ScrollContainer.new()
    chapter_scroll.name = "HandbookChapterScroll"
    chapter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    chapter_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    chapter_scroll.follow_focus = true
    chapter_column.add_child(chapter_scroll)
    _chapters = VBoxContainer.new()
    _chapters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _chapters.add_theme_constant_override("separation", Layout.SMALL_GAP)
    chapter_scroll.add_child(_chapters)
    var index_hint := Label.new()
    index_hint.text = "上下 / Tab 选择章节\nA / Enter 打开"
    index_hint.add_theme_font_size_override("font_size", 17)
    index_hint.add_theme_color_override("font_color", Color("acb9bf"))
    chapter_column.add_child(index_hint)
    var document := PanelContainer.new()
    document.name = "HandbookReadingSurface"
    document.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    document.size_flags_vertical = Control.SIZE_EXPAND_FILL
    document.add_theme_stylebox_override("panel", UiTheme.panel(Color("e8ecec"), Color("c6cfd2"), 0, Layout.PANEL_PADDING))
    reading_row.add_child(document)
    var reading_column := VBoxContainer.new()
    reading_column.add_theme_constant_override("separation", Layout.GAP)
    document.add_child(reading_column)
    _document_marker = Label.new()
    _document_marker.name = "HandbookDocumentNumber"
    _document_marker.add_theme_font_size_override("font_size", 18)
    _document_marker.add_theme_color_override("font_color", UiTheme.MUTED)
    reading_column.add_child(_document_marker)
    _page_title = Label.new()
    _page_title.name = "HandbookPageTitle"
    _page_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _page_title.add_theme_font_size_override("font_size", 38)
    _page_title.add_theme_color_override("font_color", UiTheme.INK)
    reading_column.add_child(_page_title)
    var title_rule := ColorRect.new()
    title_rule.color = UiTheme.INK
    title_rule.custom_minimum_size = Vector2(0, 2)
    title_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
    reading_column.add_child(title_rule)
    _body = RichTextLabel.new()
    _body.name = "HandbookBody"
    _body.bbcode_enabled = false
    _body.fit_content = false
    _body.scroll_active = true
    _body.scroll_following = false
    _body.selection_enabled = true
    _body.focus_mode = Control.FOCUS_NONE
    _body.mouse_filter = Control.MOUSE_FILTER_STOP
    _body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    for font_key in ["normal_font_size", "bold_font_size", "italics_font_size"]:
        _body.add_theme_font_size_override(font_key, 27)
    _body.add_theme_color_override("default_color", UiTheme.INK)
    _body.add_theme_constant_override("line_separation", Layout.SMALL_GAP)
    reading_column.add_child(_body)
    var reading_hint := Label.new()
    reading_hint.text = "滚轮 / PageUp·PageDown / 右摇杆：滚动正文"
    reading_hint.add_theme_font_size_override("font_size", 18)
    reading_hint.add_theme_color_override("font_color", UiTheme.MUTED)
    reading_column.add_child(reading_hint)
    var actions := HBoxContainer.new()
    actions.name = "HandbookActions"
    actions.add_theme_constant_override("separation", Layout.GAP)
    content.add_child(actions)
    var hint := Label.new()
    hint.text = "左右 / LB·RB 翻页  ·  B / Esc 返回"
    hint.add_theme_font_size_override("font_size", 18)
    hint.add_theme_color_override("font_color", Color("acb9bf"))
    hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    actions.add_child(hint)
    _previous_button = _make_button("HandbookPrevious", "上一页", false)
    _previous_button.pressed.connect(_go_previous)
    actions.add_child(_previous_button)
    _page_counter = Label.new()
    _page_counter.name = "HandbookPageCounter"
    _page_counter.custom_minimum_size = Vector2(164, 0)
    _page_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _page_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _page_counter.add_theme_font_size_override("font_size", 21)
    _page_counter.add_theme_color_override("font_color", UiTheme.ACCENT)
    actions.add_child(_page_counter)
    _next_button = _make_button("HandbookNext", "下一页", false)
    _next_button.pressed.connect(_go_next)
    actions.add_child(_next_button)
    _return_button = _make_button("HandbookReturn", "返回暂停", true)
    _return_button.custom_minimum_size.x = 256
    _return_button.pressed.connect(hide_handbook)
    actions.add_child(_return_button)
    _update_page()

func _make_button(node_name: String, text_value: String, primary: bool) -> Button:
    var button := ProtocolButton.new()
    button.name = node_name
    button.configure(text_value, "return" if node_name in ["HandbookReturn", "HandbookPrevious"] else "arrow", "", primary, false, 24)
    button.custom_minimum_size = Vector2(184, Layout.PRIMARY_HEIGHT)
    button.focus_mode = Control.FOCUS_ALL
    return button

func _rebuild_chapters() -> void:
    for child in _chapters.get_children():
        _chapters.remove_child(child)
        child.queue_free()
    _chapter_buttons.clear()
    for index in range(_pages.size()):
        var entry: Dictionary = _pages[index]
        var button := ProtocolButton.new()
        button.name = "HandbookChapter_%d" % index
        button.configure("%02d  /  %s" % [index + 1, str(entry.get("title", ""))], "", "", false, index == _page_index, 21)
        button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        button.tooltip_text = str(entry.get("title", ""))
        button.custom_minimum_size = Vector2(294, Layout.PRIMARY_HEIGHT)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.focus_mode = Control.FOCUS_ALL
        button.pressed.connect(_select_chapter.bind(index))
        _chapters.add_child(button)
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        _chapter_buttons.append(button)

func _select_chapter(index: int) -> void:
    if index < 0 or index >= _pages.size():
        return
    _page_index = index
    _update_page()

func _update_page() -> void:
    if _pages.is_empty():
        _page_counter.text = "章节 0 / 0"
        _page_title.text = "暂无手册内容"
        _body.text = "当前尚未提供手册文案。请选择返回暂停。"
    else:
        _page_index = clampi(_page_index, 0, _pages.size() - 1)
        var entry: Dictionary = _pages[_page_index]
        _page_counter.text = "章节 %d / %d" % [_page_index + 1, _pages.size()]
        _page_title.text = str(entry.get("title", ""))
        _body.text = str(entry.get("body", ""))
    _index_status.text = "共 %d 个章节" % _pages.size()
    _document_marker.text = "CHAPTER %02d  /  章节档案" % (_page_index + 1) if not _pages.is_empty() else "CHAPTER —  /  章节档案"
    for index in range(_chapter_buttons.size()):
        (_chapter_buttons[index] as ProtocolButton).set_emphasis(false, index == _page_index, 21)
        _chapter_buttons[index].alignment = HORIZONTAL_ALIGNMENT_LEFT
    _previous_button.disabled = _pages.is_empty() or _page_index <= 0
    _next_button.disabled = _pages.is_empty() or _page_index >= _pages.size() - 1
    _body.get_v_scroll_bar().value = 0.0
    _body.call_deferred("scroll_to_line", 0)
    _wire_focus()

func _wire_focus() -> void:
    var active: Array[Control] = []
    for chapter in _chapter_buttons:
        chapter.focus_mode = Control.FOCUS_ALL
        active.append(chapter)
    for value in [_previous_button, _next_button, _return_button]:
        var button: Button = value as Button
        button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
        if not button.disabled:
            active.append(button)
    for index in range(active.size()):
        var button: Control = active[index]
        var previous: Control = active[(index - 1 + active.size()) % active.size()]
        var next: Control = active[(index + 1) % active.size()]
        button.focus_previous = button.get_path_to(previous)
        button.focus_next = button.get_path_to(next)
        button.focus_neighbor_top = button.get_path_to(previous)
        button.focus_neighbor_bottom = button.get_path_to(next)
        button.focus_neighbor_left = button.get_path_to(previous)
        button.focus_neighbor_right = button.get_path_to(next)
    var focused: Control = get_viewport().gui_get_focus_owner()
    if focused is BaseButton and (focused as BaseButton).disabled and is_ancestor_of(focused):
        _return_button.call_deferred("grab_focus")

func _go_previous() -> void:
    if _pages.is_empty() or _page_index <= 0:
        return
    _page_index -= 1
    _update_page()

func _go_next() -> void:
    if _pages.is_empty() or _page_index >= _pages.size() - 1:
        return
    _page_index += 1
    _update_page()

func _input(event: InputEvent) -> void:
    if not is_visible_in_tree():
        return
    # Popup owns its keys first; never page, return, or move focus behind it.
    if _menu_focus.has_native_popup(self):
        return
    if event is InputEventJoypadMotion:
        var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
        if motion.axis == JOY_AXIS_RIGHT_Y:
            _scroll_axis = motion.axis_value if absf(motion.axis_value) >= 0.20 else 0.0
            get_viewport().set_input_as_handled()
            return
    if event is InputEventKey:
        var key: InputEventKey = event as InputEventKey
        if key.pressed and not key.echo:
            if key.keycode == KEY_PAGEUP or key.keycode == KEY_PAGEDOWN:
                var direction: float = -1.0 if key.keycode == KEY_PAGEUP else 1.0
                var scrollbar: VScrollBar = _body.get_v_scroll_bar()
                scrollbar.value += direction * maxf(180.0, _body.size.y * 0.78)
                get_viewport().set_input_as_handled()
                return
    var translated: Dictionary = _router.command_for_event(event)
    var command: String = str(translated.get("command", ""))
    var device: String = str(translated.get("device", ""))
    match command:
        "CANCEL":
            hide_handbook()
            get_viewport().set_input_as_handled()
        "ROUTE_WEST":
            _go_previous()
            get_viewport().set_input_as_handled()
        "ROUTE_EAST":
            _go_next()
            get_viewport().set_input_as_handled()
        "MENU_PREVIOUS", "MENU_NEXT":
            if device == "GAMEPAD":
                if command == "MENU_PREVIOUS":
                    _go_previous()
                else:
                    _go_next()
                # LB/RB also maps to native focus actions; consume once here.
                get_viewport().set_input_as_handled()
            # Keyboard Tab/Shift-Tab remains native focus navigation.
        "ROUTE_NORTH", "ROUTE_SOUTH":
            var focus_command: String = "MENU_PREVIOUS" if command == "ROUTE_NORTH" else "MENU_NEXT"
            _menu_focus.focus_inside(self, get_viewport().gui_get_focus_owner(), focus_command)
            get_viewport().set_input_as_handled()
        "CONFIRM":
            # Enter/A stays with the focused native Button. Never emit pressed
            # from this input handler, so native acceptance cannot activate twice.
            pass

func _process(delta: float) -> void:
    if not is_visible_in_tree() or absf(_scroll_axis) < 0.20:
        return
    if _menu_focus.has_native_popup(self):
        return
    _body.get_v_scroll_bar().value += _scroll_axis * 560.0 * delta


