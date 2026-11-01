extends Control
class_name MapFDisplaySettings

# REBUILD02_A_AUXILIARY
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")
const ProtocolButton = preload("res://scripts/map_f_protocol_button.gd")
const DesignFrame = preload("res://scripts/map_f_design_frame.gd")

signal applied(options: Dictionary)
signal closed

const PANEL_SIZE := Vector2(1320.0, 832.0)
const FOOTER_TEXT := "应用后保存到本机；返回不应用未确认的修改。显示、行走节奏与声音不改变对局规则。"
const FPS_LOCKED_FEEDBACK := "本次启动已指定帧率上限，保留启动设置。"
const AUDIO_VOLUME_VALUES := [0.0, -3.0, -8.0, -18.0]

var _blocker: ColorRect
var _panel: PanelContainer
var _display_mode: OptionButton
var _display_fps: OptionButton
var _animation_speed: OptionButton
var _audio_volume: OptionButton
var _music_volume: OptionButton
var _sfx_volume: OptionButton
var _audio_enabled: OptionButton
var _feedback: Label
var _focus_controls: Array[Control] = []
var _default_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	hide()

func present(options: Dictionary, fps_locked: bool = false) -> void:
	var fullscreen := bool(options.get("fullscreen", false))
	var fps := int(options.get("fps", 60))
	if fps != 30 and fps != 60:
		fps = 60

	_select_option_by_id(_display_mode, 1 if fullscreen else 0)
	_select_option_by_id(_display_fps, fps)
	var speed := float(options.get("animation_speed", 1.5))
	var speed_id := 10 if speed < 1.25 else 20 if speed >= 1.75 else 15
	_select_option_by_id(_animation_speed, speed_id)
	_select_nearest_audio_volume(float(options.get("audio_volume_db", 0.0)))
	_select_nearest_audio_volume(float(options.get("music_volume_db", 0.0)), _music_volume)
	_select_nearest_audio_volume(float(options.get("sfx_volume_db", 0.0)), _sfx_volume)
	_select_option_by_id(_audio_enabled, 1 if bool(options.get("audio_enabled", true)) else 0)
	_refresh_sound_controls()
	_display_fps.disabled = fps_locked
	_refresh_native_focus()
	_feedback.text = FPS_LOCKED_FEEDBACK if fps_locked else "修改后需选择“应用并保存”；返回不应用本次修改。"
	show()
	_display_mode.call_deferred("grab_focus")

func hide_settings() -> void:
	hide()
	closed.emit()

func show_feedback(message: String) -> void:
	_feedback.text = message

func _build_ui() -> void:
	_blocker = ColorRect.new()
	_blocker.name = "DisplaySettingsBlocker"
	_blocker.color = Color(0.04,0.055,0.065,0.76)
	_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_blocker)
	var frame := DesignFrame.new()
	frame.name = "DisplayDesignFrame"
	frame.backdrop_enabled = false
	add_child(frame)
	_panel = PanelContainer.new()
	_panel.name = "DisplaySettingsPanel"
	_panel.theme = UiTheme.build()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel",UiTheme.panel(UiTheme.PANEL,UiTheme.EDGE,0,0))
	frame.add_child(_panel)
	UiTheme.place(_panel, Layout.centered_rect(Vector2(1320, 832)))
	var shell := HBoxContainer.new()
	shell.add_theme_constant_override("separation",0)
	_panel.add_child(shell)
	var rail := PanelContainer.new()
	rail.custom_minimum_size = Vector2(280,0)
	rail.add_theme_stylebox_override("panel",UiTheme.panel(Color("232b30"),Color("232b30"),0,Layout.PANEL_PADDING))
	shell.add_child(rail)
	var nav := VBoxContainer.new()
	nav.add_theme_constant_override("separation",Layout.GAP)
	rail.add_child(nav)
	var code := Label.new()
	code.text = "SYSTEM / 01"
	code.add_theme_font_size_override("font_size",20)
	code.add_theme_color_override("font_color",UiTheme.ACCENT)
	nav.add_child(code)
	var title := Label.new()
	title.text = "画面\n与声音"
	title.add_theme_font_size_override("font_size",44)
	title.add_theme_color_override("font_color",Color("eef2f3"))
	nav.add_child(title)
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0,3)
	rule.color = UiTheme.ACCENT
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_child(rule)
	var nav_gap := Control.new()
	nav_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav.add_child(nav_gap)
	var rail_copy := Label.new()
	rail_copy.text = "调整画面、行走节奏\n和游戏声音。\n\n应用后记住设置，\n下次启动继续沿用。"
	rail_copy.add_theme_font_size_override("font_size",22)
	rail_copy.add_theme_color_override("font_color",Color("c9d0d4"))
	nav.add_child(rail_copy)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side, Layout.PANEL_PADDING)
	shell.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",Layout.SMALL_GAP)
	var scroll := ScrollContainer.new()
	scroll.name = "DisplaySettingsScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	margin.add_child(scroll)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	_settings_section(content,"01 / 画面与节奏")
	_display_mode = OptionButton.new()
	_display_mode.name = "DisplayMode"
	_display_mode.add_item("窗口",0)
	_display_mode.add_item("全屏",1)
	content.add_child(_make_setting_row("显示模式",_display_mode))
	_display_fps = OptionButton.new()
	_display_fps.name = "DisplayFps"
	_display_fps.add_item("30 帧",30)
	_display_fps.add_item("60 帧",60)
	content.add_child(_make_setting_row("帧率上限",_display_fps))
	_animation_speed = OptionButton.new()
	_animation_speed.name = "AnimationSpeed"
	_animation_speed.add_item("从容 · 1.0 倍",10)
	_animation_speed.add_item("轻快 · 1.5 倍",15)
	_animation_speed.add_item("快速 · 2.0 倍",20)
	_animation_speed.select(1)
	content.add_child(_make_setting_row("行走节奏",_animation_speed))
	_settings_section(content,"02 / 游戏声音")
	_audio_volume = OptionButton.new()
	_audio_volume.name = "AudioVolume"
	_audio_volume.add_item("100%",0)
	_audio_volume.add_item("70%",1)
	_audio_volume.add_item("40%",2)
	_audio_volume.add_item("低音量",3)
	content.add_child(_make_setting_row("游戏总音量",_audio_volume))
	_music_volume = _make_audio_volume_option("MusicVolume")
	_sfx_volume = _make_audio_volume_option("SfxVolume")
	content.add_child(_make_setting_row("背景音乐", _music_volume))
	content.add_child(_make_setting_row("音效与提示", _sfx_volume))
	_audio_enabled = OptionButton.new()
	_audio_enabled.name = "AudioEnabled"
	_audio_enabled.add_item("开启",1)
	_audio_enabled.add_item("关闭",0)
	_audio_enabled.item_selected.connect(_on_audio_enabled_selected)
	content.add_child(_make_setting_row("声音开关",_audio_enabled))
	for option_value in [_display_mode,_display_fps,_animation_speed,_audio_volume,_music_volume,_sfx_volume,_audio_enabled]:
		var option: OptionButton = option_value as OptionButton
		option.item_selected.connect(_on_pending_setting_selected)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)
	_feedback = Label.new()
	_feedback.name = "DisplayFeedback"
	_feedback.custom_minimum_size = Vector2(0,40)
	_feedback.add_theme_font_size_override("font_size",20)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_color_override("font_color",UiTheme.INK)
	content.add_child(_feedback)
	var footer := Label.new()
	footer.text = "关闭声音会保留已选音量；返回会放弃尚未应用的修改。"
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_theme_font_size_override("font_size",19)
	footer.add_theme_color_override("font_color",UiTheme.MUTED)
	content.add_child(footer)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",Layout.GAP)
	content.add_child(actions)
	_default_button = ProtocolButton.new()
	_default_button.name = "DisplayDefaultsButton"
	_default_button.text = "恢复默认"
	_default_button.custom_minimum_size = Vector2(220,64)
	_default_button.pressed.connect(_restore_defaults)
	UiTheme.button(_default_button,false,false,22)
	actions.add_child(_default_button)
	var close_button := ProtocolButton.new()
	close_button.name = "DisplayCloseButton"
	close_button.text = "返回不应用"
	close_button.custom_minimum_size = Vector2(260,64)
	close_button.pressed.connect(_request_close)
	UiTheme.button(close_button,false,false,24)
	actions.add_child(close_button)
	var apply_button := ProtocolButton.new()
	apply_button.name = "DisplayApplyButton"
	apply_button.text = "应用并保存"
	apply_button.custom_minimum_size = Vector2(0,64)
	apply_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	apply_button.pressed.connect(_request_apply)
	UiTheme.button(apply_button,true,false,24)
	actions.add_child(apply_button)
	_wire_native_focus(close_button,apply_button)

func _settings_section(host: VBoxContainer, copy: String) -> void:
	var heading := Label.new()
	heading.text = copy
	heading.add_theme_font_size_override("font_size",24)
	heading.add_theme_color_override("font_color",UiTheme.INK)
	host.add_child(heading)
	var line := HSeparator.new()
	line.add_theme_stylebox_override("separator",UiTheme.panel(Color("a4aeb3"),Color("a4aeb3"),0,0))
	line.custom_minimum_size.y = 1
	host.add_child(line)

func _restore_defaults() -> void:
	_select_option_by_id(_display_mode, 0)
	if not _display_fps.disabled:
		_select_option_by_id(_display_fps, 60)
	_select_option_by_id(_animation_speed, 15)
	_select_option_by_id(_audio_volume, 0)
	_select_option_by_id(_music_volume, 0)
	_select_option_by_id(_sfx_volume, 0)
	_select_option_by_id(_audio_enabled, 1)
	_refresh_sound_controls()
	_feedback.text = "已恢复面板默认值，尚未应用。选择“应用并保存”后生效。"
	if _display_fps.disabled:
		_feedback.text += "\n" + FPS_LOCKED_FEEDBACK

func _on_pending_setting_selected(_index: int) -> void:
	_feedback.text = "本次修改尚未应用。选择“应用并保存”生效，或“返回不应用”放弃。"
	if _display_fps.disabled:
		_feedback.text += "\n" + FPS_LOCKED_FEEDBACK

func _make_setting_row(label_text: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 48
	row.add_theme_constant_override("separation",Layout.GAP)
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",24)
	label.add_theme_color_override("font_color",UiTheme.INK)
	row.add_child(label)
	control.custom_minimum_size = Vector2(420,48)
	control.add_theme_font_size_override("font_size",24)
	row.add_child(control)
	return row

func _make_panel_style() -> StyleBoxFlat:
	return UiTheme.panel(UiTheme.PANEL, UiTheme.EDGE, 18, 0)

func _select_option_by_id(option: OptionButton, id: int) -> void:
	var index := option.get_item_index(id)
	if index >= 0:
		option.select(index)

func _make_audio_volume_option(control_name: String) -> OptionButton:
	var option := OptionButton.new()
	option.name = control_name
	for label in ["100%", "70%", "40%", "低音量"]:
		option.add_item(label, option.item_count)
	return option

func _select_nearest_audio_volume(db: float, option: OptionButton = null) -> void:
	if option == null: option = _audio_volume
	var nearest_id := 0
	var nearest_distance := INF
	for index in range(AUDIO_VOLUME_VALUES.size()):
		var distance := absf(db - float(AUDIO_VOLUME_VALUES[index]))
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_id = index
	_select_option_by_id(option, nearest_id)

func _on_audio_enabled_selected(_index: int) -> void:
	_refresh_sound_controls()

func _refresh_sound_controls() -> void:
	# Preserve the chosen level while sound is off; no live apply or audio call.
	for option in [_audio_volume, _music_volume, _sfx_volume]:
		option.disabled = _audio_enabled.get_selected_id() != 1
	_refresh_native_focus()

func _wire_native_focus(close_button: Button, apply_button: Button) -> void:
	_focus_controls = [_display_mode, _display_fps, _animation_speed, _audio_volume, _music_volume, _sfx_volume, _audio_enabled, _default_button, close_button, apply_button]
	_refresh_native_focus()
	var buttons: Array[Button] = [_default_button, close_button, apply_button]
	for index in range(buttons.size()):
		var button: Button = buttons[index]
		button.focus_neighbor_left = button.get_path_to(buttons[(index-1+buttons.size())%buttons.size()])
		button.focus_neighbor_right = button.get_path_to(buttons[(index+1)%buttons.size()])

func _refresh_native_focus() -> void:
	var controls: Array[Control] = []
	for control in _focus_controls:
		if control is BaseButton and (control as BaseButton).disabled:
			control.focus_mode = Control.FOCUS_NONE
			continue
		controls.append(control)
	for index in range(controls.size()):
		var control := controls[index]
		var previous := controls[(index - 1 + controls.size()) % controls.size()]
		var next := controls[(index + 1) % controls.size()]
		control.focus_mode = Control.FOCUS_ALL
		control.focus_previous = control.get_path_to(previous)
		control.focus_next = control.get_path_to(next)
		control.focus_neighbor_top = control.get_path_to(previous)
		control.focus_neighbor_bottom = control.get_path_to(next)

func _request_apply() -> void:
	var options := {
		"fullscreen": _display_mode.get_selected_id() == 1,
		"fps": _display_fps.get_selected_id(),
		"animation_speed": float(_animation_speed.get_selected_id()) / 10.0,
		"audio_volume_db": float(AUDIO_VOLUME_VALUES[_audio_volume.get_selected_id()]),
		"audio_enabled": _audio_enabled.get_selected_id() == 1,
		"music_volume_db": float(AUDIO_VOLUME_VALUES[_music_volume.get_selected_id()]),
		"sfx_volume_db": float(AUDIO_VOLUME_VALUES[_sfx_volume.get_selected_id()]),
	}
	applied.emit(options)

func _request_close() -> void:
	MapFAudio.play_cue("ui_cancel")
	hide_settings()


