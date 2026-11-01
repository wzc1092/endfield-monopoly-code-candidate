class_name TalosGameState
extends RefCounted

const MAX_HAND := 4
const VALID_SAVE_PHASES: Array[String] = ["ROLL", "ROUTE_CHOICE", "ACTION", "PROPERTY_DECISION", "LARGE_CHOICE", "SERVICE", "RESEARCH_MANAGE", "RESEARCH_CHOICE", "RESEARCH_REPLACE_CARD", "EVENT_CHOICE", "REMOTE_DIE_CHOICE", "SUPER_DIE_CHOICE", "ROADBLOCK_TARGET", "PORTAL_TARGET", "PICKUP_TARGET", "AUDIT_TARGET", "EQUALIZE_TARGET", "MACHINE_WORKER_TARGET", "REMODEL_TARGET", "REMODEL_TYPE", "FORCE_PURCHASE_TARGET", "SWAP_OWN_TARGET", "SWAP_OTHER_TARGET", "RENT_REACTION", "CARD_REPLACE"]
const SAVE_TARGET_PHASE_CARDS := {
	"REMOTE_DIE_CHOICE": "remote_die", "SUPER_DIE_CHOICE": "super_die", "ROADBLOCK_TARGET": "roadblock", "PORTAL_TARGET": "portal", "PICKUP_TARGET": "pickup", "AUDIT_TARGET": "audit", "EQUALIZE_TARGET": "equalize_pair", "MACHINE_WORKER_TARGET": "machine_worker", "REMODEL_TARGET": "remodel", "REMODEL_TYPE": "remodel", "FORCE_PURCHASE_TARGET": "force_purchase", "SWAP_OWN_TARGET": "swap_houses", "SWAP_OTHER_TARGET": "swap_houses"
}
const DEFAULT_CARD_CATALOG := [
	{"id": "shield", "name": "护盾卡", "price": 300, "description": "下一次应付租金为0"},
	{"id": "crew", "name": "施工卡", "price": 360, "description": "当前自己地产免费加盖1级"},
	{"id": "boost", "name": "涨价卡", "price": 420, "description": "下一次收租提高50%"},
	{"id": "remote_die", "name": "遥控骰子", "price": 400, "description": "指定下一次掷骰点数", "effect": "remote_die"},
	{"id": "super_die", "name": "超级骰子", "price": 520, "description": "指定下一次掷骰点数（1–12）", "effect": "super_die"},
	{"id": "roadblock", "name": "路障卡", "price": 380, "description": "放置一次性路障", "effect": "roadblock"},
	{"id": "portal", "name": "随意门", "price": 460, "description": "在空闲功能节点布设一次性随意门；踩中后随机跃迁", "effect": "portal"},
	{"id": "pickup", "name": "拾取卡", "price": 440, "description": "从5格内对手取得一张卡", "effect": "pickup"},
	{"id": "audit", "name": "查账卡", "price": 160, "description": "取得对手现金的15%", "effect": "audit"},
	{"id": "free", "name": "免费卡", "price": 300, "description": "高额租金反应窗口免付现金", "effect": "free"},
	{"id": "equalize_pair", "name": "均贫卡", "price": 220, "description": "与5格内一名玩家平均现金", "effect": "equalize_pair"},
	{"id": "equalize_all", "name": "均富卡", "price": 420, "description": "全体活跃玩家平均现金", "effect": "equalize_all"},
	{"id": "machine_worker", "name": "机器工人卡", "price": 220, "description": "使5格内一处己方已建地产免费升1级", "effect": "machine_worker"},
	{"id": "remodel", "name": "改建卡", "price": 220, "description": "将5格内一处已建大型地产改为另一种功能类型", "effect": "remodel"},
	{"id": "force_purchase", "name": "购地卡", "price": 300, "description": "按灰模市价强制收购5格内对手地产，连同建筑取得", "effect": "force_purchase"},
	{"id": "swap_houses", "name": "换屋卡", "price": 240, "description": "交换5格内己方与对手普通地产的建筑等级，不交换土地", "effect": "swap_houses"},
	{"id": "engineering_truck", "name": "工程车卡", "price": 180, "description": "下一次正常移动时，周围高等级普通房屋各降1级（项目灰模）", "effect": "engineering_truck"}
]

var rng := RandomNumberGenerator.new()
var seed_value := 0
var board_functions: Array = ["CARD_SHOP", "BANK", "EVENT", "REWARD", "CARD_SHOP", "BANK", "EVENT", "PENALTY", "MYSTERY", "TRANSIT"]
var normal_per_function := 4
var large_property_count := 11
var starting_cash := 5000
var starting_bank := 1000
var start_grant := 250
var max_rounds := 12
var rules_source := "builtin fallback"
var card_catalog = DEFAULT_CARD_CATALOG.duplicate(true)
var junctions: Dictionary = {}
var research_recipes: Array[Dictionary] = []
var event_catalog: Array[Dictionary] = []
var board: Array[Dictionary] = []
var properties: Dictionary = {}
var players: Array[Dictionary] = []
var current_player := 0
var round := 1
var phase := "ROLL"
var last_roll := 0
var remaining_steps := 0
var message := "轮到陈千语掷骰。"
var pending_property_id := ""
var pending_card_id := ""
var pending_research_property_id := ""
var pending_remodel_property_id := ""
var pending_force_purchase_property_id := ""
var pending_swap_own_property_id := ""
var pending_event: Dictionary = {}
var pending_rent: Dictionary = {}
var pending_incoming_card: Dictionary = {}
var game_over := false
var winner_id := -1

func _init(seed: int = 20260919, human_count: int = 1, human_profiles: Array = []) -> void:
	seed_value = seed
	rng.seed = seed
	load_rules_from_path("res://data/demo_rules.json")
	_build_board()
	players = _players_from_rules(clamp(human_count, 1, 4), human_profiles)

func _player(display_name: String, human: bool, profile: String) -> Dictionary:
	return {"name": display_name, "human": human, "profile": profile, "cash": starting_cash, "bank": starting_bank, "position": 0, "hand": [], "property_ids": [], "landing_build_lock": "", "shield": false, "rent_boost": false, "pending_die": 0, "hotel_skip": 0, "hotel_protection": 0, "protected_move": false, "attached_divine": "", "divine_turns": 0, "engineering_truck_steps": 0, "engineering_truck_hits": [], "engineering_truck_last_damage": [], "bankrupt": false}

func _players_from_rules(human_count: int, human_profiles: Array = []) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var file := FileAccess.open("res://data/demo_rules.json", FileAccess.READ)
	if file == null:
		return _fallback_players(human_count, human_profiles)
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or not parsed.get("roster") is Array:
		return _fallback_players(human_count, human_profiles)
	for index in range(parsed.roster.size()):
		var entry = parsed.roster[index]
		if entry is Dictionary and entry.has_all(["name", "human", "profile"]):
			var selected_human := index < human_count if human_profiles.is_empty() else str(entry.profile) in human_profiles
			result.append(_player(str(entry.name), selected_human, str(entry.profile)))
	if result.size() != 4 or result.filter(func(player): return player.human).size() != human_count:
		return _fallback_players(human_count, human_profiles)
	return result

func _fallback_players(human_count: int, human_profiles: Array = []) -> Array[Dictionary]:
	return [
		_player("陈千语", human_profiles.has("RR01") if not human_profiles.is_empty() else human_count >= 1, "RR01"),
		_player("佩丽卡", human_profiles.has("RR03") if not human_profiles.is_empty() else human_count >= 2, "RR03"),
		_player("提弗洛斯", human_profiles.has("RR12") if not human_profiles.is_empty() else human_count >= 3, "RR12"),
		_player("管理员", human_profiles.has("RR16") if not human_profiles.is_empty() else human_count >= 4, "RR16")
	]

func load_rules_from_path(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or not parsed.has_all(["schema_version", "board", "economy", "roster", "cards", "research", "events"]):
		return false
	var board_data = parsed.board
	var economy_data = parsed.economy
	if not board_data is Dictionary or not economy_data is Dictionary:
		return false
	if not board_data.get("functions") is Array or board_data.functions.size() != 10 or not board_data.get("junctions") is Dictionary:
		return false
	if int(board_data.get("normal_per_function", 0)) != 4 or int(board_data.get("large_property_count", 0)) != 11:
		return false
	for function_type in board_data.functions:
		if str(function_type) not in ["CARD_SHOP", "BANK", "EVENT", "REWARD", "PENALTY", "MYSTERY", "TRANSIT"]:
			return false
	var loaded_junctions: Dictionary = {}
	for source_index in board_data.junctions:
		var destinations = board_data.junctions[source_index]
		var source_number := int(source_index)
		if source_number < 0 or source_number >= 73 or not destinations is Array or destinations.size() != 2:
			return false
		var normalized_destinations: Array = []
		for destination in destinations:
			var destination_number := int(destination)
			if destination_number < 0 or destination_number >= 73:
				return false
			normalized_destinations.append(destination_number)
		loaded_junctions[str(source_number)] = normalized_destinations
	if int(economy_data.get("starting_cash", 0)) <= 0 or int(economy_data.get("starting_bank", -1)) < 0 or int(economy_data.get("start_grant", 0)) < 0 or int(economy_data.get("max_rounds", 0)) < 1:
		return false
	if not parsed.cards is Array or parsed.cards.is_empty():
		return false
	var loaded_cards: Array[Dictionary] = []
	for card in parsed.cards:
		if not card is Dictionary or not card.has_all(["id", "name", "price", "description", "effect"]) or int(card.price) <= 0:
			return false
		loaded_cards.append(card)
	if not parsed.research is Dictionary or not parsed.research.get("recipes") is Array or parsed.research.recipes.is_empty():
		return false
	var known_card_ids: Array[String] = []
	for card in loaded_cards:
		known_card_ids.append(str(card.id))
	var loaded_recipes: Array[Dictionary] = []
	for recipe in parsed.research.recipes:
		if not recipe is Dictionary or not recipe.has_all(["card_id", "min_level", "cost", "owner_turns"]):
			return false
		if str(recipe.card_id) not in known_card_ids or int(recipe.min_level) < 1 or int(recipe.min_level) > 3 or int(recipe.cost) < 0 or int(recipe.owner_turns) < 1:
			return false
		loaded_recipes.append(recipe)
	if not parsed.events is Array or parsed.events.is_empty():
		return false
	var loaded_events: Array[Dictionary] = []
	for event in parsed.events:
		if not event is Dictionary or not event.has_all(["id", "title", "choices"]) or not event.choices is Array or event.choices.size() < 2:
			return false
		for choice in event.choices:
			if not choice is Dictionary or not choice.has_all(["id", "label", "cash_delta"]):
				return false
			if choice.has("grant_card") and str(choice.grant_card) not in known_card_ids:
				return false
		loaded_events.append(event)
	board_functions = board_data.functions.duplicate()
	normal_per_function = int(board_data.normal_per_function)
	large_property_count = int(board_data.large_property_count)
	starting_cash = int(economy_data.starting_cash)
	starting_bank = int(economy_data.starting_bank)
	start_grant = int(economy_data.start_grant)
	max_rounds = int(economy_data.max_rounds)
	card_catalog = loaded_cards
	junctions = loaded_junctions
	research_recipes = loaded_recipes
	event_catalog = loaded_events
	rules_source = path
	return true

func _build_board() -> void:
	board.clear()
	properties.clear()
	_add_slot("START", "起点")
	var normal_index := 0
	var large_index := 0
	for group in range(board_functions.size()):
		for _unused in range(normal_per_function):
			_add_property(false, normal_index)
			normal_index += 1
		if large_index < large_property_count:
			_add_large_pair(large_index)
			large_index += 1
		var function_type := str(board_functions[group])
		_add_slot(function_type, _function_label(function_type))
	while large_index < large_property_count:
		_add_large_pair(large_index)
		large_index += 1
	for source_key in junctions:
		var source_index := int(source_key)
		if source_index >= 0 and source_index < board.size():
			board[source_index].branches = junctions[source_key].duplicate()

func _add_slot(slot_type: String, label: String) -> void:
	board.append({"index": board.size(), "type": slot_type, "label": label, "roadblock_owner": -1, "portal_owner": -1})

func _add_property(large: bool, index: int) -> void:
	var property_id := ("L" if large else "S") + str(index + 1).pad_zeros(2)
	var price := (1400 + (index % 4) * 150) if large else (400 + (index % 5) * 100)
	properties[property_id] = {"id": property_id, "large": large, "owner": -1, "price": price, "level": 0, "large_type": "", "rent": 0 if large else int(price / 4), "research_job": {}}
	board.append({"index": board.size(), "type": "LARGE" if large else "PROPERTY", "label": "大型空地" if large else "普通空地", "property_id": property_id, "roadblock_owner": -1, "portal_owner": -1})

func _add_large_pair(index: int) -> void:
	var property_id := "L" + str(index + 1).pad_zeros(2)
	var price := 1400 + (index % 4) * 150
	properties[property_id] = {"id": property_id, "large": true, "owner": -1, "price": price, "level": 0, "large_type": "", "rent": 0, "research_job": {}}
	for part in range(2):
		board.append({"index": board.size(), "type": "LARGE", "label": "大型空地 %d/2" % (part + 1), "property_id": property_id, "part": part + 1, "roadblock_owner": -1})

func _function_label(slot_type: String) -> String:
	var labels := {"CARD_SHOP": "卡店", "BANK": "银行", "EVENT": "事件", "REWARD": "补给", "PENALTY": "消耗", "MYSTERY": "奇遇", "TRANSIT": "中转"}
	return labels.get(slot_type, slot_type)

func get_current() -> Dictionary:
	return players[current_player]

func profile_summary(player_id: int = current_player) -> String:
	if player_id < 0 or player_id >= players.size():
		return "无"
	match str(players[player_id].profile):
		"RR01": return "收取租金提高20%"
		"RR03": return "免除登记的乞丐／犬类路面NPC负面分量"
		"RR12": return "卡店价格80%；离店时手牌未满可补给1张卡"
		"RR16": return "成功布设随意门后，手牌未满获得超级骰子"
	return "暂未接入天赋"

func roll_for_current(forced_roll: int = 0) -> bool:
	if game_over or phase != "ROLL":
		return false
	var player := get_current()
	if int(player.get("hotel_skip", 0)) > 0:
		player.hotel_skip = int(player.hotel_skip) - 1
		player.hotel_protection = 1
		if int(player.get("engineering_truck_steps", 0)) > 0:
			player.engineering_truck_steps = 0
			player.engineering_truck_hits = []
			message = "%s 的工程车因本次移动机会被休整阻断而结束。" % player.name
		phase = "ACTION"
		message += "%s 正在行程休整，本次移动机会已跳过；下一次正常移动免旅宿站控制。" % player.name
		return true
	player.protected_move = int(player.get("hotel_protection", 0)) > 0
	last_roll = forced_roll if forced_roll >= 1 and forced_roll <= 12 else int(player.get("pending_die", 0))
	if last_roll < 1 or last_roll > 12:
		last_roll = rng.randi_range(1, 6)
	player.pending_die = 0
	remaining_steps = last_roll
	return _advance_path()

func _advance_path(selected_destination: int = -1) -> bool:
	if remaining_steps <= 0:
		return false
	var player := get_current()
	var forced_choice := selected_destination
	while remaining_steps > 0:
		var current_slot: Dictionary = board[player.position]
		var branch_options: Array = current_slot.get("branches", [])
		var next_position := (int(player.position) + 1) % board.size()
		if branch_options.size() > 1:
			if forced_choice >= 0:
				if forced_choice not in branch_options:
					return false
				next_position = forced_choice
				forced_choice = -1
			elif player.human:
				phase = "ROUTE_CHOICE"
				message = "%s 到达分岔，请选择后续路线（剩余%d步）。" % [player.name, remaining_steps]
				return true
			else:
				next_position = int(branch_options[rng.randi_range(0, branch_options.size() - 1)])
		var old_position: int = player.position
		player.position = next_position
		remaining_steps -= 1
		if next_position <= old_position:
			player.cash += start_grant
			message = "%s 经过起点，获得%d资金。" % [player.name, start_grant]
		var roadblock_owner := int(board[next_position].get("roadblock_owner", -1))
		if roadblock_owner >= 0 and roadblock_owner != current_player:
			board[next_position].roadblock_owner = -1
			_apply_engineering_truck_at(player, next_position)
			remaining_steps = 0
			phase = "ACTION"
			message = "%s 被%s的路障拦下，停止在%02d。" % [player.name, players[roadblock_owner].name, next_position]
			var engineering_damage: Array = player.get("engineering_truck_last_damage", [])
			if not engineering_damage.is_empty():
				message += " 工程车使%s各降1级。" % ", ".join(engineering_damage)
				player.engineering_truck_last_damage = []
			return true
		_apply_engineering_truck_at(player, next_position)
		if _trigger_portal_chain(player):
			remaining_steps = 0
			_resolve_landing()
			return true
	_resolve_landing()
	return true

func _apply_engineering_truck_at(player: Dictionary, entered_position: int) -> void:
	var remaining := int(player.get("engineering_truck_steps", 0))
	if remaining <= 0:
		return
	player.engineering_truck_steps = remaining - 1
	var hit_ids: Array = player.get("engineering_truck_hits", [])
	var damaged: Array = []
	for property_id in properties:
		var property: Dictionary = properties[property_id]
		var anchor := _property_anchor(str(property_id))
		if bool(property.large) or int(property.level) < 2 or anchor < 0 or str(property_id) in hit_ids:
			continue
		var distance: int = abs(anchor - entered_position)
		if min(distance, board.size() - distance) > 1:
			continue
		property.level = int(property.level) - 1
		property.rent = max(0, int(property.rent) - 180)
		hit_ids.append(str(property_id))
		damaged.append(str(property_id))
	player.engineering_truck_hits = hit_ids
	if not damaged.is_empty():
		player.engineering_truck_last_damage = damaged
	if int(player.engineering_truck_steps) == 0:
		player.engineering_truck_hits = []

func _trigger_portal_chain(player: Dictionary) -> bool:
	var used_any := false
	var visited: Dictionary = {}
	while int(board[int(player.position)].get("portal_owner", -1)) >= 0:
		var origin: int = int(player.position)
		if visited.has(origin):
			break
		visited[origin] = true
		board[origin].portal_owner = -1
		var destinations: Array = []
		for index in range(board.size()):
			if index != origin:
				destinations.append(index)
		if destinations.is_empty():
			break
		var destination: int = int(destinations[rng.randi_range(0, destinations.size() - 1)])
		player.position = destination
		used_any = true
		message = "%s 触发随意门，从%02d随机跃迁到%02d。" % [player.name, origin, destination]
	return used_any

func get_route_options() -> Array:
	if phase != "ROUTE_CHOICE":
		return []
	return board[get_current().position].get("branches", []).duplicate()

func choose_route(destination: int) -> bool:
	if phase != "ROUTE_CHOICE":
		return false
	return _advance_path(destination)

func _resolve_landing() -> void:
	var player := get_current()
	var slot: Dictionary = board[player.position]
	match slot.type:
		"PROPERTY", "LARGE":
			var property: Dictionary = properties[slot.property_id]
			if property.owner < 0:
				pending_property_id = property.id
				phase = "PROPERTY_DECISION"
				message = "%s 到达%s，售价%d。" % [player.name, slot.label, property.price]
			elif property.owner == current_player:
				phase = "ACTION"
				message = "%s 到达自己的%s。" % [player.name, slot.label]
				if property.large and property.large_type == "能源站":
					_grant_energy_landing(property)
			else:
				_charge_rent(property)
				if phase != "RENT_REACTION": phase = "ACTION"
		"CARD_SHOP", "BANK", "EVENT", "MYSTERY", "TRANSIT":
			phase = "SERVICE"
			message = "%s 到达%s。" % [player.name, slot.label]
		"REWARD":
			player.cash += 350
			phase = "ACTION"
			message = "%s 获得补给350。" % player.name
		"PENALTY":
			if int(player.cash) < 300:
				_declare_bankruptcy(current_player, -1, "%s 无法支付消耗300。" % player.name)
			else:
				player.cash -= 300
				phase = "ACTION"
				message = "%s 支付消耗300。" % player.name
		_:
			phase = "ACTION"
			message = "%s 到达%s。" % [player.name, slot.label]
	var engineering_damage: Array = player.get("engineering_truck_last_damage", [])
	if not engineering_damage.is_empty():
		message += " 工程车使%s各降1级。" % ", ".join(engineering_damage)
		player.engineering_truck_last_damage = []
	if bool(player.get("protected_move", false)):
		player.hotel_protection = 0
		player.protected_move = false

func buy_pending_property() -> bool:
	if phase != "PROPERTY_DECISION" or pending_property_id.is_empty():
		return false
	var player := get_current()
	var property: Dictionary = properties[pending_property_id]
	if player.cash < property.price:
		message = "%s 的现金不足，不能购买。" % player.name
		return false
	player.cash -= property.price
	property.owner = current_player
	player.property_ids.append(property.id)
	player.landing_build_lock = property.id
	if property.large:
		if str(property.large_type).is_empty():
			phase = "LARGE_CHOICE"
			message = "%s 买下大型空地，请选择建设方向。" % player.name
		else:
			phase = "ACTION"
			message = "%s 接手已建成的%s（%d级）。" % [player.name, property.large_type, property.level]
	elif int(property.level) <= 0:
		property.level = 1
		property.rent = int(property.price / 3)
		phase = "ACTION"
		message = "%s 买下普通空地并建成1级住宅。" % player.name
	else:
		phase = "ACTION"
		message = "%s 接手已建成的普通地产（%d级）。" % [player.name, property.level]
	return true

func choose_large_type(kind: String) -> bool:
	if phase != "LARGE_CHOICE" or kind not in ["研究站", "能源站", "旅宿站"]:
		return false
	var property: Dictionary = properties[pending_property_id]
	property.large_type = kind
	property.level = 1
	property.rent = {"研究站": 0, "能源站": 0, "旅宿站": 90}[kind]
	phase = "ACTION"
	message = "%s 建成1级%s。" % [get_current().name, kind]
	return true

func skip_pending_property() -> void:
	if phase == "PROPERTY_DECISION":
		pending_property_id = ""
		phase = "ACTION"
		message = "%s 放弃购买。" % get_current().name

func get_owned_research_properties() -> Array:
	var result: Array = []
	for property_id in get_current().property_ids:
		var property: Dictionary = properties[property_id]
		if property.large and property.large_type == "研究站":
			result.append(property_id)
	return result

func open_research_management() -> bool:
	if phase != "ACTION" or get_owned_research_properties().is_empty():
		return false
	phase = "RESEARCH_MANAGE"
	message = "选择要管理的研究站。"
	return true

func select_research_property(property_id: String) -> bool:
	if phase != "RESEARCH_MANAGE" or property_id not in get_owned_research_properties():
		return false
	var property: Dictionary = properties[property_id]
	pending_research_property_id = property_id
	if property.research_job.is_empty():
		phase = "RESEARCH_CHOICE"
		message = "%s 当前空闲，请选择研发方案。" % property_id
		return true
	if str(property.research_job.status) == "READY":
		return collect_research(property_id)
	phase = "ACTION"
	message = "%s 正在研发%s，还需%d次本人回合开始。" % [property_id, property.research_job.card_id, int(property.research_job.remaining)]
	return true

func get_available_research_recipes() -> Array:
	if phase != "RESEARCH_CHOICE" or pending_research_property_id.is_empty():
		return []
	var property: Dictionary = properties[pending_research_property_id]
	var result: Array = []
	for recipe in research_recipes:
		if int(recipe.min_level) <= int(property.level):
			result.append(recipe.duplicate())
	return result

func start_research(card_id: String) -> bool:
	if phase != "RESEARCH_CHOICE" or pending_research_property_id.is_empty():
		return false
	var property: Dictionary = properties[pending_research_property_id]
	if not property.research_job.is_empty():
		return false
	var selected_recipe: Dictionary = {}
	for recipe in get_available_research_recipes():
		if str(recipe.card_id) == card_id:
			selected_recipe = recipe
			break
	if selected_recipe.is_empty() or get_current().cash < int(selected_recipe.cost):
		return false
	get_current().cash -= int(selected_recipe.cost)
	property.research_job = {"card_id": card_id, "remaining": int(selected_recipe.owner_turns), "status": "RESEARCHING"}
	pending_research_property_id = ""
	phase = "ACTION"
	message = "%s 开始研发%s，需要%d次本人回合开始。" % [property.id, card_id, int(selected_recipe.owner_turns)]
	return true

func collect_research(property_id: String) -> bool:
	if phase not in ["RESEARCH_MANAGE", "RESEARCH_REPLACE_CARD"] or property_id not in get_owned_research_properties():
		return false
	var property: Dictionary = properties[property_id]
	if property.research_job.is_empty() or str(property.research_job.status) != "READY":
		return false
	if get_current().hand.size() >= MAX_HAND:
		pending_research_property_id = property_id
		phase = "RESEARCH_REPLACE_CARD"
		message = "手牌已满，选择一张旧牌替换研发成果，或取消领取。"
		return false
	get_current().hand.append(str(property.research_job.card_id))
	message = "%s 领取研发成果%s。" % [property.id, property.research_job.card_id]
	property.research_job = {}
	pending_research_property_id = ""
	phase = "ACTION"
	return true

func replace_research_card(old_card_id: String) -> bool:
	if phase != "RESEARCH_REPLACE_CARD" or pending_research_property_id.is_empty() or not get_current().hand.has(old_card_id):
		return false
	var property: Dictionary = properties[pending_research_property_id]
	if property.research_job.is_empty() or str(property.research_job.status) != "READY":
		return false
	get_current().hand.erase(old_card_id)
	get_current().hand.append(str(property.research_job.card_id))
	message = "%s 弃置%s并领取研发成果%s。" % [property.id, old_card_id, property.research_job.card_id]
	property.research_job = {}
	pending_research_property_id = ""
	phase = "ACTION"
	return true

func cancel_research_management() -> bool:
	if phase not in ["RESEARCH_MANAGE", "RESEARCH_CHOICE", "RESEARCH_REPLACE_CARD"]:
		return false
	pending_research_property_id = ""
	phase = "ACTION"
	message = "已返回行动阶段，研究任务与成果未改变。"
	return true

func _advance_research_for(player_id: int) -> void:
	for property_id in players[player_id].property_ids:
		var property: Dictionary = properties[property_id]
		if not property.large or property.large_type != "研究站" or property.research_job.is_empty():
			continue
		if str(property.research_job.status) != "RESEARCHING":
			continue
		property.research_job.remaining = int(property.research_job.remaining) - 1
		if int(property.research_job.remaining) <= 0:
			property.research_job.remaining = 0
			property.research_job.status = "READY"
			message = "%s 的%s研发完成，等待领取。" % [players[player_id].name, property.id]

func _upgrade_property(property: Dictionary, free: bool = false) -> bool:
	if int(property.owner) != current_player or int(property.level) < 1 or int(property.level) >= 3:
		return false
	var cost: int = 0 if free else 300 * int(property.level)
	if get_current().cash < cost:
		return false
	get_current().cash -= cost
	property.level += 1
	if property.large and property.large_type == "旅宿站":
		property.rent = [90, 140, 200][property.level - 1]
	elif not property.large:
		property.rent += 180
	return true

func build_current_property(free: bool = false) -> bool:
	if phase not in ["ACTION", "SERVICE"]:
		return false
	var slot: Dictionary = board[get_current().position]
	if not slot.has("property_id"):
		message = "当前格不是可建设的己方地产。"
		return false
	var property: Dictionary = properties[slot.property_id]
	if not free and str(get_current().get("landing_build_lock", "")) == str(property.id):
		message = "刚购买的地产已完成本次落地建设，不能同回合再次普通建设。"
		return false
	if not _upgrade_property(property, free):
		message = "该地产不能继续建设，或现金不足。"
		return false
	message = "%s 将%s升级到%d级。" % [get_current().name, property.id, property.level]
	return true

func resolve_service(action: String) -> bool:
	if phase != "SERVICE":
		return false
	var player := get_current()
	var slot: Dictionary = board[player.position]
	match slot.type:
		"CARD_SHOP":
			if action == "BUY_CARD":
				return _buy_card()
			if action == "LEAVE_CARD_SHOP":
				message = "%s 离开卡店。" % player.name
				_grant_rr12_shop_exit_card(player)
				if phase != "CARD_REPLACE":
					phase = "ACTION"
				return true
			return false
		"BANK":
			if action == "DEPOSIT" and player.cash >= 500:
				player.cash -= 500; player.bank += 500; message = "%s 存入500。" % player.name; phase = "ACTION"; return true
			if action == "WITHDRAW" and player.bank >= 500:
				player.bank -= 500; player.cash += 500; message = "%s 取出500。" % player.name; phase = "ACTION"; return true
		"EVENT", "MYSTERY":
			if action == "RESOLVE_EVENT":
				return _begin_event()
		"TRANSIT":
			if action == "TRANSIT":
				player.position = (player.position + 6) % board.size(); message = "%s 使用中转前进6格。" % player.name; _resolve_landing(); return true
	return false

func _buy_card() -> bool:
	var player := get_current()
	if player.hand.size() >= MAX_HAND:
		message = "手牌已满，不能购买。"
		return false
	var card: Dictionary = card_catalog[rng.randi_range(0, card_catalog.size() - 1)].duplicate()
	var multiplier := 1.0
	if player.profile == "RR12":
		multiplier *= 0.8
	var energy_surcharge_bp := _energy_surcharge_bp(current_player)
	if energy_surcharge_bp > 0:
		multiplier *= 1.0 + float(energy_surcharge_bp) / 10000.0
	var price: int = int(float(card.price) * multiplier)
	if player.cash < price:
		message = "现金不足，不能购买卡牌。"
		return false
	player.cash -= price
	player.hand.append(card.id)
	message = "%s 以%d购买%s。" % [player.name, price, card.name]
	if energy_surcharge_bp > 0:
		message += " 敌方能源中心附加%d%%。" % int(energy_surcharge_bp / 100)
	_grant_rr12_shop_exit_card(player)
	phase = "ACTION"
	return true

func _grant_rr12_shop_exit_card(player: Dictionary) -> void:
	if player.profile != "RR12":
		return
	var extra: Dictionary = card_catalog[rng.randi_range(0, card_catalog.size() - 1)]
	var delivered := _offer_card(current_player, str(extra.id), "提弗洛斯离店补给")
	message += " 提弗洛斯获得离店补给%s。" % extra.name if delivered else " 提弗洛斯的离店补给%s等待手牌裁决。" % extra.name

func _find_card(card_id: String) -> Dictionary:
	for card in card_catalog:
		if str(card.id) == card_id:
			return card.duplicate(true)
	return {}

func get_card_name(card_id: String) -> String:
	var card := _find_card(card_id)
	return str(card.get("name", card_id))

func get_card_description(card_id: String) -> String:
	var card := _find_card(card_id)
	return str(card.get("description", ""))

func _offer_card(player_id: int, card_id: String, source: String) -> bool:
	if player_id < 0 or player_id >= players.size() or _find_card(card_id).is_empty():
		return false
	var receiver: Dictionary = players[player_id]
	if receiver.hand.size() < MAX_HAND:
		receiver.hand.append(card_id)
		return true
	pending_incoming_card = {"recipient_id": player_id, "card_id": card_id, "source": source}
	phase = "CARD_REPLACE"
	return false

func get_pending_incoming_card() -> Dictionary:
	return pending_incoming_card.duplicate(true) if phase == "CARD_REPLACE" else {}

func resolve_incoming_card(old_card_id: String = "") -> bool:
	if phase != "CARD_REPLACE" or pending_incoming_card.is_empty() or int(pending_incoming_card.get("recipient_id", -1)) != current_player:
		return false
	var receiver := get_current()
	var card_id := str(pending_incoming_card.card_id)
	var source := str(pending_incoming_card.source)
	if old_card_id.is_empty():
		message = "%s：放弃新获得的%s。" % [source, card_id]
	elif receiver.hand.has(old_card_id):
		receiver.hand.erase(old_card_id)
		receiver.hand.append(card_id)
		message = "%s：弃置%s，保留新获得的%s。" % [source, old_card_id, card_id]
	else:
		return false
	pending_incoming_card = {}
	phase = "ACTION"
	return true

func _energy_surcharge_bp(buyer_id: int) -> int:
	var best_bp := 0
	for property_id in properties:
		var property: Dictionary = properties[property_id]
		if property.large and property.large_type == "能源站" and int(property.owner) >= 0 and int(property.owner) != buyer_id:
			best_bp = max(best_bp, [1000, 2000, 3000][clamp(int(property.level), 1, 3) - 1])
	return best_bp

func _grant_energy_landing(property: Dictionary) -> void:
	var level: int = clamp(int(property.level), 1, 3)
	var base: int = [400, 640, 960][level - 1]
	var roll: int = rng.randi_range(1, 100)
	var multiplier_bp: int = 7500 if roll <= 20 else 10000 if roll <= 70 else 15000 if roll <= 95 else 20000
	var income := int(float(base) * float(multiplier_bp) / 10000.0)
	get_current().cash += income
	message += " 能源经营收入%d。" % income

func _begin_event() -> bool:
	if event_catalog.is_empty():
		return false
	pending_event = event_catalog[rng.randi_range(0, event_catalog.size() - 1)].duplicate(true)
	phase = "EVENT_CHOICE"
	var event_title := str(pending_event.get("title", "事件"))
	if get_event_choices().is_empty():
		pending_event = {}
		phase = "ACTION"
		message = "%s没有可结算的合法选项；事件结束，不扣除现金、不改变卡牌或状态。" % event_title
		return true
	message = "%s：请选择处理方式。" % pending_event.title
	return true

func get_event_choices() -> Array:
	if phase != "EVENT_CHOICE" or pending_event.is_empty():
		return []
	var result: Array = []
	for choice in pending_event.choices:
		if int(get_current().cash) + _event_cash_delta(choice) < 0:
			continue
		result.append(choice.duplicate())
	return result

func _event_cash_delta(choice: Dictionary) -> int:
	var amount := int(choice.get("cash_delta", 0))
	var is_registered_npc_negative := str(pending_event.get("event_type", "")) == "NPC_ENCOUNTER" and bool(pending_event.get("negative_component", false)) and str(pending_event.get("npc_tag", "")) in ["BEGGAR", "DOG"]
	if is_registered_npc_negative and get_current().profile == "RR03":
		return 0
	return amount

func resolve_event_choice(choice_id: String) -> bool:
	if phase != "EVENT_CHOICE" or pending_event.is_empty():
		return false
	var selected_choice: Dictionary = {}
	for choice in get_event_choices():
		if str(choice.id) == choice_id:
			selected_choice = choice
			break
	if selected_choice.is_empty():
		return false
	var player := get_current()
	var cash_delta := _event_cash_delta(selected_choice)
	player.cash += cash_delta
	if selected_choice.has("attach_divine"):
		player.attached_divine = str(selected_choice.attach_divine)
		player.divine_turns = int(selected_choice.get("owner_turns", 0))
	var protection_note := " 佩丽卡的有序通行拦下了登记的路面NPC负面分量。" if cash_delta == 0 and int(selected_choice.get("cash_delta", 0)) < 0 else ""
	message = "%s 选择%s，资金变化%d%s%s。%s" % [player.name, selected_choice.label, cash_delta, " 并获得" + str(selected_choice.grant_card) if selected_choice.has("grant_card") else "", " 并获得随行状态" if selected_choice.has("attach_divine") else "", protection_note]
	pending_event = {}
	phase = "ACTION"
	if selected_choice.has("grant_card") and not _offer_card(current_player, str(selected_choice.grant_card), "事件奖励"):
		message += " 手牌已满，请决定替换旧牌或放弃新牌。"
	return true

func use_card(card_id: String) -> bool:
	if phase != "ACTION" or not get_current().hand.has(card_id):
		return false
	var player := get_current()
	match card_id:
		"shield": player.hand.erase(card_id); player.shield = true; message = "%s 获得下一次租金护盾。" % player.name
		"boost": player.hand.erase(card_id); player.rent_boost = true; message = "%s 的下一次收租提高50%%。" % player.name
		"crew":
			player.hand.erase(card_id)
			if not build_current_property(true):
				player.hand.append("crew")
				message = "施工卡需要站在可建设的己方地产。"
				return false
		"remote_die":
			player.hand.erase(card_id)
			pending_card_id = card_id
			phase = "REMOTE_DIE_CHOICE"
			message = "请选择下一次掷骰的点数。"
		"super_die":
			player.hand.erase(card_id)
			pending_card_id = card_id
			phase = "SUPER_DIE_CHOICE"
			message = "请选择下一次掷骰的点数（1–12）。"
		"roadblock":
			player.hand.erase(card_id)
			pending_card_id = card_id
			phase = "ROADBLOCK_TARGET"
			message = "请选择当前节点后6格内的路障位置。"
		"portal":
			player.hand.erase(card_id)
			pending_card_id = card_id
			phase = "PORTAL_TARGET"
			message = "请选择一个空闲功能节点布设随意门。"
		"pickup":
			if _pickup_targets().is_empty():
				message = "5格内没有可拾取手牌的合法对手。"
				return false
			player.hand.erase(card_id)
			pending_card_id = card_id
			phase = "PICKUP_TARGET"
			message = "请选择5格内的对手；预览只显示可抽数量。"
		"audit":
			if _audit_targets().is_empty():
				message = "没有可查账的合法对手。"
				return false
			player.hand.erase(card_id)
			pending_card_id = card_id
			phase = "AUDIT_TARGET"
			message = "请选择对手；显示转移额不包含存款与地产。"
		"equalize_pair":
			if _equalize_targets().is_empty():
				message = "5格内没有现金不同的活跃玩家，均贫卡未消耗。"
				return false
			player.hand.erase(card_id)
			pending_card_id = card_id
			phase = "EQUALIZE_TARGET"
			message = "请选择5格内一名玩家；预览仅平均双方现金。"
		"equalize_all":
			if not _can_equalize_all():
				message = "全体活跃玩家现金已相同或人数不足，均富卡未消耗。"
				return false
			player.hand.erase(card_id)
			_equalize_all_cash()
			message = "%s 使用均富卡，已按玩家顺序平均全体活跃玩家现金。" % player.name
		"machine_worker":
			if _machine_worker_targets().is_empty():
				message = "5格内没有可升级的己方已建地产，机器工人卡未消耗。"
				return false
			player.hand.erase(card_id)
			pending_card_id = card_id
			phase = "MACHINE_WORKER_TARGET"
			message = "请选择5格内一处己方已建地产，免费升级1级。"
		"remodel":
			if _remodel_targets().is_empty():
				message = "5格内没有可改建的大型地产，改建卡未消耗。"
				return false
			player.hand.erase(card_id)
			pending_card_id = card_id
			phase = "REMODEL_TARGET"
			message = "请选择5格内一处已建大型地产；改建不改变产权和等级。"
		"force_purchase":
			if _force_purchase_targets().is_empty():
				message = "5格内没有可按市价接管的对手地产，购地卡未消耗。"
				return false
			player.hand.erase(card_id)
			pending_card_id = card_id
			phase = "FORCE_PURCHASE_TARGET"
			message = "请选择5格内对手地产；将显示灰模市价并连同现有建筑接管。"
		"swap_houses":
			if _swap_own_targets().is_empty():
				message = "没有可与5格内对手普通地产交换建筑的己方目标，换屋卡未消耗。"
				return false
			player.hand.erase(card_id)
			pending_card_id = card_id
			phase = "SWAP_OWN_TARGET"
			message = "先选择己方已建普通地产；只交换建筑等级与租金，不交换土地。"
		"engineering_truck":
			if int(player.get("engineering_truck_steps", 0)) > 0:
				message = "下一次正常移动已经绑定工程车，工程车卡未消耗。"
				return false
			player.hand.erase(card_id)
			player.engineering_truck_steps = 6
			player.engineering_truck_hits = []
			message = "%s 部署工程车：下一次正常移动的前6步，会让相邻的2级以上普通房屋各降1级。" % player.name
		_:
			return false
	return true

func choose_remote_die(value: int) -> bool:
	if phase != "REMOTE_DIE_CHOICE" or pending_card_id != "remote_die" or value < 1 or value > 6:
		return false
	get_current().pending_die = value
	pending_card_id = ""
	phase = "ACTION"
	message = "%s 设定下一次掷骰为%d。" % [get_current().name, value]
	return true

func choose_super_die(value: int) -> bool:
	if phase != "SUPER_DIE_CHOICE" or pending_card_id != "super_die" or value < 1 or value > 12:
		return false
	get_current().pending_die = value
	pending_card_id = ""
	phase = "ACTION"
	message = "%s 设定下一次掷骰为%d。" % [get_current().name, value]
	return true

func get_roadblock_targets() -> Array:
	if phase != "ROADBLOCK_TARGET":
		return []
	return _open_roadblock_targets()

func _open_roadblock_targets() -> Array:
	var targets: Array = []
	for offset in range(1, 7):
		var target := (int(get_current().position) + offset) % board.size()
		if int(board[target].get("roadblock_owner", -1)) < 0:
			targets.append(target)
	return targets

func choose_roadblock_target(target: int) -> bool:
	if phase != "ROADBLOCK_TARGET" or pending_card_id != "roadblock" or target not in get_roadblock_targets():
		return false
	board[target].roadblock_owner = current_player
	pending_card_id = ""
	phase = "ACTION"
	message = "%s 在%02d放置路障。" % [get_current().name, target]
	return true

func get_portal_targets() -> Array:
	if phase != "PORTAL_TARGET":
		return []
	return _open_portal_targets()

func _open_portal_targets() -> Array:
	var targets: Array = []
	for slot in board:
		if str(slot.type) in ["CARD_SHOP", "BANK", "EVENT", "MYSTERY", "REWARD", "PENALTY", "TRANSIT"] and int(slot.get("portal_owner", -1)) < 0:
			targets.append(int(slot.index))
	return targets

func choose_portal_target(target: int) -> bool:
	if phase != "PORTAL_TARGET" or pending_card_id != "portal" or target not in get_portal_targets():
		return false
	var player := get_current()
	board[target].portal_owner = current_player
	pending_card_id = ""
	phase = "ACTION"
	message = "%s 在%02d %s布设随意门。" % [player.name, target, str(board[target].label)]
	if player.profile == "RR16":
		if player.hand.size() < MAX_HAND:
			player.hand.append("super_die")
			message += " 管理员的协议布设换得一张超级骰子。"
		else:
			message += " 管理员的协议布设已完成，但手牌已满，未获得超级骰子。"
	return true

func _pickup_targets() -> Array:
	var targets: Array = []
	for target_id in range(players.size()):
		var target: Dictionary = players[target_id]
		var distance: int = abs(int(target.position) - int(get_current().position))
		var near_distance: int = min(distance, board.size() - distance)
		var protected: bool = str(target.profile) == "RR03" and not str(target.get("attached_divine", "")).is_empty()
		if target_id != current_player and not target.bankrupt and near_distance <= 5 and not target.hand.is_empty() and not protected:
			targets.append(target_id)
	return targets

func get_pickup_targets() -> Array:
	return _pickup_targets() if phase == "PICKUP_TARGET" else []

func choose_pickup_target(target_id: int) -> bool:
	if phase != "PICKUP_TARGET" or pending_card_id != "pickup" or target_id not in get_pickup_targets():
		return false
	var target: Dictionary = players[target_id]
	var card_index := rng.randi_range(0, target.hand.size() - 1)
	var transferred_card: String = str(target.hand[card_index])
	target.hand.remove_at(card_index)
	get_current().hand.append(transferred_card)
	pending_card_id = ""
	phase = "ACTION"
	message = "%s 从%s取得1张随机卡。" % [get_current().name, target.name]
	return true

func _audit_targets() -> Array:
	var targets: Array = []
	for target_id in range(players.size()):
		var target: Dictionary = players[target_id]
		var protected: bool = str(target.profile) == "RR03" and not str(target.get("attached_divine", "")).is_empty()
		if target_id != current_player and not target.bankrupt and not protected and int(target.cash * 15 / 100) > 0:
			targets.append(target_id)
	return targets

func get_audit_targets() -> Array:
	return _audit_targets() if phase == "AUDIT_TARGET" else []

func choose_audit_target(target_id: int) -> bool:
	if phase != "AUDIT_TARGET" or pending_card_id != "audit" or target_id not in get_audit_targets():
		return false
	var target: Dictionary = players[target_id]
	var amount: int = int(target.cash * 15 / 100)
	target.cash -= amount
	get_current().cash += amount
	pending_card_id = ""
	phase = "ACTION"
	message = "%s 向%s查账，转移现金%d。" % [get_current().name, target.name, amount]
	return true

func _equalize_targets() -> Array:
	var targets: Array = []
	for target_id in range(players.size()):
		var target: Dictionary = players[target_id]
		var distance: int = abs(int(target.position) - int(get_current().position))
		var near_distance: int = min(distance, board.size() - distance)
		if target_id != current_player and not target.bankrupt and near_distance <= 5 and int(target.cash) != int(get_current().cash):
			targets.append(target_id)
	return targets

func get_equalize_targets() -> Array:
	return _equalize_targets() if phase == "EQUALIZE_TARGET" else []

func choose_equalize_target(target_id: int) -> bool:
	if phase != "EQUALIZE_TARGET" or pending_card_id != "equalize_pair" or target_id not in get_equalize_targets():
		return false
	var total: int = int(get_current().cash) + int(players[target_id].cash)
	var lower_id: int = min(current_player, target_id)
	var higher_id: int = max(current_player, target_id)
	players[lower_id].cash = int(total / 2) + (total % 2)
	players[higher_id].cash = int(total / 2)
	pending_card_id = ""
	phase = "ACTION"
	message = "%s 与%s平均现金，合计%d。" % [get_current().name, players[target_id].name, total]
	return true

func _active_cash_participant_ids() -> Array:
	var participant_ids: Array = []
	for player_id in range(players.size()):
		if not players[player_id].bankrupt:
			participant_ids.append(player_id)
	return participant_ids

func _can_equalize_all() -> bool:
	var participant_ids := _active_cash_participant_ids()
	if participant_ids.size() < 2:
		return false
	var first_cash: int = int(players[int(participant_ids[0])].cash)
	for player_id in participant_ids:
		if int(players[int(player_id)].cash) != first_cash:
			return true
	return false

func _equalize_all_cash() -> void:
	var participant_ids := _active_cash_participant_ids()
	var total := 0
	for player_id in participant_ids:
		total += int(players[int(player_id)].cash)
	var quotient: int = int(total / participant_ids.size())
	var remainder: int = total % participant_ids.size()
	for index in range(participant_ids.size()):
		var player_id: int = int(participant_ids[index])
		players[player_id].cash = quotient + (1 if index < remainder else 0)

func _property_anchor(property_id: String) -> int:
	for slot in board:
		if str(slot.get("property_id", "")) == property_id:
			return int(slot.index)
	return -1

func _force_purchase_quote(property: Dictionary) -> int:
	# 现有灰模只维护土地价和结构等级；此报价是项目可见参数，不是未证实的PS5市价公式。
	return int(property.price) + int(property.level) * 150

func _force_purchase_targets() -> Array:
	var targets: Array = []
	for property_id in properties:
		var property: Dictionary = properties[property_id]
		var owner_id := int(property.owner)
		var anchor := _property_anchor(str(property_id))
		if owner_id < 0 or owner_id == current_player or owner_id >= players.size() or players[owner_id].bankrupt or anchor < 0:
			continue
		var distance: int = abs(anchor - int(get_current().position))
		if min(distance, board.size() - distance) <= 5:
			targets.append(str(property_id))
	return targets

func get_force_purchase_targets() -> Array:
	return _force_purchase_targets() if phase == "FORCE_PURCHASE_TARGET" else []

func get_force_purchase_quote(property_id: String) -> int:
	return _force_purchase_quote(properties[property_id]) if properties.has(property_id) else -1

func choose_force_purchase_target(property_id: String) -> bool:
	if phase != "FORCE_PURCHASE_TARGET" or pending_card_id != "force_purchase" or property_id not in get_force_purchase_targets():
		return false
	var property: Dictionary = properties[property_id]
	var old_owner_id := int(property.owner)
	var quote := _force_purchase_quote(property)
	var buyer := get_current()
	if int(buyer.cash) < quote:
		buyer.hand.append(pending_card_id)
		pending_card_id = ""
		pending_force_purchase_property_id = ""
		phase = "ACTION"
		message = "购地卡需要市价%d；现金不足，卡牌未消耗。" % quote
		return false
	buyer.cash -= quote
	players[old_owner_id].cash += quote
	players[old_owner_id].property_ids.erase(property_id)
	buyer.property_ids.append(property_id)
	property.owner = current_player
	pending_card_id = ""
	pending_force_purchase_property_id = ""
	phase = "ACTION"
	message = "%s 按市价%d从%s接管%s，现有建筑类型与等级保留。" % [buyer.name, quote, players[old_owner_id].name, property_id]
	return true

func _is_near_current_property(property_id: String) -> bool:
	var anchor := _property_anchor(property_id)
	if anchor < 0:
		return false
	var distance: int = abs(anchor - int(get_current().position))
	return min(distance, board.size() - distance) <= 5

func _swap_other_targets_for(own_property_id: String) -> Array:
	var targets: Array = []
	if not properties.has(own_property_id):
		return targets
	var own_property: Dictionary = properties[own_property_id]
	if bool(own_property.large) or int(own_property.owner) != current_player or int(own_property.level) < 1 or not _is_near_current_property(own_property_id):
		return targets
	for property_id in properties:
		var other: Dictionary = properties[property_id]
		if bool(other.large) or int(other.owner) < 0 or int(other.owner) == current_player or int(other.owner) >= players.size() or players[int(other.owner)].bankrupt or int(other.level) < 1 or not _is_near_current_property(str(property_id)):
			continue
		if int(other.level) != int(own_property.level) or int(other.rent) != int(own_property.rent):
			targets.append(str(property_id))
	return targets

func _swap_own_targets() -> Array:
	var targets: Array = []
	for property_id in get_current().property_ids:
		if not _swap_other_targets_for(str(property_id)).is_empty():
			targets.append(str(property_id))
	return targets

func get_swap_own_targets() -> Array:
	return _swap_own_targets() if phase == "SWAP_OWN_TARGET" else []

func choose_swap_own_target(property_id: String) -> bool:
	if phase != "SWAP_OWN_TARGET" or pending_card_id != "swap_houses" or property_id not in get_swap_own_targets():
		return false
	pending_swap_own_property_id = property_id
	phase = "SWAP_OTHER_TARGET"
	message = "请选择对手的普通地产；双方土地归属不变。"
	return true

func get_swap_other_targets() -> Array:
	return _swap_other_targets_for(pending_swap_own_property_id) if phase == "SWAP_OTHER_TARGET" and pending_card_id == "swap_houses" else []

func choose_swap_other_target(property_id: String) -> bool:
	if phase != "SWAP_OTHER_TARGET" or pending_card_id != "swap_houses" or property_id not in get_swap_other_targets():
		return false
	var own_property: Dictionary = properties[pending_swap_own_property_id]
	var other_property: Dictionary = properties[property_id]
	var own_level := int(own_property.level)
	var own_rent := int(own_property.rent)
	own_property.level = int(other_property.level)
	own_property.rent = int(other_property.rent)
	other_property.level = own_level
	other_property.rent = own_rent
	pending_card_id = ""
	pending_swap_own_property_id = ""
	phase = "ACTION"
	message = "%s 交换了%s与%s的建筑等级；两块土地的归属不变。" % [get_current().name, own_property.id, other_property.id]
	return true

func _machine_worker_targets() -> Array:
	var targets: Array = []
	for property_id in get_current().property_ids:
		var property: Dictionary = properties[str(property_id)]
		var anchor := _property_anchor(str(property_id))
		if anchor < 0 or int(property.level) < 1 or int(property.level) >= 3:
			continue
		var distance: int = abs(anchor - int(get_current().position))
		var near_distance: int = min(distance, board.size() - distance)
		if near_distance <= 5:
			targets.append(str(property_id))
	return targets

func get_machine_worker_targets() -> Array:
	return _machine_worker_targets() if phase == "MACHINE_WORKER_TARGET" else []

func choose_machine_worker_target(property_id: String) -> bool:
	if phase != "MACHINE_WORKER_TARGET" or pending_card_id != "machine_worker" or property_id not in get_machine_worker_targets():
		return false
	var property: Dictionary = properties[property_id]
	if not _upgrade_property(property, true):
		return false
	pending_card_id = ""
	phase = "ACTION"
	message = "%s 的机器工人将%s免费升级到%d级。" % [get_current().name, property_id, property.level]
	return true

func _remodel_targets() -> Array:
	var targets: Array = []
	for property_id in properties:
		var property: Dictionary = properties[property_id]
		if not bool(property.large) or int(property.owner) < 0 or int(property.level) < 1 or str(property.large_type).is_empty():
			continue
		var anchor := _property_anchor(str(property_id))
		if anchor < 0:
			continue
		var distance: int = abs(anchor - int(get_current().position))
		if min(distance, board.size() - distance) <= 5:
			targets.append(str(property_id))
	return targets

func get_remodel_targets() -> Array:
	return _remodel_targets() if phase == "REMODEL_TARGET" else []

func choose_remodel_target(property_id: String) -> bool:
	if phase != "REMODEL_TARGET" or pending_card_id != "remodel" or property_id not in get_remodel_targets():
		return false
	pending_remodel_property_id = property_id
	phase = "REMODEL_TYPE"
	message = "请选择%s的改建类型；原等级%d会保留。" % [property_id, int(properties[property_id].level)]
	return true

func get_remodel_types() -> Array:
	if phase != "REMODEL_TYPE" or pending_card_id != "remodel" or not properties.has(pending_remodel_property_id):
		return []
	var current_type := str(properties[pending_remodel_property_id].large_type)
	var types: Array = []
	for candidate in ["研究站", "能源站", "旅宿站"]:
		if candidate != current_type:
			types.append(candidate)
	return types

func choose_remodel_type(target_type: String) -> bool:
	if target_type not in get_remodel_types():
		return false
	var property: Dictionary = properties[pending_remodel_property_id]
	var old_type := str(property.large_type)
	property.large_type = target_type
	property.research_job = {}
	property.rent = [90, 140, 200][int(property.level) - 1] if target_type == "旅宿站" else 0
	pending_remodel_property_id = ""
	pending_card_id = ""
	phase = "ACTION"
	message = "%s 将%s从%s改建为%s，保留%d级与原产权。" % [get_current().name, property.id, old_type, target_type, int(property.level)]
	return true

func cancel_card_target() -> bool:
	if phase not in ["REMOTE_DIE_CHOICE", "SUPER_DIE_CHOICE", "ROADBLOCK_TARGET", "PORTAL_TARGET", "PICKUP_TARGET", "AUDIT_TARGET", "EQUALIZE_TARGET", "MACHINE_WORKER_TARGET", "REMODEL_TARGET", "REMODEL_TYPE", "FORCE_PURCHASE_TARGET", "SWAP_OWN_TARGET", "SWAP_OTHER_TARGET"] or pending_card_id.is_empty():
		return false
	get_current().hand.append(pending_card_id)
	pending_card_id = ""
	pending_remodel_property_id = ""
	pending_force_purchase_property_id = ""
	pending_swap_own_property_id = ""
	phase = "ACTION"
	message = "已取消卡牌目标选择，卡牌未消耗。"
	return true

func _charge_rent(property: Dictionary) -> void:
	var payer := get_current()
	var owner: Dictionary = players[property.owner]
	var rent: int = int(property.rent)
	if owner.profile == "RR01":
		rent = int(rent * 1.2)
	if owner.rent_boost:
		rent = int(rent * 1.5)
		owner.rent_boost = false
	if payer.shield:
		payer.shield = false
		message = "%s 的护盾免除了%d租金。" % [payer.name, rent]
		_apply_hotel_stay(property, payer)
		return
	if rent >= 500 and payer.hand.has("free"):
		pending_rent = {"property_id": str(property.id), "payer_id": current_player, "owner_id": int(property.owner), "rent": rent}
		phase = "RENT_REACTION"
		message = "%s 需支付租金%d，可使用免费卡。" % [payer.name, rent]
		return
	if int(payer.cash) < rent:
		_declare_bankruptcy(current_player, int(property.owner), "%s 无法向%s支付租金%d。" % [payer.name, owner.name, rent])
		return
	payer.cash -= rent
	owner.cash += rent
	message = "%s 向%s支付租金%d。" % [payer.name, owner.name, rent]
	_apply_hotel_stay(property, payer)

func resolve_rent_reaction(use_free: bool) -> bool:
	if phase != "RENT_REACTION" or pending_rent.is_empty(): return false
	var payer: Dictionary = players[int(pending_rent.payer_id)]
	var owner: Dictionary = players[int(pending_rent.owner_id)]
	var rent := int(pending_rent.rent)
	var property: Dictionary = properties[str(pending_rent.property_id)]
	if use_free and payer.hand.has("free"):
		payer.hand.erase("free")
		message = "%s 使用免费卡，免除租金%d。" % [payer.name, rent]
		if payer.profile == "RR16" and payer.hand.size() < MAX_HAND:
			payer.hand.append("remote_die")
			message += " 管理员获得遥控骰子。"
	else:
		if int(payer.cash) < rent:
			_declare_bankruptcy(int(pending_rent.payer_id), int(pending_rent.owner_id), "%s 无法支付租金%d。" % [payer.name, rent])
		else:
			payer.cash -= rent; owner.cash += rent
			message = "%s 支付租金%d。" % [payer.name, rent]
	pending_rent = {}
	if not game_over and not payer.bankrupt:
		_apply_hotel_stay(property, payer)
		phase = "ACTION"
	return true

func _apply_hotel_stay(property: Dictionary, payer: Dictionary) -> void:
	if not game_over and property.large and property.large_type == "旅宿站":
		if bool(payer.get("protected_move", false)):
			message += " 行程休整保护阻止了本次旅宿站控制。"
		else:
			payer.hotel_skip = 1
			message += " 接下来1次本人移动机会将行程休整。"

func _declare_bankruptcy(player_id: int, creditor_id: int = -1, reason: String = "") -> void:
	if player_id < 0 or player_id >= players.size():
		return
	var player: Dictionary = players[player_id]
	if bool(player.bankrupt):
		return
	var transferred: int = max(0, int(player.cash)) + max(0, int(player.bank))
	var creditor_name := "系统回收"
	if creditor_id >= 0 and creditor_id < players.size() and creditor_id != player_id:
		players[creditor_id].cash += transferred
		creditor_name = str(players[creditor_id].name)
	player.cash = 0
	player.bank = 0
	player.hand.clear()
	for property_id in player.property_ids.duplicate():
		if properties.has(property_id) and int(properties[property_id].owner) == player_id:
			properties[property_id].owner = -1
			properties[property_id].research_job = {}
	player.property_ids.clear()
	player.bankrupt = true
	pending_rent = {}
	if int(pending_incoming_card.get("recipient_id", -1)) == player_id:
		pending_incoming_card = {}
	message = "%s %s 破产；剩余资金%d%s，名下地产保留类型与等级并恢复无主状态。" % [reason, player.name, transferred, "转给" + creditor_name if creditor_id >= 0 else "由" + creditor_name]
	_check_terminal()
	if player_id == current_player and not game_over:
		phase = "ACTION"

func end_turn() -> bool:
	if game_over or phase in ["ROLL", "ROUTE_CHOICE", "PROPERTY_DECISION", "LARGE_CHOICE", "SERVICE", "EVENT_CHOICE", "RESEARCH_MANAGE", "RESEARCH_CHOICE", "RESEARCH_REPLACE_CARD", "CARD_REPLACE", "PICKUP_TARGET", "AUDIT_TARGET", "EQUALIZE_TARGET", "MACHINE_WORKER_TARGET", "REMODEL_TARGET", "REMODEL_TYPE", "FORCE_PURCHASE_TARGET", "SWAP_OWN_TARGET", "SWAP_OTHER_TARGET", "RENT_REACTION"]:
		return false
	var prior := current_player
	for _attempt in range(players.size()):
		current_player = (current_player + 1) % players.size()
		if current_player == 0:
			round += 1
		if not players[current_player].bankrupt:
			break
	if prior == current_player:
		_check_terminal()
		return false
	if round > max_rounds:
		_finish_by_score()
		return true
	phase = "ROLL"
	pending_property_id = ""
	players[current_player].landing_build_lock = ""
	var message_before_research := message
	_advance_research_for(current_player)
	_advance_divine_for(current_player)
	var turn_message := "第%d轮：轮到%s掷骰。" % [round, get_current().name]
	message = turn_message if message == message_before_research else turn_message + " " + message
	return true

func _advance_divine_for(player_id: int) -> void:
	var player: Dictionary = players[player_id]
	if str(player.get("attached_divine", "")).is_empty():
		return
	player.divine_turns = max(0, int(player.get("divine_turns", 0)) - 1)
	if player.divine_turns == 0:
		player.attached_divine = ""
		message += " 随行状态已结束。"

func run_ai_until_human() -> void:
	var guard := 0
	while not game_over and not get_current().human and guard < 80:
		guard += 1
		if phase == "ROLL":
			roll_for_current()
		elif phase == "ROUTE_CHOICE":
			var options := get_route_options()
			if options.is_empty():
				message = "路线数据无效，电脑回合停止。"
				break
			choose_route(int(options[rng.randi_range(0, options.size() - 1)]))
		elif phase == "PROPERTY_DECISION":
			var property: Dictionary = properties[pending_property_id]
			if get_current().cash >= property.price + 700: buy_pending_property()
			else: skip_pending_property()
		elif phase == "LARGE_CHOICE":
			choose_large_type(["研究站", "能源站", "旅宿站"][rng.randi_range(0, 2)])
		elif phase == "SERVICE":
			var kind: String = board[get_current().position].type
			if kind == "CARD_SHOP":
				if get_current().cash >= 300 and get_current().hand.size() < MAX_HAND:
					resolve_service("BUY_CARD")
				else:
					resolve_service("LEAVE_CARD_SHOP")
			elif kind == "BANK": resolve_service("DEPOSIT" if get_current().cash >= 1500 else "WITHDRAW")
			elif kind in ["EVENT", "MYSTERY"]: resolve_service("RESOLVE_EVENT")
			elif kind == "TRANSIT": resolve_service("TRANSIT")
			else: phase = "ACTION"
		elif phase == "EVENT_CHOICE":
			var choices := get_event_choices()
			if choices.is_empty():
				message = "没有可结算的事件选项，电脑回合停止。"
				break
			resolve_event_choice(str(choices[0].id))
		elif phase == "REMOTE_DIE_CHOICE":
			choose_remote_die(6)
		elif phase == "SUPER_DIE_CHOICE":
			choose_super_die(12)
		elif phase == "ROADBLOCK_TARGET":
			var roadblock_targets := get_roadblock_targets()
			if roadblock_targets.is_empty():
				cancel_card_target()
			else:
				choose_roadblock_target(int(roadblock_targets[0]))
		elif phase == "PORTAL_TARGET":
			var portal_targets := get_portal_targets()
			if portal_targets.is_empty():
				cancel_card_target()
			else:
				choose_portal_target(int(portal_targets[0]))
		elif phase == "PICKUP_TARGET":
			var pickup_targets := get_pickup_targets()
			if pickup_targets.is_empty():
				cancel_card_target()
			else:
				choose_pickup_target(int(pickup_targets[0]))
		elif phase == "AUDIT_TARGET":
			var audit_targets := get_audit_targets()
			if audit_targets.is_empty():
				cancel_card_target()
			else:
				choose_audit_target(int(audit_targets[0]))
		elif phase == "EQUALIZE_TARGET":
			var equalize_targets := get_equalize_targets()
			if equalize_targets.is_empty():
				cancel_card_target()
			else:
				choose_equalize_target(int(equalize_targets[0]))
		elif phase == "MACHINE_WORKER_TARGET":
			var worker_targets := get_machine_worker_targets()
			if worker_targets.is_empty():
				cancel_card_target()
			else:
				choose_machine_worker_target(str(worker_targets[0]))
		elif phase == "REMODEL_TARGET":
			var remodel_targets := get_remodel_targets()
			if remodel_targets.is_empty():
				cancel_card_target()
			else:
				choose_remodel_target(str(remodel_targets[0]))
		elif phase == "REMODEL_TYPE":
			var remodel_types := get_remodel_types()
			if remodel_types.is_empty():
				cancel_card_target()
			else:
				choose_remodel_type(str(remodel_types[0]))
		elif phase == "FORCE_PURCHASE_TARGET":
			var purchase_targets := get_force_purchase_targets()
			if purchase_targets.is_empty() or get_current().cash < get_force_purchase_quote(str(purchase_targets[0])):
				cancel_card_target()
			else:
				choose_force_purchase_target(str(purchase_targets[0]))
		elif phase == "SWAP_OWN_TARGET":
			var swap_own_targets := get_swap_own_targets()
			if swap_own_targets.is_empty():
				cancel_card_target()
			else:
				choose_swap_own_target(str(swap_own_targets[0]))
		elif phase == "SWAP_OTHER_TARGET":
			var swap_other_targets := get_swap_other_targets()
			if swap_other_targets.is_empty():
				cancel_card_target()
			else:
				choose_swap_other_target(str(swap_other_targets[0]))
		elif phase == "RENT_REACTION":
			resolve_rent_reaction(get_current().hand.has("free"))
		elif phase == "CARD_REPLACE":
			resolve_incoming_card(str(get_current().hand[0]) if not get_current().hand.is_empty() else "")
		elif phase == "ACTION":
			var slot: Dictionary = board[get_current().position]
			var own_property := slot.has("property_id") and int(properties[slot.property_id].owner) == current_player
			if own_property and get_current().hand.has("crew") and int(properties[slot.property_id].level) < 3:
				use_card("crew")
			elif get_current().hand.has("engineering_truck") and int(get_current().get("engineering_truck_steps", 0)) == 0:
				use_card("engineering_truck")
			elif get_current().hand.has("roadblock") and not _open_roadblock_targets().is_empty():
				use_card("roadblock")
			elif get_current().hand.has("portal") and not _open_portal_targets().is_empty():
				use_card("portal")
			elif get_current().hand.has("pickup") and not _pickup_targets().is_empty():
				use_card("pickup")
			elif get_current().hand.has("audit") and not _audit_targets().is_empty():
				use_card("audit")
			elif get_current().hand.has("equalize_pair") and not _equalize_targets().is_empty():
				use_card("equalize_pair")
			elif get_current().hand.has("remodel") and not _remodel_targets().is_empty():
				use_card("remodel")
			elif get_current().hand.has("force_purchase") and not _force_purchase_targets().is_empty() and get_current().cash >= get_force_purchase_quote(str(_force_purchase_targets()[0])):
				use_card("force_purchase")
			elif get_current().hand.has("swap_houses") and not _swap_own_targets().is_empty():
				use_card("swap_houses")
			elif get_current().hand.has("equalize_all") and _can_equalize_all():
				use_card("equalize_all")
			elif get_current().hand.has("machine_worker") and not _machine_worker_targets().is_empty():
				use_card("machine_worker")
			elif get_current().hand.has("super_die"):
				use_card("super_die")
			elif get_current().hand.has("remote_die"):
				use_card("remote_die")
			elif get_current().hand.has("boost"):
				use_card("boost")
			elif get_current().hand.has("shield") and int(get_current().cash) < 1000:
				use_card("shield")
			elif own_property and str(get_current().get("landing_build_lock", "")) != str(slot.property_id) and int(properties[slot.property_id].level) < 3 and get_current().cash >= 1500:
				build_current_property()
			else:
				end_turn()
		else:
			break
	if guard >= 80:
		message = "AI安全守卫触发，当前回合停止。"

func _check_terminal() -> void:
	var active := []
	for i in range(players.size()):
		if not players[i].bankrupt: active.append(i)
	if active.size() <= 1:
		winner_id = active[0] if active.size() == 1 else -1
		game_over = true
		message = "%s" % ("%s 获胜。" % players[winner_id].name if winner_id >= 0 else "所有玩家破产，比赛结束。")

func _finish_by_score() -> void:
	var best := -1
	var best_score := -999999
	for i in range(players.size()):
		var score := score_for(i)
		if score > best_score:
			best_score = score; best = i
	winner_id = best
	game_over = true
	message = "达到%d轮，%s 以总资产%d获胜。" % [max_rounds, players[best].name, best_score]

func score_for(player_id: int) -> int:
	var player: Dictionary = players[player_id]
	var value: int = player.cash + player.bank
	for property_id in player.property_ids:
		value += int(properties[property_id].price * 0.8) + properties[property_id].level * 150
	return value

func snapshot() -> Dictionary:
	return {"seed": seed_value, "rng_state": rng.state, "board": board, "properties": properties, "players": players, "current_player": current_player, "round": round, "phase": phase, "last_roll": last_roll, "remaining_steps": remaining_steps, "message": message, "pending_property_id": pending_property_id, "pending_card_id": pending_card_id, "pending_research_property_id": pending_research_property_id, "pending_remodel_property_id": pending_remodel_property_id, "pending_force_purchase_property_id": pending_force_purchase_property_id, "pending_swap_own_property_id": pending_swap_own_property_id, "pending_event": pending_event, "pending_rent": pending_rent, "pending_incoming_card": pending_incoming_card, "game_over": game_over, "winner_id": winner_id}

func save_to_path(path: String) -> bool:
	if path.is_empty():
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(snapshot()))
	return file.get_error() == OK

func load_from_path(path: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return restore(parsed) if parsed is Dictionary else false

func _is_whole_save_number(value: Variant) -> bool:
	return value is int or (value is float and float(value) == floor(float(value)))

func _is_valid_save_index(value: Variant, upper_bound: int) -> bool:
	return _is_whole_save_number(value) and int(value) >= 0 and int(value) < upper_bound

func restore(data: Dictionary) -> bool:
	for key in ["board", "properties", "players", "current_player", "round", "phase", "game_over", "winner_id"]:
		if not data.has(key): return false
	if not data.board is Array or not data.players is Array or not data.properties is Dictionary:
		return false
	if data.players.is_empty() or not _is_valid_save_index(data.current_player, data.players.size()):
		return false
	if not _is_whole_save_number(data.round) or int(data.round) < 0:
		return false
	if not data.phase is String or str(data.phase) not in VALID_SAVE_PHASES:
		return false
	if not data.game_over is bool or not _is_whole_save_number(data.winner_id):
		return false
	var restored_phase := str(data.phase)
	var restored_winner_id := int(data.winner_id)
	if restored_winner_id < -1 or restored_winner_id >= data.players.size():
		return false
	if (not bool(data.game_over) and restored_winner_id != -1) or (restored_winner_id >= 0 and not bool(data.game_over)):
		return false
	var restored_board: Array[Dictionary] = []
	for slot in data.board:
		if not slot is Dictionary:
			return false
		var restored_slot: Dictionary = slot.duplicate(true)
		var raw_branches = restored_slot.get("branches", [])
		if not raw_branches is Array:
			return false
		var normalized_branches: Array[int] = []
		for branch in raw_branches:
			if not (branch is int or branch is float):
				return false
			if not _is_valid_save_index(branch, data.board.size()):
				return false
			normalized_branches.append(int(branch))
		restored_slot.branches = normalized_branches
		restored_board.append(restored_slot)
	var restored_properties: Dictionary = {}
	for raw_property_id in data.properties:
		if not raw_property_id is String or str(raw_property_id).is_empty():
			return false
		var restored_property_raw = data.properties[raw_property_id]
		if not restored_property_raw is Dictionary:
			return false
		var restored_property: Dictionary = restored_property_raw.duplicate(true)
		if str(restored_property.get("id", "")) != str(raw_property_id):
			return false
		var owner_value = restored_property.get("owner", null)
		if not _is_whole_save_number(owner_value) or int(owner_value) < -1 or int(owner_value) >= data.players.size():
			return false
		restored_properties[str(raw_property_id)] = restored_property
	for restored_slot in restored_board:
		if restored_slot.has("property_id"):
			var slot_property_id = restored_slot.get("property_id")
			if not slot_property_id is String or not restored_properties.has(str(slot_property_id)):
				return false
	var restored_players: Array[Dictionary] = []
	var listed_property_owner: Dictionary = {}
	for player_id in range(data.players.size()):
		var player = data.players[player_id]
		if not player is Dictionary:
			return false
		var restored_player: Dictionary = player.duplicate(true)
		if not restored_player.get("property_ids", null) is Array or not restored_player.get("hand", null) is Array:
			return false
		if not _is_valid_save_index(restored_player.get("position", null), restored_board.size()):
			return false
		if not restored_player.get("bankrupt", null) is bool:
			return false
		for raw_property_id in restored_player.property_ids:
			if not raw_property_id is String:
				return false
			var property_id := str(raw_property_id)
			if not restored_properties.has(property_id) or listed_property_owner.has(property_id):
				return false
			if int(restored_properties[property_id].get("owner", -1)) != player_id:
				return false
			listed_property_owner[property_id] = player_id
		restored_players.append(restored_player)
	for property_id in restored_properties:
		var property_owner := int(restored_properties[property_id].get("owner", -1))
		if property_owner >= 0 and (not listed_property_owner.has(property_id) or int(listed_property_owner[property_id]) != property_owner):
			return false
		if property_owner < 0 and listed_property_owner.has(property_id):
			return false
	for key in ["pending_property_id", "pending_card_id", "pending_research_property_id", "pending_remodel_property_id", "pending_force_purchase_property_id", "pending_swap_own_property_id"]:
		if data.has(key) and not data.get(key) is String:
			return false
	for key in ["pending_event", "pending_rent", "pending_incoming_card"]:
		if data.has(key) and not data.get(key) is Dictionary:
			return false
	var restored_pending_property_id := str(data.get("pending_property_id", ""))
	var restored_pending_card_id := str(data.get("pending_card_id", ""))
	var restored_pending_research_property_id := str(data.get("pending_research_property_id", ""))
	var restored_pending_remodel_property_id := str(data.get("pending_remodel_property_id", ""))
	var restored_pending_force_purchase_property_id := str(data.get("pending_force_purchase_property_id", ""))
	var restored_pending_swap_own_property_id := str(data.get("pending_swap_own_property_id", ""))
	var restored_pending_event: Dictionary = data.get("pending_event", {}).duplicate(true)
	var restored_pending_rent: Dictionary = data.get("pending_rent", {}).duplicate(true)
	var restored_pending_incoming_card: Dictionary = data.get("pending_incoming_card", {}).duplicate(true)
	if restored_phase in ["PROPERTY_DECISION", "LARGE_CHOICE"] and not restored_properties.has(restored_pending_property_id):
		return false
	if restored_phase in ["RESEARCH_CHOICE", "RESEARCH_REPLACE_CARD"] and not restored_properties.has(restored_pending_research_property_id):
		return false
	if restored_phase in SAVE_TARGET_PHASE_CARDS and restored_pending_card_id != str(SAVE_TARGET_PHASE_CARDS[restored_phase]):
		return false
	if restored_phase == "REMODEL_TYPE" and not restored_properties.has(restored_pending_remodel_property_id):
		return false
	if restored_phase == "SWAP_OTHER_TARGET" and not restored_properties.has(restored_pending_swap_own_property_id):
		return false
	if restored_phase == "EVENT_CHOICE" and restored_pending_event.is_empty():
		return false
	if restored_phase == "CARD_REPLACE":
		if restored_pending_incoming_card.is_empty() or not _is_valid_save_index(restored_pending_incoming_card.get("recipient_id", null), restored_players.size()) or int(restored_pending_incoming_card.get("recipient_id", -1)) != int(data.current_player) or not restored_pending_incoming_card.get("card_id", null) is String:
			return false
	if restored_phase == "RENT_REACTION":
		if not restored_pending_rent.has_all(["property_id", "payer_id", "owner_id", "rent"]):
			return false
		if not restored_pending_rent.get("property_id") is String or not restored_properties.has(str(restored_pending_rent.get("property_id", ""))):
			return false
		if not _is_valid_save_index(restored_pending_rent.get("payer_id", null), restored_players.size()) or not _is_valid_save_index(restored_pending_rent.get("owner_id", null), restored_players.size()):
			return false
		if int(restored_pending_rent.get("payer_id", -1)) == int(restored_pending_rent.get("owner_id", -1)) or int(restored_pending_rent.get("payer_id", -1)) != int(data.current_player):
			return false
		if int(restored_properties[str(restored_pending_rent.get("property_id", ""))].get("owner", -1)) != int(restored_pending_rent.get("owner_id", -1)) or not _is_whole_save_number(restored_pending_rent.get("rent", null)) or int(restored_pending_rent.get("rent", 0)) < 0:
			return false
	elif not restored_pending_rent.is_empty():
		return false
	board = restored_board
	properties = restored_properties
	players = restored_players
	current_player = int(data.current_player)
	round = int(data.round)
	phase = restored_phase
	last_roll = int(data.get("last_roll", 0))
	remaining_steps = int(data.get("remaining_steps", 0))
	message = str(data.get("message", "已恢复存档。"))
	pending_property_id = restored_pending_property_id
	pending_card_id = restored_pending_card_id
	pending_research_property_id = restored_pending_research_property_id
	pending_remodel_property_id = restored_pending_remodel_property_id
	pending_force_purchase_property_id = restored_pending_force_purchase_property_id
	pending_swap_own_property_id = restored_pending_swap_own_property_id
	pending_event = restored_pending_event
	pending_rent = restored_pending_rent
	pending_incoming_card = restored_pending_incoming_card
	game_over = bool(data.game_over)
	winner_id = restored_winner_id
	seed_value = int(data.get("seed", seed_value))
	rng.state = int(data.get("rng_state", rng.state))
	return true
