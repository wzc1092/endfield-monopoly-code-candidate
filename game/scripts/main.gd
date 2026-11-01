extends Control

const GameState = preload("res://scripts/game_state.gd")
var game
var started := false
var setup_human_count := 1
var setup_profiles: Array[String] = []
const SETUP_ROSTER := [
	{"profile": "RR01", "name": "陈千语"},
	{"profile": "RR03", "name": "佩丽卡"},
	{"profile": "RR12", "name": "提弗洛斯"},
	{"profile": "RR16", "name": "管理员"}
]
var title_label: Label
var status_label: Label
var board_grid: GridContainer
var action_row: HBoxContainer

func _ready() -> void:
	_build_ui()
	_show_setup()

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	title_label = Label.new(); title_label.add_theme_font_size_override("font_size", 26); root.add_child(title_label)
	status_label = Label.new(); status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; root.add_child(status_label)
	action_row = HBoxContainer.new(); root.add_child(action_row)
	var scroll := ScrollContainer.new(); scroll.custom_minimum_size = Vector2(0, 500); root.add_child(scroll)
	board_grid = GridContainer.new(); board_grid.columns = 12; board_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(board_grid)

func _button(text: String, callback: Callable, enabled: bool = true) -> void:
	var button := Button.new(); button.text = text; button.disabled = not enabled; button.pressed.connect(callback); action_row.add_child(button)

func _refresh() -> void:
	if not started:
		_show_setup()
		return
	title_label.text = "终末地大富翁 · 核心循环灰模  |  第%d轮  |  %s" % [game.round, "已结算" if game.game_over else "进行中"]
	var player: Dictionary = game.get_current()
	var hand_names: Array[String] = []
	for card_id in player.hand:
		hand_names.append(game.get_card_name(str(card_id)))
	status_label.text = "%s\n当前：%s｜现金%d｜存款%d｜地产%d｜手牌%s｜阶段：%s\n特性：%s" % [game.message, player.name, player.cash, player.bank, player.property_ids.size(), ", ".join(hand_names), game.phase, game.profile_summary()]
	if game.game_over:
		status_label.text += "\n\n" + _result_summary()
	for child in action_row.get_children(): child.queue_free()
	if not game.game_over:
		if player.human and game.phase == "ROLL": _button("掷骰", _roll)
		if player.human and game.phase == "ROUTE_CHOICE":
			for destination in game.get_route_options(): _button("走向%02d" % int(destination), func(value = int(destination)): _route(value))
		if player.human and game.phase == "REMOTE_DIE_CHOICE":
			for value in range(1, 7): _button("下次掷%d" % value, func(die_value = value): _remote_die(die_value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "SUPER_DIE_CHOICE":
			for value in range(1, 13): _button("下次掷%d" % value, func(die_value = value): _super_die(die_value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "ROADBLOCK_TARGET":
			for target in game.get_roadblock_targets(): _button("路障%02d" % int(target), func(value = int(target)): _roadblock(value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "PORTAL_TARGET":
			for target in game.get_portal_targets():
				var slot: Dictionary = game.board[int(target)]
				_button("布设%02d %s" % [int(target), str(slot.label)], func(value = int(target)): _portal(value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "PICKUP_TARGET":
			for target_id in game.get_pickup_targets(): _button("拾取%s（%d张）" % [game.players[int(target_id)].name, game.players[int(target_id)].hand.size()], func(value = int(target_id)): _pickup(value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "AUDIT_TARGET":
			for target_id in game.get_audit_targets(): _button("查账%s（转移%d）" % [game.players[int(target_id)].name, int(game.players[int(target_id)].cash * 15 / 100)], func(value = int(target_id)): _audit(value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "EQUALIZE_TARGET":
			for target_id in game.get_equalize_targets():
				var target: Dictionary = game.players[int(target_id)]
				var total: int = int(player.cash) + int(target.cash)
				_button("均贫%s（%d/%d）" % [target.name, int(total / 2) + (total % 2 if game.current_player < int(target_id) else 0), int(total / 2) + (total % 2 if int(target_id) < game.current_player else 0)], func(value = int(target_id)): _equalize(value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "MACHINE_WORKER_TARGET":
			for property_id in game.get_machine_worker_targets():
				var property: Dictionary = game.properties[str(property_id)]
				_button("援建%s（%d→%d级）" % [str(property_id), int(property.level), int(property.level) + 1], func(value = str(property_id)): _machine_worker(value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "REMODEL_TARGET":
			for property_id in game.get_remodel_targets():
				var remodel_property: Dictionary = game.properties[str(property_id)]
				_button("改建%s（%s %d级）" % [str(property_id), str(remodel_property.large_type), int(remodel_property.level)], func(value = str(property_id)): _remodel_target(value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "REMODEL_TYPE":
			for target_type in game.get_remodel_types(): _button("改为" + str(target_type), func(value = str(target_type)): _remodel_type(value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "FORCE_PURCHASE_TARGET":
			for property_id in game.get_force_purchase_targets():
				var purchase_property: Dictionary = game.properties[str(property_id)]
				_button("接管%s（%s，市价%d）" % [str(property_id), game.players[int(purchase_property.owner)].name, game.get_force_purchase_quote(str(property_id))], func(value = str(property_id)): _force_purchase(value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "SWAP_OWN_TARGET":
			for property_id in game.get_swap_own_targets():
				var own_swap_property: Dictionary = game.properties[str(property_id)]
				_button("选择己方%s（%d级）" % [str(property_id), int(own_swap_property.level)], func(value = str(property_id)): _swap_own(value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "SWAP_OTHER_TARGET":
			for property_id in game.get_swap_other_targets():
				var other_swap_property: Dictionary = game.properties[str(property_id)]
				_button("交换%s（%s，%d级）" % [str(property_id), game.players[int(other_swap_property.owner)].name, int(other_swap_property.level)], func(value = str(property_id)): _swap_other(value))
			_button("取消", _cancel_card_target)
		if player.human and game.phase == "RENT_REACTION":
			_button("使用免费卡", func(): _rent_reaction(true))
			_button("照付租金", func(): _rent_reaction(false))
		if player.human and game.phase == "CARD_REPLACE":
			var incoming: Dictionary = game.get_pending_incoming_card()
			var incoming_name: String = game.get_card_name(str(incoming.get("card_id", "新牌")))
			for card_id in player.hand:
				_button("弃置%s，保留%s" % [game.get_card_name(str(card_id)), incoming_name], func(value = str(card_id)): _incoming_card(value))
			_button("放弃新牌" + incoming_name, func(): _incoming_card(""))
		if player.human and game.phase == "EVENT_CHOICE":
			for choice in game.get_event_choices(): _button(str(choice.label) + "（资金%+d）" % int(choice.cash_delta), func(value = str(choice.id)): _event_choice(value))
		if player.human and game.phase == "RESEARCH_MANAGE":
			for property_id in game.get_owned_research_properties(): _button("管理" + str(property_id), func(value = str(property_id)): _research_property(value))
			_button("返回", _cancel_research)
		if player.human and game.phase == "RESEARCH_CHOICE":
			for recipe in game.get_available_research_recipes(): _button("研发%s（%d/%d回合）" % [game.get_card_name(str(recipe.card_id)), int(recipe.cost), int(recipe.owner_turns)], func(card_id = str(recipe.card_id)): _research(card_id))
			_button("取消", _cancel_research)
		if player.human and game.phase == "RESEARCH_REPLACE_CARD":
			for card_id in player.hand: _button("替换" + game.get_card_name(card_id), func(value = card_id): _replace_research_card(value))
			_button("暂不领取", _cancel_research)
		if player.human and game.phase == "PROPERTY_DECISION": _button("购买", _buy); _button("放弃", _skip)
		if player.human and game.phase == "LARGE_CHOICE": _button("研究站", func(): _large("研究站")); _button("能源站", func(): _large("能源站")); _button("旅宿站", func(): _large("旅宿站"))
		if player.human and game.phase == "SERVICE": _service_buttons()
		if player.human and game.phase == "ACTION":
			_button("建设当前地产", _build)
			_button("研究管理", _open_research)
			for card_id in player.hand: _button("使用" + game.get_card_name(card_id), func(id = card_id): _card(id))
			_button("结束回合", _end_turn)
		_button("保存", _save)
		_button("读取", _load)
		_button("规则说明", _show_tutorial)
	else:
		_button("重新开局", _show_setup)
		_button("规则说明", _show_tutorial)
	_render_board()

func _show_setup() -> void:
	started = false
	title_label.text = "终末地大富翁 · 核心循环灰模"
	status_label.text = "先选择本机轮流操作的真人数量，再选择对应角色。未选席位由本地电脑补齐。\n本灰模支持 1–4 名真人、12 轮结算；可先打开规则说明了解当前可玩范围。正式地图和最终美术仍在后续阶段。"
	for child in action_row.get_children(): child.queue_free()
	for count in range(1, 5):
		_button("%d名真人" % count, func(value = count): _configure_players(value))
	_button("规则说明", _show_tutorial)
	for child in board_grid.get_children(): child.queue_free()

func _configure_players(human_count: int) -> void:
	setup_human_count = human_count
	setup_profiles.clear()
	for index in range(human_count):
		setup_profiles.append(str(SETUP_ROSTER[index].profile))
	_show_character_picker()

func _show_character_picker() -> void:
	title_label.text = "终末地大富翁 · 选择角色"
	status_label.text = "选择%d名真人角色；已选角色在本机轮流操作，其他角色由电脑控制。\n角色身份在开局后锁定，不能局中更换。" % setup_human_count
	for child in action_row.get_children(): child.queue_free()
	for candidate in SETUP_ROSTER:
		var profile := str(candidate.profile)
		var selected := setup_profiles.has(profile)
		_button(("✓ " if selected else "□ ") + str(candidate.name), func(value = profile): _toggle_character(value))
	_button("开始本局", _start_selected_match, setup_profiles.size() == setup_human_count)
	_button("返回人数选择", _show_setup)
	for child in board_grid.get_children(): child.queue_free()

func _toggle_character(profile: String) -> void:
	if setup_profiles.has(profile):
		setup_profiles.erase(profile)
	elif setup_profiles.size() < setup_human_count:
		setup_profiles.append(profile)
	_show_character_picker()

func _show_tutorial() -> void:
	title_label.text = "终末地大富翁 · 规则说明"
	status_label.text = "1. 开局：选择本机真人数量与角色；未选席位由本地电脑补齐。\n2. 回合：掷骰后按剩余步数前进；到达分岔时必须选择路线。\n3. 地产：普通空地买下即建1级；大型空地买下后选研究站、能源站或旅宿站。己方站在地产上可继续建设，满级不可再建。\n4. 功能格：卡店可随机买卡或离开，银行可存取，事件／奇遇需要选项结算，中转会继续移动。\n5. 基础卡：护盾免下一笔租金；施工卡免费建设；机器工人卡可让5格内一处己方已建地产免费升1级；改建卡可变更5格内已建大型地产的功能类型且保留等级；购地卡按灰模市价接管5格内对手地产并连同建筑取得；换屋卡交换5格内双方普通地产的建筑等级，土地归属不变；工程车卡绑定下一次正常移动的前6步，使相邻2级以上普通房屋每处降1级（项目灰模）；涨价卡使下一笔收租提高50%；遥控骰子指定1–6，超级骰子指定1–12；路障在后6格放置；随意门只布设在功能节点。\n6. 定向与资金卡：拾取卡从5格内对手随机取得一张；查账卡取得目标现金15%；免费卡只在500以上租金提示时可用；均贫卡平均双方现金，均富卡平均全部未破产玩家现金。均贫／均富不含存款和地产。\n7. 大型建筑：研究站按所有者回合推进研发；能源站让敌方卡店购卡加价并在所有者落地时给收入；旅宿站收费后使对手下次移动休整一次。\n8. 角色：陈千语的地产收租有项目倍率；佩丽卡只保护已登记的负面 NPC 分量；提弗洛斯在卡店有优惠与离店补给；管理员成功布设随意门可获超级骰子。\n9. 破产、胜负与保存：进入他人地产但现金不足交租时，立即破产，现金与存款转给地主；名下地产变回无主但保留建筑类型和等级。12轮后按现金、存款与地产估值结算。可在任何当前页面保存；事件和均贫目标选择等中间状态可由快照恢复。"
	for child in action_row.get_children(): child.queue_free()
	_button("返回当前页面", _return_from_tutorial)
	for child in board_grid.get_children(): child.queue_free()

func _return_from_tutorial() -> void:
	if started:
		_refresh()
	else:
		_show_setup()

func _result_summary() -> String:
	var lines: Array[String] = ["本局资产结算："]
	for player_id in range(game.players.size()):
		var player: Dictionary = game.players[player_id]
		lines.append("%s：%d%s" % [player.name, game.score_for(player_id), "（破产）" if player.bankrupt else ""])
	return "\n".join(lines)

func _start_selected_match() -> void:
	if setup_profiles.size() != setup_human_count:
		return
	game = GameState.new(20260919, setup_human_count, setup_profiles)
	started = true
	game.run_ai_until_human()
	_refresh()

func _service_buttons() -> void:
	var kind: String = game.board[game.get_current().position].type
	if kind == "CARD_SHOP": _button("随机买卡", func(): _service("BUY_CARD")); _button("离开卡店", func(): _service("LEAVE_CARD_SHOP"))
	elif kind == "BANK": _button("存入500", func(): _service("DEPOSIT")); _button("取出500", func(): _service("WITHDRAW"))
	elif kind in ["EVENT", "MYSTERY"]: _button("处理事件", func(): _service("RESOLVE_EVENT"))
	elif kind == "TRANSIT": _button("中转前进6格", func(): _service("TRANSIT"))

func _render_board() -> void:
	for child in board_grid.get_children(): child.queue_free()
	for slot in game.board:
		var button := Button.new()
		var text := "%02d %s" % [slot.index, slot.label]
		if slot.has("branches"): text += " ↗"
		if int(slot.get("roadblock_owner", -1)) >= 0: text += " ⛔"
		if int(slot.get("portal_owner", -1)) >= 0: text += " 🚪"
		if slot.has("property_id"):
			var property: Dictionary = game.properties[slot.property_id]
			text += "\n%s %s" % [property.id, "空" if property.owner < 0 else game.players[property.owner].name]
			text += " L%d" % property.level
			if property.large and not str(property.large_type).is_empty():
				text += " " + str(property.large_type)
				if property.large_type == "研究站" and not property.research_job.is_empty():
					text += " " + ("待领" if property.research_job.status == "READY" else "研%d" % int(property.research_job.remaining))
		button.text = text
		button.custom_minimum_size = Vector2(96, 58)
		if slot.index == game.get_current().position: button.modulate = Color(1.0, 0.85, 0.45)
		elif slot.type in ["CARD_SHOP", "BANK", "EVENT", "MYSTERY", "REWARD", "PENALTY", "TRANSIT"]: button.modulate = Color(0.78, 0.9, 1.0)
		board_grid.add_child(button)

func _post_action() -> void:
	game.run_ai_until_human()
	_refresh()

func _roll() -> void: game.roll_for_current(); _refresh()
func _route(destination: int) -> void: game.choose_route(destination); _refresh()
func _remote_die(value: int) -> void: game.choose_remote_die(value); _refresh()
func _super_die(value: int) -> void: game.choose_super_die(value); _refresh()
func _roadblock(target: int) -> void: game.choose_roadblock_target(target); _refresh()
func _portal(target: int) -> void: game.choose_portal_target(target); _refresh()
func _pickup(target_id: int) -> void: game.choose_pickup_target(target_id); _refresh()
func _audit(target_id: int) -> void: game.choose_audit_target(target_id); _refresh()
func _equalize(target_id: int) -> void: game.choose_equalize_target(target_id); _refresh()
func _machine_worker(property_id: String) -> void: game.choose_machine_worker_target(property_id); _refresh()
func _remodel_target(property_id: String) -> void: game.choose_remodel_target(property_id); _refresh()
func _remodel_type(target_type: String) -> void: game.choose_remodel_type(target_type); _refresh()
func _force_purchase(property_id: String) -> void: game.choose_force_purchase_target(property_id); _refresh()
func _swap_own(property_id: String) -> void: game.choose_swap_own_target(property_id); _refresh()
func _swap_other(property_id: String) -> void: game.choose_swap_other_target(property_id); _refresh()
func _rent_reaction(use_free: bool) -> void: game.resolve_rent_reaction(use_free); _refresh()
func _incoming_card(old_card_id: String) -> void: game.resolve_incoming_card(old_card_id); _refresh()
func _cancel_card_target() -> void: game.cancel_card_target(); _refresh()
func _event_choice(choice_id: String) -> void: game.resolve_event_choice(choice_id); _refresh()
func _open_research() -> void: game.open_research_management(); _refresh()
func _research_property(property_id: String) -> void: game.select_research_property(property_id); _refresh()
func _research(card_id: String) -> void: game.start_research(card_id); _refresh()
func _replace_research_card(card_id: String) -> void: game.replace_research_card(card_id); _refresh()
func _cancel_research() -> void: game.cancel_research_management(); _refresh()
func _buy() -> void: game.buy_pending_property(); _refresh()
func _skip() -> void: game.skip_pending_property(); _refresh()
func _large(kind: String) -> void: game.choose_large_type(kind); _refresh()
func _build() -> void: game.build_current_property(); _refresh()
func _card(card_id: String) -> void: game.use_card(card_id); _refresh()
func _service(action: String) -> void: game.resolve_service(action); _refresh()
func _end_turn() -> void: game.end_turn(); _post_action()

func _save() -> void:
	game.message = "已保存到 user://talos_board_save.json。" if game.save_to_path("user://talos_board_save.json") else "保存失败。"
	_refresh()

func _load() -> void:
	if not FileAccess.file_exists("user://talos_board_save.json"):
		game.message = "没有可读取的存档。"; _refresh(); return
	game.message = "存档已恢复。" if game.load_from_path("user://talos_board_save.json") else "存档格式无效。"
	_refresh()
