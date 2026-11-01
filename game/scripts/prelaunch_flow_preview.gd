extends Control

## FLOW-BOARD-04 is a standalone pre-game interaction mock.
## It deliberately ends at an entry-blocked confirmation and never creates runtime match state.

signal configuration_changed(summary: Dictionary)
signal entry_blocked(reasons: Array[String])

const SCOPE := "FLOW_BOARD_04_PRE_GAME_INTERACTION_MOCK_ONLY"
const ENTRY_BLOCKS := [
	"地图 F 首步方向尚未冻结",
	"正式骰子与三时钟尚未冻结",
	"地图 F 运行时入局合同尚未接线",
]
const CANDIDATES := [
	{"id": "CHEN", "name": "陈千语", "asset_state": "LOCAL_STAGING_CANDIDATE"},
	{"id": "PERLICA", "name": "佩丽卡", "asset_state": "LOCAL_STAGING_CANDIDATE"},
	{"id": "TYPHOEUS", "name": "提弗洛斯", "asset_state": "STATIC_GODOT_STAGING_ONLY"},
	{"id": "ADMIN_REFERENCE", "name": "管理员", "asset_state": "RESTRICTED_REFERENCE_NO_ASSET_IN_SAMPLE"},
]

var current_step := "HOME"
var selected_map := ""
var selected_human_count := 0
var selected_candidate_ids: Array[String] = []
var tutorial_seen := false
var entry_request_count := 0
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
	backdrop.color = Color("10151f")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var root := VBoxContainer.new()
	root.name = "PrelaunchRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 30)
	root.add_theme_constant_override("separation", 14)
	add_child(root)
	_title = Label.new()
	_title.name = "Title"
	_title.add_theme_font_size_override("font_size", 30)
	root.add_child(_title)
	_progress = Label.new()
	_progress.name = "Progress"
	_progress.add_theme_font_size_override("font_size", 16)
	_progress.modulate = Color("9fd8eb")
	root.add_child(_progress)
	_notice = Label.new()
	_notice.name = "Notice"
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.add_theme_font_size_override("font_size", 17)
	_notice.modulate = Color("d9d2e8")
	root.add_child(_notice)
	var panel := PanelContainer.new()
	panel.name = "ContentPanel"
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
	_content.name = "StepContent"
	_content.add_theme_constant_override("separation", 12)
	panel.add_child(_content)
	_actions = HBoxContainer.new()
	_actions.name = "Actions"
	_actions.add_theme_constant_override("separation", 10)
	root.add_child(_actions)

func _clear(container: Container) -> void:
	for child in container.get_children():
		child.queue_free()

func _add_text(text: String, font_size: int = 18, tone := Color.WHITE) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.text = text
	label.modulate = tone
	_content.add_child(label)

func _add_button(action_id: String, text: String, callback: Callable, enabled: bool = true) -> void:
	var button := Button.new()
	button.name = "Action_" + action_id
	button.text = text
	button.disabled = not enabled
	button.custom_minimum_size = Vector2(148, 44)
	button.pressed.connect(callback)
	_actions.add_child(button)

func _render() -> void:
	_clear(_content)
	_clear(_actions)
	_title.text = "终末地大富翁｜入局前交互结构样机"
	_progress.text = "流程：启动  →  地图  →  人数  →  选角  →  教学  →  入局前确认    ｜当前：" + _step_name()
	_notice.text = notice if not notice.is_empty() else "仅验证入局前步骤、回退与状态提示；不会启动正式地图 F 对局。"
	if current_step == "HOME":
		_render_home()
	elif current_step == "MAP":
		_render_map()
	elif current_step == "PLAYERS":
		_render_players()
	elif current_step == "ROSTER":
		_render_roster()
	elif current_step == "TUTORIAL":
		_render_tutorial()
	else:
		_render_confirm()

func _step_name() -> String:
	var names := {"HOME": "启动", "MAP": "地图", "PLAYERS": "人数", "ROSTER": "选角", "TUTORIAL": "教学", "CONFIRM": "入局前确认"}
	return str(names.get(current_step, "未知"))

func _render_home() -> void:
	_add_text("这是独立的交互结构样机。它复用“本机轮流操作、人数选择、角色不重复、教学可返回”的流程表达，但不复用当前灰模的启动实现。", 20)
	_add_text("当前灰模支持 1–4 名真人；正式人数范围、电脑策略、经济、地图 F 主局入口和胜负规则均保持待冻结。", 16, Color("c9d1dd"))
	_add_button("begin", "开始配置流程", begin)

func _render_map() -> void:
	_add_text("选择首张地图（仅记录选择，不加载地图场景）。", 20)
	_add_text("Map F 是当前已确认的布局基线。选择它不代表首步方向、骰子、三时钟或正式入局合同已经存在。", 16, Color("c9d1dd"))
	_add_button("map_f", "选择 Map F", select_map_f, selected_map != "Map F")
	_add_button("back", "返回", back)

func _render_players() -> void:
	_add_text("选择本机轮流操作的真人数量。未选席位可在正式实现中由本地电脑补齐；本样机不创建任何电脑或对局。", 20)
	_add_text("这是当前灰模的 1–4 人配置表达，不是正式人数、角色平衡或网络模式合同。", 16, Color("c9d1dd"))
	for count in range(1, 5):
		_add_button("humans_%d" % count, "%d 名真人" % count, func(value = count): choose_human_count(value), selected_human_count != count)
	_add_button("back", "返回", back)

func _render_roster() -> void:
	_add_text("选择 %d 名真人候选，不能重复。角色名称只用于流程结构；角色能力、最终资产和许可状态另行审查。" % selected_human_count, 20)
	for candidate in CANDIDATES:
		var candidate_id := str(candidate.id)
		var selected := selected_candidate_ids.has(candidate_id)
		var availability := str(candidate.asset_state)
		_add_text(("✓ " if selected else "□ ") + str(candidate.name) + "｜" + availability, 16, Color("9ee5bd") if selected else Color("d7d0e7"))
		_add_button("candidate_" + candidate_id, ("取消 " if selected else "选择 ") + str(candidate.name), func(value = candidate_id): toggle_candidate(value))
	_add_text("管理员在此只保留文字候选位：受限女性企鹅参考没有被复制、加载或作为美术填充。", 15, Color("ffcb9c"))
	_add_button("tutorial", "查看教学与范围", show_scope_or_tutorial, _selection_complete())
	_add_button("back", "返回人数", back)

func _render_tutorial() -> void:
	_add_text("教学与范围复核", 20)
	_add_text("1. 本样机只验证启动到确认的交互顺序。\n2. 当前选择不会创建正式对局。\n3. 地图 F 的首步方向、骰子与三时钟尚未冻结。\n4. 角色能力、经济、地产、事件、AI、保存与终局不在此处定义。", 17, Color("d7d0e7"))
	_add_button("tutorial_done", "已阅读，进入确认", complete_tutorial)
	_add_button("back", "返回选角", back)

func _render_confirm() -> void:
	_add_text("配置已完整，但正式入局仍被以下合同阻塞：", 20)
	for reason in ENTRY_BLOCKS:
		_add_text("• " + reason, 17, Color("ffcb9c"))
	_add_text("本页不会创建地图 F 对局、运行时棋子或保存数据。可以回退修改选择，或记录当前阻塞。", 16, Color("c9d1dd"))
	_add_button("request_entry", "确认阻塞并记录", request_entry)
	_add_button("back", "返回教学", back)
	_add_button("restart", "重新配置", reset_flow)

func begin() -> void:
	current_step = "MAP"
	notice = "请选择首张地图。"
	_emit_change()

func select_map_f() -> void:
	selected_map = "Map F"
	current_step = "PLAYERS"
	notice = "已记录 Map F；请选择当前灰模表达中的真人数量。"
	_emit_change()

func choose_human_count(count: int) -> bool:
	if count < 1 or count > 4:
		notice = "人数必须在当前灰模表达的 1–4 范围内。"
		_render()
		return false
	selected_human_count = count
	selected_candidate_ids.clear()
	current_step = "ROSTER"
	notice = "人数已记录；请选择不重复的文字候选位。"
	_emit_change()
	return true

func toggle_candidate(candidate_id: String) -> bool:
	var valid := false
	for candidate in CANDIDATES:
		if str(candidate.id) == candidate_id:
			valid = true
	if not valid:
		notice = "未知候选不能加入配置。"
		_render()
		return false
	if selected_candidate_ids.has(candidate_id):
		selected_candidate_ids.erase(candidate_id)
	elif selected_candidate_ids.size() < selected_human_count:
		selected_candidate_ids.append(candidate_id)
	else:
		notice = "已达到当前人数；请先取消一个候选。"
		_render()
		return false
	notice = "候选已更新。"
	_emit_change()
	return true

func show_scope_or_tutorial() -> bool:
	if not _selection_complete():
		notice = "人数与候选尚未匹配，不能进入教学复核。"
		_render()
		return false
	current_step = "TUTORIAL"
	notice = "请复核本样机的范围边界。"
	_emit_change()
	return true

func complete_tutorial() -> bool:
	if current_step != "TUTORIAL":
		return false
	tutorial_seen = true
	current_step = "CONFIRM"
	notice = "配置完成；正式入局被明确阻塞，不会创建对局。"
	_emit_change()
	return true

func request_entry() -> Array[String]:
	entry_request_count += 1
	notice = "已记录入局请求：正式地图 F 对局没有被创建。"
	var reasons := _entry_blocks_copy()
	entry_blocked.emit(reasons)
	_emit_change()
	return reasons

func back() -> void:
	var prior := {"MAP": "HOME", "PLAYERS": "MAP", "ROSTER": "PLAYERS", "TUTORIAL": "ROSTER", "CONFIRM": "TUTORIAL"}
	if prior.has(current_step):
		current_step = str(prior[current_step])
		notice = "已返回上一步；已选数据仅作为本样机状态保留。"
		_emit_change()

func reset_flow() -> void:
	current_step = "HOME"
	selected_map = ""
	selected_human_count = 0
	selected_candidate_ids.clear()
	tutorial_seen = false
	entry_request_count = 0
	notice = "已重置本样机配置。"
	_emit_change()

func _selection_complete() -> bool:
	return selected_map == "Map F" and selected_human_count >= 1 and selected_candidate_ids.size() == selected_human_count

func _entry_blocks_copy() -> Array[String]:
	var reasons: Array[String] = []
	for reason in ENTRY_BLOCKS:
		reasons.append(str(reason))
	return reasons

func get_summary() -> Dictionary:
	return {
		"scope": SCOPE,
		"current_step": current_step,
		"selected_map": selected_map,
		"human_count": selected_human_count,
		"selected_candidate_ids": selected_candidate_ids.duplicate(),
		"selection_complete": _selection_complete(),
		"tutorial_seen": tutorial_seen,
		"entry_ready": false,
		"entry_blocked_reasons": _entry_blocks_copy(),
		"entry_request_count": entry_request_count,
		"admin_asset_status": "RESTRICTED_REFERENCE_NO_ASSET_IN_SAMPLE",
	}

func _emit_change() -> void:
	_render()
	configuration_changed.emit(get_summary())
