extends Control

signal action_requested(action: String)
const Router = preload("res://scripts/map_f_input_router.gd")
const Focus = preload("res://scripts/map_f_menu_focus.gd")
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")
const ProtocolButton = preload("res://scripts/map_f_protocol_button.gd")
const DesignFrame = preload("res://scripts/map_f_design_frame.gd")
var _router := Router.new()
var _focus := Focus.new()
var _previous_pause := false
var _holds_pause := false
var _stack: VBoxContainer
var _note: Label
var _save: Button
var _return: Button
var _resume: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.04,0.055,0.065,0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var frame := DesignFrame.new()
	frame.backdrop_enabled = false
	add_child(frame)
	var center := PanelContainer.new()
	center.theme = UiTheme.build()
	center.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.PANEL, UiTheme.EDGE, 0, 0))
	frame.add_child(center)
	UiTheme.place(center, Layout.centered_rect(Vector2(1240, 800)))
	var shell := HBoxContainer.new()
	shell.add_theme_constant_override("separation",0)
	center.add_child(shell)
	var rail := PanelContainer.new()
	rail.custom_minimum_size = Vector2(440,0)
	rail.add_theme_stylebox_override("panel",UiTheme.panel(Color("232b30"),Color("232b30"),0,Layout.PANEL_PADDING))
	shell.add_child(rail)
	var rail_copy := VBoxContainer.new()
	rail_copy.add_theme_constant_override("separation",Layout.GAP)
	rail.add_child(rail_copy)
	var code := Label.new()
	code.text = "SESSION / PAUSED"
	code.add_theme_font_size_override("font_size",20)
	code.add_theme_color_override("font_color",UiTheme.ACCENT)
	rail_copy.add_child(code)
	var glyph := Label.new()
	glyph.text = "Ⅱ"
	glyph.add_theme_font_size_override("font_size",164)
	glyph.add_theme_color_override("font_color",UiTheme.ACCENT)
	rail_copy.add_child(glyph)
	var pause_title := Label.new()
	pause_title.text = "稍作休整"
	pause_title.add_theme_font_size_override("font_size",44)
	pause_title.add_theme_color_override("font_color",Color("eef2f3"))
	rail_copy.add_child(pause_title)
	var rail_note := Label.new()
	rail_note.text = "当前回合已暂停。\n\n继续对局，\n或在此整理进度与设置。"
	rail_note.add_theme_font_size_override("font_size",24)
	rail_note.add_theme_color_override("font_color",Color("c9d0d4"))
	rail_copy.add_child(rail_note)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side, Layout.PANEL_PADDING)
	shell.add_child(margin)
	_stack = VBoxContainer.new()
	_stack.custom_minimum_size = Vector2(752,0)
	_stack.add_theme_constant_override("separation",Layout.GAP)
	margin.add_child(_stack)
	var title := Label.new()
	title.text = "对局已暂停"
	title.add_theme_font_size_override("font_size",42)
	title.add_theme_color_override("font_color",UiTheme.INK)
	_stack.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "准备好后，继续当前回合"
	subtitle.add_theme_font_size_override("font_size",22)
	subtitle.add_theme_color_override("font_color",UiTheme.MUTED)
	_stack.add_child(subtitle)
	_section_label("当前对局")
	_resume = _button("继续对局", "RESUME")
	var management := GridContainer.new()
	management.columns = 2
	management.add_theme_constant_override("h_separation",Layout.GAP)
	management.add_theme_constant_override("v_separation",Layout.GAP)
	_stack.add_child(management)
	_save = _button("保存当前进度", "SAVE")
	var load_button := _button("读取已存进度", "LOAD")
	var handbook_button := _button("玩法手册", "HANDBOOK")
	var settings_button := _button("显示与声音设置", "SETTINGS")
	for button_value in [_save, load_button, handbook_button, settings_button]:
		var button: Button = button_value as Button
		_stack.remove_child(button)
		management.add_child(button)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stack.add_child(spacer)
	_section_label("离开对局")
	var departures := HBoxContainer.new()
	departures.add_theme_constant_override("separation",Layout.GAP)
	_stack.add_child(departures)
	_return = _button("返回选角", "RETURN")
	var quit_button := _button("退出游戏…", "QUIT")
	for button_value in [_return, quit_button]:
		var button: Button = button_value as Button
		_stack.remove_child(button)
		departures.add_child(button)
	_note = Label.new()
	_note.add_theme_font_size_override("font_size",20)
	_note.add_theme_color_override("font_color",UiTheme.MUTED)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stack.add_child(_note)
	hide()

func _section_label(text_value: String) -> void:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size",20)
	label.add_theme_color_override("font_color",UiTheme.MUTED)
	_stack.add_child(label)

func _button(title: String, action: String) -> Button:
	var button := ProtocolButton.new()
	button.name = "Pause_" + action
	var glyph: String = str({"RESUME":"start", "SAVE":"save", "LOAD":"continue", "HANDBOOK":"manual", "SETTINGS":"settings", "RETURN":"return", "QUIT":"exit"}.get(action, ""))
	button.configure(title, glyph, "", action == "RESUME", false, 28)
	button.custom_minimum_size = Vector2(752 if action == "RESUME" else 368,80 if action == "RESUME" else 72)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.button(button, action == "RESUME", false, 28)
	if action == "QUIT":
		button.tooltip_text = "退出前仍会显示确认窗口"
	button.pressed.connect(func(): action_requested.emit(action))
	_stack.add_child(button)
	return button

func present(can_save: bool, can_return: bool, message := "") -> void:
	if not _holds_pause:
		_previous_pause = get_tree().paused
		_holds_pause = true
		get_tree().paused = true
	_save.disabled = not can_save
	_return.disabled = not can_return
	_note.text = message if not message.is_empty() else "方向键选择，A／Enter 确认。B／Esc／Start 继续。\n掷骰前或回合结束时可保存；行走与电脑回合可先继续，完成后再返回选角。"
	show()
	_resume.grab_focus()

func dismiss() -> void:
	hide()
	if _holds_pause:
		get_tree().paused = _previous_pause
		_holds_pause = false
	_router.reset()

func show_feedback(message: String) -> void: _note.text = message

func _input(event: InputEvent) -> void:
	if not visible: return
	var translated := _router.command_for_event(event)
	var command := str(translated.get("command", ""))
	if command in ["CANCEL", "PAUSE"]:
		action_requested.emit("RESUME")
		get_viewport().set_input_as_handled()
	elif command.begins_with("ROUTE_") or command in ["MENU_NEXT", "MENU_PREVIOUS"]:
		if _focus.focus_inside(self,get_viewport().gui_get_focus_owner(),command): get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if _holds_pause: get_tree().paused = _previous_pause


