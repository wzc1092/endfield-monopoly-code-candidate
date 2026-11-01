extends Control

## Presentation-only session sheet. The controller owns save, load and exit.
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")
const DesignFrame = preload("res://scripts/map_f_design_frame.gd")
const ProtocolButton = preload("res://scripts/map_f_protocol_button.gd")
const Router = preload("res://scripts/map_f_input_router.gd")
const Focus = preload("res://scripts/map_f_menu_focus.gd")

signal confirmed
signal canceled
signal custom_action(action: StringName)

var title: String = "确认操作":
	set(value):
		title = value
		if _title_label != null: _title_label.text = value
var dialog_text: String = "":
	set(value):
		dialog_text = value
		if _body != null: _body.text = value
var _title_label: Label
var _body: RichTextLabel
var _ok: Button
var _cancel: Button
var _actions: VBoxContainer
var _router = Router.new()
var _focus = Focus.new()
var _return_focus: Control

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_build_ui()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100

func _build_ui() -> void:
	theme = UiTheme.build()
	var shade := ColorRect.new()
	shade.color = Color(0.035, 0.045, 0.05, 0.76)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var frame := DesignFrame.new()
	frame.name = "SessionConfirmationFrame"
	frame.backdrop_enabled = false
	add_child(frame)
	var panel := PanelContainer.new()
	panel.name = "SessionConfirmationSheet"
	panel.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PANEL, UiTheme.EDGE, 0, 0))
	frame.add_child(panel)
	UiTheme.place(panel, Layout.centered_rect(Vector2(1120, 672)))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 0)
	panel.add_child(columns)
	var rail := PanelContainer.new()
	rail.custom_minimum_size = Vector2(252, 0)
	rail.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.BACKGROUND, UiTheme.BACKGROUND, 0, Layout.PANEL_PADDING))
	columns.add_child(rail)
	var rail_stack := VBoxContainer.new()
	rail_stack.add_theme_constant_override("separation", Layout.GAP)
	rail.add_child(rail_stack)
	rail_stack.add_child(_label("SESSION / 02", 19, UiTheme.ACCENT))
	rail_stack.add_child(_label("!", 152, UiTheme.ACCENT))
	rail_stack.add_child(_label("进度管理", 32, Color("eef2f3")))
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_stack.add_child(space)
	rail_stack.add_child(_label("请确认下一步\n\nEsc / B 返回", 21, Color("b8c2c8")))
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, Layout.PANEL_PADDING)
	columns.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", Layout.GAP)
	margin.add_child(content)
	_title_label = _label(title, 38, UiTheme.INK)
	_title_label.name = "SessionConfirmationTitle"
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_title_label)
	content.add_child(HSeparator.new())
	_body = RichTextLabel.new()
	_body.name = "SessionConfirmationBody"
	_body.text = dialog_text
	_body.bbcode_enabled = false
	_body.selection_enabled = false
	_body.custom_minimum_size = Vector2(0, 190)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_font_size_override("normal_font_size", 24)
	_body.add_theme_color_override("default_color", UiTheme.INK)
	content.add_child(_body)
	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", Layout.GAP)
	content.add_child(_actions)
	_ok = _button("确认操作", false)
	_ok.name = "SessionConfirm"
	_ok.pressed.connect(func(): hide(); confirmed.emit())
	_actions.add_child(_ok)
	_cancel = _button("继续当前对局", false)
	_cancel.name = "SessionCancel"
	_cancel.pressed.connect(_cancel_pressed)
	_actions.add_child(_cancel)

func _label(copy: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = copy
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(copy: String, primary: bool) -> Button:
	var button := ProtocolButton.new()
	button.configure(copy, "", "", primary, false, 25)
	button.custom_minimum_size = Vector2(0, Layout.PRIMARY_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button

func get_ok_button() -> Button:
	return _ok

func get_cancel_button() -> Button:
	return _cancel

func add_button(copy: String, _right: bool = false, action: String = "") -> Button:
	var button := _button(copy, true)
	button.pressed.connect(func(): custom_action.emit(StringName(action)))
	_actions.add_child(button)
	_actions.move_child(button, 0)
	return button

func popup_centered(_legacy_size: Vector2i = Vector2i.ZERO) -> void:
	_return_focus = get_viewport().gui_get_focus_owner()
	_router.reset()
	get_parent().move_child(self, get_parent().get_child_count() - 1)
	show()
	_cancel.grab_focus()

func _cancel_pressed() -> void:
	hide()
	canceled.emit()
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.call_deferred("grab_focus")

func _input(event: InputEvent) -> void:
	if not visible: return
	var command: String = str(_router.command_for_event(event).get("command", ""))
	if command == "CANCEL" or command == "PAUSE":
		_cancel_pressed()
	elif command == "CONFIRM":
		var focused := get_viewport().gui_get_focus_owner()
		if focused is Button and is_ancestor_of(focused) and focused.is_visible_in_tree() and not focused.disabled:
			focused.pressed.emit()
		else:
			_cancel.grab_focus()
	elif command in ["MENU_NEXT", "MENU_PREVIOUS", "ROUTE_NORTH", "ROUTE_SOUTH", "ROUTE_EAST", "ROUTE_WEST"]:
		_focus.focus_inside(self, get_viewport().gui_get_focus_owner(), command)
	if not command.is_empty(): get_viewport().set_input_as_handled()
