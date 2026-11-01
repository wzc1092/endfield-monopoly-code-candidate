extends Control

## FLOW-BOARD-05 is a standalone mid-game interaction guard mock.
## It never creates dice, map movement, economic effects, hidden hands or runtime match state.

signal operation_blocked(reasons: Array[String])
signal state_changed(summary: Dictionary)

const SCOPE := "FLOW_BOARD_05_MIDGAME_OPERATION_GUARD_MOCK_ONLY"
const BLOCKED_LANDING_REASONS := [
	"D02：普通与双格大型空地合同尚未冻结",
	"D03：道路功能点服务合同尚未冻结",
]

var current_state := "TURN_READY"
var chosen_route := ""
var cancel_count := 0
var blocked_request_count := 0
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
	backdrop.color = Color("11141e")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var root := VBoxContainer.new()
	root.name = "MidgameRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 30)
	root.add_theme_constant_override("separation", 14)
	add_child(root)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	root.add_child(_title)
	_progress = Label.new()
	_progress.add_theme_font_size_override("font_size", 16)
	_progress.modulate = Color("9fd8eb")
	root.add_child(_progress)
	_notice = Label.new()
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.add_theme_font_size_override("font_size", 17)
	_notice.modulate = Color("d9d2e8")
	root.add_child(_notice)
	var panel := PanelContainer.new()
	panel.name = "OperationPanel"
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("1b2433")
	panel_style.border_color = Color("496579")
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
	_content.name = "OperationContent"
	_content.add_theme_constant_override("separation", 12)
	panel.add_child(_content)
	_actions = HBoxContainer.new()
	_actions.name = "OperationActions"
	_actions.add_theme_constant_override("separation", 10)
	root.add_child(_actions)

func _clear(container: Container) -> void:
	for child in container.get_children():
		child.queue_free()

func _add_text(text: String, size: int = 18, tone := Color.WHITE) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.text = text
	label.modulate = tone
	_content.add_child(label)

func _add_button(action_id: String, text: String, callback: Callable, enabled: bool = true) -> void:
	var button := Button.new()
	button.name = "Action_" + action_id
	button.text = text
	button.disabled = not enabled
	button.custom_minimum_size = Vector2(166, 44)
	button.pressed.connect(callback)
	_actions.add_child(button)

func _render() -> void:
	_clear(_content)
	_clear(_actions)
	_title.text = "终末地大富翁｜局中操作保护样机"
	_progress.text = "状态链：回合准备  →  移动请求  →  岔路选择  →  落点复核  →  取消/阻塞反馈    ｜当前：" + _state_name()
	_notice.text = notice if not notice.is_empty() else "仅验证交互状态和保护边界；不生成骰值、地图位置、经济或卡牌效果。"
	if current_state == "TURN_READY":
		_render_turn_ready()
	elif current_state == "ROUTE_CHOICE":
		_render_route_choice()
	else:
		_render_landing_review()

func _state_name() -> String:
	var names := {"TURN_READY": "回合准备", "ROUTE_CHOICE": "岔路选择", "LANDING_REVIEW": "落点复核"}
	return str(names.get(current_state, "未知"))

func _render_turn_ready() -> void:
	_add_text("当前玩家操作区（示例）", 20)
	_add_text("这里不显示对手手牌、未来随机数或经济明细。点击“提出移动请求”只推进样机状态，不掷骰、不移动棋子，也不消耗资源。", 17, Color("d7d0e7"))
	_add_text("私手边界：CURRENT_PLAYER_ONLY ｜ 资源变更次数：0 ｜ 卡牌变更次数：0", 16, Color("9ee5bd"))
	_add_button("request_move", "提出移动请求", request_move)

func _render_route_choice() -> void:
	_add_text("岔路选择（结构状态）", 20)
	_add_text("真实地图 F 的可用路径必须由当前位置、进入边和步数事务产生。本样机没有这些输入，因此只展示两个无副作用选择位。", 17, Color("d7d0e7"))
	_add_text("选择不会生成距离、骰值、格位或目标，也不会改变任何资源。", 16, Color("ffcb9c"))
	_add_button("route_left", "选择左侧候选", func(): choose_route("LEFT"))
	_add_button("route_right", "选择右侧候选", func(): choose_route("RIGHT"))
	_add_button("cancel_route", "取消移动请求", cancel_pending_action)

func _render_landing_review() -> void:
	_add_text("落点复核（未定义服务）", 20)
	_add_text("已记录的样机路线：%s。没有地图格位或落点类型被创建；地产和道路功能都必须先读取 D02/D03 合同。" % chosen_route, 17, Color("d7d0e7"))
	for reason in BLOCKED_LANDING_REASONS:
		_add_text("• " + reason, 16, Color("ffcb9c"))
	_add_text("“请求结算”只返回阻塞理由。取消会回到回合准备，资源与卡牌变更次数保持为零。", 16, Color("9ee5bd"))
	_add_button("request_settlement", "请求落点结算", request_landing_resolution)
	_add_button("cancel_landing", "取消并回到回合准备", cancel_pending_action)

func request_move() -> bool:
	if current_state != "TURN_READY":
		return false
	current_state = "ROUTE_CHOICE"
	notice = "移动请求已记录；未生成骰值或地图位置。"
	_emit_change()
	return true

func choose_route(route_id: String) -> bool:
	if current_state != "ROUTE_CHOICE" or not route_id in ["LEFT", "RIGHT"]:
		notice = "无效路线不会改变样机状态。"
		_render()
		return false
	chosen_route = route_id
	current_state = "LANDING_REVIEW"
	notice = "路线已记录；等待合同，不会生成落点结算。"
	_emit_change()
	return true

func request_landing_resolution() -> Array[String]:
	if current_state != "LANDING_REVIEW":
		return []
	blocked_request_count += 1
	var reasons := _blocked_reasons_copy()
	notice = "已返回落点结算阻塞；没有购买、收费、抽卡或事件发生。"
	operation_blocked.emit(reasons)
	_emit_change()
	return reasons

func cancel_pending_action() -> bool:
	if current_state == "TURN_READY":
		return false
	cancel_count += 1
	chosen_route = ""
	current_state = "TURN_READY"
	notice = "已取消样机请求；资源和卡牌没有变化。"
	_emit_change()
	return true

func _blocked_reasons_copy() -> Array[String]:
	var reasons: Array[String] = []
	for reason in BLOCKED_LANDING_REASONS:
		reasons.append(str(reason))
	return reasons

func get_summary() -> Dictionary:
	return {
		"scope": SCOPE,
		"current_state": current_state,
		"chosen_route": chosen_route,
		"private_panel_owner": "CURRENT_PLAYER_ONLY",
		"opponent_private_data_exposed": false,
		"simulated_die_value": null,
		"map_cell_created": false,
		"cash_mutation_count": 0,
		"card_mutation_count": 0,
		"cancel_count": cancel_count,
		"blocked_request_count": blocked_request_count,
		"landing_blocked_reasons": _blocked_reasons_copy(),
	}

func _emit_change() -> void:
	_render()
	state_changed.emit(get_summary())
