extends Control

## FLOW-BOARD-06 is a standalone post-game guard mock.
## It never computes a winner, writes a save, migrates data or creates a new match.

signal result_blocked(reasons: Array[String])
signal save_blocked(reasons: Array[String])
signal state_changed(summary: Dictionary)

const SCOPE := "FLOW_BOARD_06_POSTGAME_RESULT_SAVE_RESTART_GUARD_MOCK_ONLY"
const RESULT_BLOCKS := [
	"D05：终局条件、资产估值、平局与全员破产合同尚未冻结",
]
const SAVE_BLOCKS := [
	"D06：整局快照 schema、旧档策略与原子文件协议尚未冻结",
]

var current_state := "TERMINAL_REQUEST"
var result_request_count := 0
var save_request_count := 0
var restart_preview_count := 0
var preview_generation := 0
var notice := ""
var _title: Label
var _progress: Label
var _notice: Label
var _content: VBoxContainer
var _actions: HBoxContainer

func _ready() -> void:
	_build_shell()
	_render()

func _build_shell() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color("14121d")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var root := VBoxContainer.new()
	root.name = "PostgameRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 30)
	root.add_theme_constant_override("separation", 14)
	add_child(root)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	root.add_child(_title)
	_progress = Label.new()
	_progress.add_theme_font_size_override("font_size", 16)
	_progress.modulate = Color("d7b8f0")
	root.add_child(_progress)
	_notice = Label.new()
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.add_theme_font_size_override("font_size", 17)
	_notice.modulate = Color("ddd3e8")
	root.add_child(_notice)
	var panel := PanelContainer.new()
	panel.name = "ResultPanel"
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("282035")
	panel_style.border_color = Color("725487")
	panel_style.set_border_width_all(1)
	panel_style.corner_radius_top_left = 12
	panel_style.corner_radius_top_right = 12
	panel_style.corner_radius_bottom_left = 12
	panel_style.corner_radius_bottom_right = 12
	panel_style.content_margin_left = 22
	panel_style.content_margin_right = 22
	panel_style.content_margin_top = 18
	panel_style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", panel_style)
	root.add_child(panel)
	_content = VBoxContainer.new()
	_content.name = "ResultContent"
	_content.add_theme_constant_override("separation", 12)
	panel.add_child(_content)
	_actions = HBoxContainer.new()
	_actions.name = "ResultActions"
	_actions.add_theme_constant_override("separation", 10)
	root.add_child(_actions)

func _clear(container: Container) -> void:
	for child in container.get_children(): child.queue_free()

func _add_text(text: String, size: int = 18, tone := Color.WHITE) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.text = text
	label.modulate = tone
	_content.add_child(label)

func _add_button(action_id: String, text: String, callback: Callable) -> void:
	var button := Button.new()
	button.name = "Action_" + action_id
	button.text = text
	button.custom_minimum_size = Vector2(172, 44)
	button.pressed.connect(callback)
	_actions.add_child(button)

func _render() -> void:
	_clear(_content)
	_clear(_actions)
	_title.text = "终末地大富翁｜局后结果与重开保护样机"
	_progress.text = "状态链：终局请求  →  结果合同阻塞  →  保存合同阻塞  →  本地重开预览    ｜当前：" + _state_name()
	_notice.text = notice if not notice.is_empty() else "仅验证局后边界；不计算名次、金额、胜负或文件存档。"
	if current_state == "TERMINAL_REQUEST":
		_render_terminal_request()
	else:
		_render_result_review()

func _state_name() -> String:
	return "终局请求" if current_state == "TERMINAL_REQUEST" else "结果复核"

func _render_terminal_request() -> void:
	_add_text("结果与档案入口（结构状态）", 20)
	_add_text("当前灰模可以显示结果和读写单 JSON，但地图 F 的正式终局公式、整局快照和旧档策略尚未冻结。本样机不复用这些实现。", 17, Color("ddd3e8"))
	_add_text("名次：未定义 ｜ 资产金额：未定义 ｜ 文件写入次数：0", 16, Color("ffcb9c"))
	_add_button("request_result", "请求正式结果", request_result)
	_add_button("request_save", "请求保存合同", request_save)
	_add_button("restart_preview", "本地重开预览", preview_restart)

func _render_result_review() -> void:
	_add_text("结果复核（未定义公式）", 20)
	for reason in RESULT_BLOCKS:
		_add_text("• " + reason, 16, Color("ffcb9c"))
	for reason in SAVE_BLOCKS:
		_add_text("• " + reason, 16, Color("ffcb9c"))
	_add_text("没有胜者、排名、金额、存档路径或旧档被生成。重开预览只重置本样机代号，绝不复用旧对局状态。", 16, Color("9ee5bd"))
	_add_button("request_result", "再次记录结果阻塞", request_result)
	_add_button("request_save", "再次记录保存阻塞", request_save)
	_add_button("restart_preview", "本地重开预览", preview_restart)
	_add_button("back", "返回局后入口", back)

func request_result() -> Array[String]:
	result_request_count += 1
	current_state = "RESULT_REVIEW"
	notice = "已返回结果合同阻塞；没有胜负或金额被计算。"
	var reasons := _copy_strings(RESULT_BLOCKS)
	result_blocked.emit(reasons)
	_emit_change()
	return reasons

func request_save() -> Array[String]:
	save_request_count += 1
	current_state = "RESULT_REVIEW"
	notice = "已返回保存合同阻塞；没有文件被写入。"
	var reasons := _copy_strings(SAVE_BLOCKS)
	save_blocked.emit(reasons)
	_emit_change()
	return reasons

func preview_restart() -> void:
	restart_preview_count += 1
	preview_generation += 1
	current_state = "TERMINAL_REQUEST"
	notice = "已重置本地预览代号；没有新对局、旧档或运行时状态被创建。"
	_emit_change()

func back() -> void:
	current_state = "TERMINAL_REQUEST"
	notice = "已返回局后入口。"
	_emit_change()

func _copy_strings(source: Array) -> Array[String]:
	var copied: Array[String] = []
	for value in source: copied.append(str(value))
	return copied

func get_summary() -> Dictionary:
	return {
		"scope": SCOPE,
		"current_state": current_state,
		"winner_created": false,
		"rankings_created": false,
		"currency_displayed": false,
		"file_write_count": 0,
		"legacy_save_migration_attempted": false,
		"result_request_count": result_request_count,
		"save_request_count": save_request_count,
		"restart_preview_count": restart_preview_count,
		"preview_generation": preview_generation,
		"result_blocked_reasons": _copy_strings(RESULT_BLOCKS),
		"save_blocked_reasons": _copy_strings(SAVE_BLOCKS),
	}

func _emit_change() -> void:
	_render()
	state_changed.emit(get_summary())
