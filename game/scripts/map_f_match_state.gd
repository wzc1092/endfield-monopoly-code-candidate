class_name MapFMatchState
extends RefCounted

## First playable-chain state for Map F.  It owns turn order and the movement
## transaction only.  Landing services, property purchase/rent/building effects,
## cards, scoring, persistence, UI and AI intentionally remain outside it.

const PHASE_TURN_START := "TURN_START_CARD_WINDOW"
const PHASE_ROLL := "ROLL_DIE"
const PHASE_ROUTE := "WAIT_ROUTE_CHOICE"
const PHASE_LANDING := "RESOLVE_FINAL_LANDING"
const PHASE_END := "END_TURN"
const PHASE_FINISHED := "MATCH_FINISHED"
const SAVE_SCHEMA := "map-f-match-save/4"
const ECONOMY_VERSION := "map-f-economy/large5-v1"
const PRE_ECONOMY_SAVE_SCHEMA := "map-f-match-save/3"
const LEGACY_SAVE_SCHEMA := "map-f-match-save/1"
const PREVIOUS_SAVE_SCHEMA := "map-f-match-save/2"
# 首局只在玩家已经处理完回合开始卡、正要掷骰，或落点全部处理完、
# 正要结束回合时保存。岔路／落点选择会携带一次性候选，不能作为稳定存档点。
const SAVEABLE_PHASES := [PHASE_ROLL, PHASE_END]
const PropertyResolver = preload("res://scripts/map_f_property_resolution.gd")
const LargePropertyResolver = preload("res://scripts/map_f_large_property_resolution.gd")
const LargeBuildingEffects = preload("res://scripts/map_f_large_building_effects.gd")
const BankService = preload("res://scripts/map_f_bank_service.gd")
const Mental = preload("res://scripts/map_f_mental_state.gd")
const EstateCards = preload("res://scripts/map_f_estate_cards.gd")
const UtilityCards = preload("res://scripts/map_f_utility_cards.gd")
const ControlCards = preload("res://scripts/map_f_control_cards.gd")
const CardSupply = preload("res://scripts/map_f_card_supply.gd")
const CardShop = preload("res://scripts/map_f_card_shop.gd")
const MagicEventService = preload("res://scripts/map_f_magic_event_service.gd")
const CardInventory = preload("res://scripts/map_f_card_inventory.gd")
const LocalAI = preload("res://scripts/map_f_local_ai.gd")
const RentBankruptcy = preload("res://scripts/map_f_rent_bankruptcy_transaction.gd")
const LayoutVersionContract = preload("res://scripts/map_f_layout_version_contract.gd")
const TeamRules = preload("res://scripts/map_f_team_rules.gd")
const DivineAdapter = preload("res://scripts/map_f_divine_match_adapter.gd")
const DivineProperty = preload("res://scripts/map_f_divine_property_effects.gd")
const DEFAULT_SEAT_COLORS := ["f3bd60", "65bfdc", "c394dc", "84c2a6"]

var _graph
var _rules
var _movement
var _property_resolver
var _large_property_resolver
var _large_building_effects
var _bank_service
var _card_shop
var _magic_event_service
var _card_inventory
var _local_ai
var _layout_contract
var _divine
var _state: Dictionary = {}
var _turn_income_results: Array[Dictionary] = []
var _turn_income_seq := 0
var _day_close_results: Array[Dictionary] = []
var _day_close_seq := 0
var _last_error := ""

func _init(graph, rules) -> void:
	_graph = graph
	_rules = rules
	_property_resolver = PropertyResolver.new(rules)
	_large_property_resolver = LargePropertyResolver.new(rules)
	_large_building_effects = LargeBuildingEffects.new(rules)
	_bank_service = BankService.new(rules)
	_card_shop = CardShop.new(rules)
	_magic_event_service = MagicEventService.new(rules)
	_card_inventory = CardInventory.new(rules)
	_local_ai = LocalAI.new()
	_layout_contract = LayoutVersionContract.new(graph)

func get_last_error() -> String:
	return _last_error

func snapshot() -> Dictionary:
	return _state.duplicate(true)

func create_save(after_card_window := false) -> Dictionary:
	if _state.is_empty(): return {}
	var phase := str(_state.get("phase", ""))
	var may_close_window: bool = after_card_window and phase == PHASE_TURN_START and get_pending_card_grant().is_empty() and get_pending_card_action().is_empty()
	var mental_checkpoint: bool = phase == PHASE_LANDING and get_player_mental_status(int(_state["current_player_index"]))["auto_route"] and _movement != null
	if phase not in SAVEABLE_PHASES and not may_close_window and not mental_checkpoint: return {}
	var saved_state: Dictionary = _state.duplicate(true)
	# A save-and-exit projection closes the card window in the payload only.
	# A failed write or cancelled exit must not advance the live match.
	if may_close_window: saved_state["phase"] = PHASE_ROLL
	if _layout_contract == null or not _layout_contract.is_valid():
		_last_error = "MAP_F_MATCH_SAVE_LAYOUT_CONTRACT_INVALID"
		return {}
	var layout: Dictionary = _layout_contract.get_descriptor()
	return {"schema":SAVE_SCHEMA, "map_baseline_id":str(_graph.get_summary().get("baseline_id", "")), "map_layout_contract_id":str(layout["contract_id"]), "map_layout_version":str(layout["layout_version"]), "state":saved_state, "movement_checkpoint":_movement.create_checkpoint() if mental_checkpoint else {}}

func restore_save(raw: Variant) -> bool:
	if not raw is Dictionary: return _reject("MAP_F_MATCH_SAVE_NOT_DICTIONARY")
	var save: Dictionary = raw
	var schema := str(save.get("schema", "")); var is_legacy := schema in [LEGACY_SAVE_SCHEMA, PREVIOUS_SAVE_SCHEMA]
	if schema not in [SAVE_SCHEMA, LEGACY_SAVE_SCHEMA, PREVIOUS_SAVE_SCHEMA, PRE_ECONOMY_SAVE_SCHEMA] or str(save.get("map_baseline_id", "")) != str(_graph.get_summary().get("baseline_id", "")): return _reject("MAP_F_MATCH_SAVE_SCHEMA_OR_BASELINE_INVALID")
	if _layout_contract == null or not _layout_contract.is_valid(): return _reject("MAP_F_MATCH_SAVE_LAYOUT_CONTRACT_INVALID")
	var layout: Dictionary = _layout_contract.get_descriptor()
	var has_layout_version := save.has("map_layout_version")
	var save_layout_version := str(save.get("map_layout_version", ""))
	if has_layout_version and (not save.get("map_layout_version", null) is String or save_layout_version not in [str(layout["layout_version"]), LayoutVersionContract.LEGACY_LAYOUT_VERSION]): return _reject("MAP_F_MATCH_SAVE_LAYOUT_VERSION_INVALID")
	if has_layout_version and save_layout_version == str(layout["layout_version"]) and str(save.get("map_layout_contract_id", "")) != str(layout["contract_id"]): return _reject("MAP_F_MATCH_SAVE_LAYOUT_CONTRACT_ID_INVALID")
	if not has_layout_version and save.has("map_layout_contract_id"): return _reject("MAP_F_MATCH_SAVE_LAYOUT_CONTRACT_ID_INVALID")
	var candidate_value: Variant = save.get("state", null)
	if not candidate_value is Dictionary: return _reject("MAP_F_MATCH_SAVE_STATE_INVALID")
	var candidate: Dictionary = Dictionary(candidate_value).duplicate(true)
	# Runtime rule services intentionally require integer money/counters. JSON
	# reads whole numbers as floats, so restore their type at this single boundary.
	# Never truncate fractional values or coerce strings from a malformed save.
	if not _saved_numbers_are_integral(candidate): return _reject("MAP_F_MATCH_SAVE_NUMERIC_VALUE_INVALID")
	candidate = _normalize_saved_numbers(candidate)
	if candidate.has("economy_version") and candidate["economy_version"] != ECONOMY_VERSION: return _reject("MAP_F_MATCH_SAVE_ECONOMY_VERSION_INVALID")
	if schema == SAVE_SCHEMA and not candidate.has("economy_version"): return _reject("MAP_F_MATCH_SAVE_ECONOMY_VERSION_MISSING")
	# Old economics did not allow high-level structures. Validate before migration.
	if not _valid_property_economy(candidate,3 if schema != SAVE_SCHEMA else int(_rules.get_rules()["large_property"]["max_level"])): return _reject("MAP_F_MATCH_SAVE_PROPERTY_ECONOMY_INVALID")
	candidate["economy_version"] = ECONOMY_VERSION
	# Old saves have neither field. Partial/new malformed assignments fail closed.
	if not candidate.has("match_mode") and not candidate.has("team_ids"):
		candidate["match_mode"] = "FFA"; candidate["team_ids"] = []
	if not TeamRules.valid_assignment(candidate.get("match_mode"), candidate.get("team_ids")): return _reject("MAP_F_MATCH_SAVE_TEAM_INVALID")
	var property_result: Dictionary = _layout_contract.validate_current_properties(candidate.get("properties", null)) if has_layout_version and save_layout_version == str(layout["layout_version"]) else _layout_contract.migrate_legacy_properties(candidate.get("properties", null))
	if not bool(property_result.get("valid", false)): return _reject(str(property_result.get("error", "MAP_F_MATCH_SAVE_PROPERTY_MIGRATION_INVALID")))
	candidate["properties"] = Dictionary(property_result["properties"]).duplicate(true)
	_ensure_player_seat_colors(candidate)
	# v1 存档没有局后摘要；它只影响已结束对局，而结束局本来不能保存。
	if schema == LEGACY_SAVE_SCHEMA and not candidate.has("result_summary"): candidate["result_summary"] = {}
	# v1/v2 stable saves predate persisted human die draws. Their past sequence was
	# never recorded, so resume the new sequence at index zero instead of guessing.
	if is_legacy and not candidate.has("random_roll_index"): candidate["random_roll_index"] = 0
	if not _valid_restored_state(candidate): return _reject("MAP_F_MATCH_SAVE_STATE_INVALID")
	if candidate["phase"] != PHASE_LANDING and not Dictionary(save.get("movement_checkpoint", {})).is_empty(): return _reject("MAP_F_MATCH_SAVE_UNEXPECTED_MOVEMENT_CHECKPOINT")
	var divine_candidate = DivineAdapter.new()
	if not divine_candidate.prepare(_graph,candidate)["ok"]: return _reject("MAP_F_MATCH_SAVE_DIVINE_IDENTITY_INVALID")
	var permits_mental_migration: bool = not candidate.has("card_supply") or (candidate["card_supply"] is Dictionary and candidate["card_supply"].get("enabled") in [CardSupply.PREVIOUS_ENABLED,CardSupply.CONTROLS_ENABLED,CardSupply.UTILITY_ENABLED,CardSupply.ESTATE_ENABLED])
	var permits_estate_migration: bool = not candidate.has("card_supply") or (candidate["card_supply"] is Dictionary and candidate["card_supply"].get("enabled") in [CardSupply.PREVIOUS_ENABLED,CardSupply.CONTROLS_ENABLED,CardSupply.UTILITY_ENABLED])
	var permits_utility_migration: bool = not candidate.has("card_supply") or (candidate["card_supply"] is Dictionary and candidate["card_supply"].get("enabled") in [CardSupply.PREVIOUS_ENABLED,CardSupply.CONTROLS_ENABLED])
	var divine_fields := 0
	for key in ["divine_state","divine_schedule","divine_events"]:
		if candidate.has(key): divine_fields += 1
	if divine_fields == 0:
		if not permits_utility_migration: return _reject("MAP_F_MATCH_SAVE_DIVINE_FIELDS_MISSING")
		if not divine_candidate.initialize(candidate,true): return _reject("MAP_F_MATCH_SAVE_DIVINE_MIGRATION_INVALID")
	elif divine_fields != 3: return _reject("MAP_F_MATCH_SAVE_DIVINE_FIELDS_INVALID")
	divine_candidate.migrate_effect_runtime(candidate)
	var permits_control_migration: bool = not candidate.has("card_supply") or (candidate["card_supply"] is Dictionary and candidate["card_supply"].get("enabled") == CardSupply.PREVIOUS_ENABLED)
	if not candidate.has("card_supply"):
		for p in candidate["players"]:
			if p.has("hand_instance_ids"): return _reject("MAP_F_MATCH_SAVE_SUPPLY_FIELDS_INVALID")
		if not CardSupply.initialize(candidate,true): return _reject("MAP_F_MATCH_SAVE_SUPPLY_MIGRATION_INVALID")
		# Historical research requests were not issued cards. Fix their batch once on migration.
		for grant in candidate["pending_research_card_grants"]:
			var source_id := str(grant.get("source_property_id",""))
			CardSupply.grant(candidate,int(grant.get("player_id",-1)),"RESEARCH:"+source_id,1,CardSupply.ENABLED,"legacy-research:"+source_id)
		candidate["pending_research_card_grants"] = []
	if not CardSupply.migrate_enabled(candidate) or not CardSupply.validate(candidate): return _reject("MAP_F_MATCH_SAVE_SUPPLY_INVALID")
	var visit: Dictionary = candidate["pending_card_shop_visit"]
	if not visit.has("purchase_count"): visit["purchase_count"] = 1 if bool(visit.get("bought",false)) else 0
	if not visit.get("purchase_count") is int or visit["purchase_count"] < 0 or visit["purchase_count"] > 2: return _reject("MAP_F_MATCH_SAVE_SHOP_INVALID")
	visit["bought"] = int(visit["purchase_count"]) >= 2
	if not divine_candidate.validate(candidate): return _reject("MAP_F_MATCH_SAVE_DIVINE_INVALID")
	if not candidate.has("control_state"):
		if not permits_control_migration: return _reject("MAP_F_MATCH_SAVE_CONTROL_FIELDS_MISSING")
		ControlCards.initialize(candidate)
	if not ControlCards.validate(candidate,_graph): return _reject("MAP_F_MATCH_SAVE_CONTROLS_INVALID")
	if not candidate.has("utility_state"):
		if not permits_utility_migration: return _reject("MAP_F_MATCH_SAVE_UTILITY_FIELDS_MISSING")
		UtilityCards.initialize(candidate)
	if not UtilityCards.validate(candidate): return _reject("MAP_F_MATCH_SAVE_UTILITY_INVALID")
	if not candidate.has("estate_state"):
		if not permits_estate_migration: return _reject("MAP_F_MATCH_SAVE_ESTATE_FIELDS_MISSING")
		EstateCards.initialize(candidate)
	if not EstateCards.validate(candidate,_graph,_rules.get_rules()): return _reject("MAP_F_MATCH_SAVE_ESTATE_INVALID")
	if not candidate.has("mental_state"):
		if not permits_mental_migration: return _reject("MAP_F_MATCH_SAVE_MENTAL_FIELDS_MISSING")
		Mental.initialize(candidate)
	if not Mental.validate(candidate,_graph): return _reject("MAP_F_MATCH_SAVE_MENTAL_INVALID")
	var restored_movement = null
	if candidate["phase"] == PHASE_LANDING:
		if not Mental.status(candidate,int(candidate["current_player_index"]))["auto_route"]: return _reject("MAP_F_MATCH_SAVE_MENTAL_CHECKPOINT_INVALID")
		restored_movement = MapFMovementTransaction.new(_graph)
		if not restored_movement.restore_checkpoint(_normalize_saved_numbers(save.get("movement_checkpoint",{}))) or not restored_movement.is_landed(): return _reject("MAP_F_MATCH_SAVE_MENTAL_CHECKPOINT_INVALID")
		var path: Array = candidate["mental_state"]["visual_path"]
		var move: Dictionary = restored_movement.snapshot(); var actor: Dictionary = candidate["players"][candidate["current_player_index"]]
		if path.size() < 2 or path[0] != actor["current_cell_id"] or path[-1] != move["current_cell_id"] or path[-2] != move["previous_cell_id"] or not candidate["pending_landing"].is_empty(): return _reject("MAP_F_MATCH_SAVE_MENTAL_PATH_INVALID")
		var previous := str(candidate["mental_state"]["active_gate"]["origin_previous_cell_id"])
		for index in range(1,path.size()):
			if path[index] not in _graph.get_next_cells(path[index-1],previous): return _reject("MAP_F_MATCH_SAVE_MENTAL_PATH_INVALID")
			previous = path[index-1]
	_divine = divine_candidate
	_state = candidate; _movement = restored_movement; _last_error = ""
	_turn_income_results.clear() # Restoring never replays earlier income notices.
	_day_close_results.clear()
	return true

func start_standard_match(player_ids: Array[String], seed: int, human_player_count := 1, player_colors: Array[String] = []) -> bool:
	return start_match(player_ids, seed, "STANDARD", human_player_count, player_colors)

func start_match(player_ids: Array[String], seed: int, preset_name: String, human_player_count := 1, player_colors: Array[String] = [], match_mode: String = "FFA", team_ids: Array[int] = []) -> bool:
	if not _ready_to_start() or not _state.is_empty() or player_ids.size() != 4 or _duplicate_or_empty(player_ids) or human_player_count < 0 or human_player_count > 4:
		return _reject("MAP_F_MATCH_START_INVALID")
	if not Dictionary(_rules.get_rules().get("presets", {})).has(preset_name): return _reject("MAP_F_MATCH_PRESET_INVALID")
	var assigned_teams: Array[int] = team_ids.duplicate()
	if match_mode == "TEAM_2V2" and assigned_teams.is_empty(): assigned_teams.assign([0, 1, 0, 1])
	if not TeamRules.valid_assignment(match_mode, assigned_teams): return _reject("MAP_F_MATCH_TEAM_INVALID")
	var assignments: Array[Dictionary] = _rules.make_spawn_assignments(player_ids, seed)
	if assignments.size() != 4:
		return _reject("MAP_F_MATCH_SPAWN_INVALID")
	var registry := MapFNeutralPropertyRegistry.new(_graph)
	if not registry.initialize_empty_lots():
		return _reject("MAP_F_MATCH_PROPERTY_REGISTRY_INVALID")
	var preset: Dictionary = Dictionary(_rules.get_rules()["presets"][preset_name])
	var players: Array[Dictionary] = []
	for index in assignments.size():
		var assignment: Dictionary = assignments[index]
		players.append({
			"player_id": str(assignment["player_id"]),
			"seat_color": _seat_color_for_index(player_colors, index),
			"cash": int(preset["cash"]), "deposit": int(preset["deposit"]),
			"current_cell_id": str(assignment["current_cell_id"]), "previous_cell_id": str(assignment["previous_cell_id"]),
			"start_side": str(assignment["start_side"]), "bankrupt": false, "hand":[], "is_ai": index >= human_player_count,
		})
	_state = {"preset": preset_name, "seed": seed, "random_roll_index": 0, "day": 1, "completed_days": 0, "day_limit": int(preset["day_limit"]), "current_player_index": 0, "phase": PHASE_TURN_START, "players": players, "properties": registry.snapshot(), "pending_landing": {}, "pending_bank_visit":_bank_service.new_visit(), "pending_card_shop_visit":{"bought":false,"purchase_count":0}, "pending_road_effect_visit":{"resolved":false}, "last_road_effect":{}, "pending_card_action":{}, "card_effect_state":{"forced_die":0,"next_standard_rent_bonus_by_player":{}}, "large_effect_state":_large_building_effects.empty_state(), "pending_research_card_grants":[], "last_character_talent":{}, "results":[], "result_summary":{}}
	_state["match_mode"] = match_mode; _state["team_ids"] = assigned_teams
	_state["economy_version"] = ECONOMY_VERSION
	ControlCards.initialize(_state)
	UtilityCards.initialize(_state)
	EstateCards.initialize(_state)
	Mental.initialize(_state)
	if not CardSupply.initialize(_state): return _reject("MAP_F_MATCH_SUPPLY_START_INVALID")
	_divine = DivineAdapter.new()
	if not _divine.prepare(_graph,_state)["ok"] or not _divine.initialize(_state) or not _divine.tick_day(_state):
		_state = {}; return _reject("MAP_F_MATCH_DIVINE_START_INVALID")
	_turn_income_results.clear()
	_day_close_results.clear()
	if not _apply_large_turn_start_effects(): return false
	_last_error = ""
	return true

func close_turn_start_card_window() -> bool:
	if not _in_phase(PHASE_TURN_START): return _reject("MAP_F_MATCH_NOT_TURN_START")
	if not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_PENDING")
	if not get_pending_card_action().is_empty(): return _reject("MAP_F_MATCH_CARD_ACTION_PENDING")
	_state["phase"] = PHASE_ROLL
	_last_error = ""
	return true

func roll_die(step_count: int) -> bool:
	if not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_PENDING")
	var forced_die := int(Dictionary(_state.get("card_effect_state", {})).get("forced_die", 0))
	if not _in_phase(PHASE_ROLL) or step_count < 1 or step_count > (12 if forced_die > 0 else 6) or (forced_die > 0 and step_count != forced_die): return _reject("MAP_F_MATCH_ROLL_INVALID")
	if not ControlCards.can_begin(_state): return _reject("本回合的行走机会已经用过")
	var seat := int(_state["current_player_index"]); var control := get_player_control_status(seat)
	if bool(control["stay_pending"]) or _mental_denies("skip_movement"):
		if forced_die > 0: return _reject("停留不能覆盖已确认的骰子行走")
		if not _divine.begin_gate(_state): return _reject("MAP_F_MATCH_DIVINE_GATE_BEGIN_INVALID")
		ControlCards.begin_gate(_state)
		Mental.begin_gate(_state)
		_movement = null; _state["pending_landing"] = {}
		ControlCards.emit(_state,"MOVE_SKIPPED",seat,seat,"HIBERNATE" if _mental_denies("skip_movement") else "STAY","本次冬眠，跳过行走，不重复结算脚下地块。" if _mental_denies("skip_movement") else "本次停留，不行走，也不重复结算脚下地块。",{"skipped":true,"steps":0,"remaining_after":0})
		if not _divine.end_gate(_state): return _reject("MAP_F_MATCH_DIVINE_GATE_END_INVALID")
		Mental.finish_gate(_state); ControlCards.finish_gate(_state); _state["phase"] = PHASE_END; _last_error = ""
		return true
	var player: Dictionary = _current_player()
	var move_kind := str(_state["divine_schedule"]["effect_runtime"].get("forced_move_kind","")) if forced_die > 0 else "NORMAL"
	var heading := {}
	if not str(control["reverse_next_cell_id"]).is_empty(): heading = {"next_cell_id":control["reverse_next_cell_id"],"previous_cell_id":control["reverse_previous_cell_id"]}
	var divine_heading := _divine_heading_plan(move_kind)
	if not divine_heading.is_empty(): heading = divine_heading
	if move_kind == "SUPER_DIE" and not _state["control_state"]["super_edge"].is_empty(): heading = _state["control_state"]["super_edge"].duplicate(true)
	var actual_steps := mini(step_count,1) if int(control["turtle_remaining"]) > 0 else step_count
	var movement = MapFMovementTransaction.new(_graph)
	if not movement.begin(str(player["current_cell_id"]),str(heading.get("previous_cell_id",player["previous_cell_id"])),actual_steps): return _reject("MAP_F_MATCH_MOVE_BEGIN_INVALID")
	if not _mental_denies("auto_route") and not heading.is_empty() and movement.is_waiting_for_route() and movement.snapshot()["current_cell_id"] == player["current_cell_id"]:
		if not movement.choose_route(str(heading["next_cell_id"])): return _reject("MAP_F_MATCH_CONTROL_HEADING_INVALID")
	if not _divine.begin_gate(_state): return _reject("MAP_F_MATCH_DIVINE_GATE_BEGIN_INVALID")
	var gate := ControlCards.begin_gate(_state)
	Mental.begin_gate(_state,str(heading.get("previous_cell_id",player["previous_cell_id"])))
	if gate["turtle_active"]: ControlCards.emit(_state,"MOVE_LIMITED",seat,seat,"TURTLE","乌龟生效：本次最多行走1步。",{"steps":actual_steps,"remaining_before":control["turtle_remaining"],"remaining_after":get_player_control_status(seat)["turtle_remaining"]})
	if not divine_heading.is_empty():
		_state["divine_schedule"]["effect_runtime"]["heading_index"] += 1
		_divine.notice(_state,seat,"HEADING_CHANGED","萤石到访：本次行走从合法道路中重新选择了方向。","heading:%d" % int(_state["divine_schedule"]["effect_runtime"]["heading_index"]),{"movement_result":{"chosen_next_cell_id":heading["next_cell_id"],"move_kind":move_kind}})
	ControlCards.clear_heading(_state,seat); _state["control_state"]["super_edge"] = {}
	_movement = movement; _state["card_effect_state"]["forced_die"] = 0; _state["divine_schedule"]["effect_runtime"]["forced_move_kind"] = ""
	return _advance_movement_phase()

## Commits the human player's ordinary die draw. The draw source is recreated
## from persisted state, never from Godot's process-global presentation RNG.
## A forced die selected by a card is a committed choice and does not advance
## random_roll_index. Returns the committed die, or zero when nothing changed.
func roll_player_die() -> int:
	if not _in_phase(PHASE_ROLL):
		_reject("MAP_F_MATCH_PLAYER_ROLL_NOT_PENDING")
		return 0
	if is_current_player_ai():
		_reject("MAP_F_MATCH_PLAYER_ROLL_NOT_HUMAN")
		return 0
	if _has_unresolved_roll_choice():
		_reject("MAP_F_MATCH_PLAYER_ROLL_CHOICE_PENDING")
		return 0
	if bool(get_player_control_status(int(_state["current_player_index"]))["stay_pending"]) or _mental_denies("skip_movement"): return 1 if roll_die(1) else 0
	var forced_die := int(Dictionary(_state.get("card_effect_state", {})).get("forced_die", 0))
	if forced_die > 0:
		if forced_die > 12 or not roll_die(forced_die): return 0
		return forced_die
	if not _has_valid_random_roll_index(_state):
		_reject("MAP_F_MATCH_RANDOM_ROLL_INDEX_INVALID")
		return 0
	var roll_index := int(_state["random_roll_index"])
	if roll_index >= 1000000:
		_reject("MAP_F_MATCH_RANDOM_ROLL_INDEX_EXHAUSTED")
		return 0
	var die := _draw_persisted_player_die(int(_state["seed"]), roll_index)
	if not roll_die(die): return 0
	_state["random_roll_index"] = roll_index + 1
	return die

func choose_route(next_cell_id: String) -> bool:
	if not _in_phase(PHASE_ROUTE) or _movement == null or not _movement.choose_route(next_cell_id):
		return _reject("MAP_F_MATCH_ROUTE_INVALID")
	return _advance_movement_phase()

func get_route_options() -> Array[String]:
	if not _in_phase(PHASE_ROUTE) or _movement == null: return []
	return _movement.get_route_options()

## Presentation only: the committed traversal path of the most recent roll
## or route choice. It is not a second source of gameplay position or a save.
func get_movement_visual_path() -> Array[String]:
	if _movement == null: return []
	if not _state.get("mental_state",{}).get("visual_path",[]).is_empty():
		var result: Array[String] = []; result.assign(_state["mental_state"]["visual_path"]); return result
	return _movement.get_visual_path()

## Read-only presentation data. Together with the first visual segment this
## reports the actual AI die result, including steps still waiting at a fork.
func get_remaining_movement_steps() -> int:
	return int(_movement.snapshot().get("remaining_steps", 0)) if _movement != null else 0

func get_pending_landing() -> Dictionary:
	if not _in_phase(PHASE_LANDING): return {}
	if not Dictionary(_state.get("pending_landing", {})).is_empty(): return Dictionary(_state["pending_landing"]).duplicate(true)
	if _movement == null: return {}
	return _movement.get_landing()

func get_pending_standard_property_offer() -> Dictionary:
	var landing := get_pending_landing()
	if landing.is_empty() or str(landing.get("kind", "")) != "PROPERTY": return {}
	var catalog: Dictionary = Dictionary(landing.get("property", {}))
	if str(catalog.get("size", "")) != "STANDARD": return {}
	var property_id := str(catalog.get("property_id", ""))
	var tier: String = _property_resolver.tier_for_property_id(property_id)
	if tier.is_empty() or not _state["properties"].has(property_id): return {}
	var offer: Dictionary = _property_resolver.preview(catalog, Dictionary(_state["properties"][property_id]), int(_state["current_player_index"]), tier)
	var runtime: Dictionary=_state["properties"][property_id]; var owner := int(runtime["owner_id"])
	if owner==-1 and get_player_divine_profile(int(_state["current_player_index"]))=="LAND": return {"outcome":"NO_ACTION","reason":"LAND_FREE_CLAIM","price":0}
	if owner>=0 and int(runtime["building_state"].get("level",0))==0:
		if owner==int(_state["current_player_index"]): offer={"outcome":"UPGRADE_OFFER","from_level":0,"tier":tier,"price":int(_rules.get_rules()["standard_property"]["tiers"][tier]["purchase"]),"base_rent_before":0,"base_rent_after":int(_rules.get_rules()["standard_property"]["tiers"][tier]["rent"][0]),"owned_empty_build":true}
		else: return {"outcome":"RENT_DUE","landlord_id":owner,"rent_due":0,"bare_land_no_rent":true,"tier":tier,"level":0}
	if str(offer.get("outcome", "")) == "UPGRADE_OFFER" and get_player_divine_profile(int(_state["current_player_index"])) == "DECLINE":
		offer["outcome"] = "NO_ACTION"; offer["reason"] = "DIVINE_BUILD_BLOCKED"; offer["divine_build_blocked"] = true
	if _mental_denies("denies_voluntary") and str(offer.get("outcome","")) != "RENT_DUE": return {"outcome":"NO_ACTION","reason":"MENTAL_AUTO_BYPASS","price":0}
	if str(offer.get("outcome", "")) != "RENT_DUE": return offer
	if same_team(int(offer["landlord_id"]), int(_state["current_player_index"])):
		offer["rent_due"] = 0; offer["team_rent_exempt"] = true
		return offer
	if get_player_divine_profile(int(_state["current_player_index"])) == "WEALTH":
		offer["rent_due"] = 0; offer["divine_rent_exempt"] = true
		return offer
	var adjusted: Dictionary = _large_building_effects.adjust_standard_rent(Dictionary(_state["properties"]), Dictionary(_state["large_effect_state"]), int(offer["landlord_id"]), int(_state["current_player_index"]), int(offer["rent_due"]))
	if str(adjusted.get("outcome", "")) == "REJECTED": return adjusted
	offer["rent_due"] = int(adjusted["rent_due"])
	offer["large_effect_state_after_rent"] = Dictionary(adjusted["effect_state"]).duplicate(true)
	offer["commercial_bonus_percent"] = int(adjusted["commercial_bonus_percent"])
	offer["park_discount_percent"] = int(adjusted["park_discount_percent"])
	var card_bonuses: Dictionary = Dictionary(Dictionary(_state.get("card_effect_state", {})).get("next_standard_rent_bonus_by_player", {}))
	var price_hike_percent := int(card_bonuses.get(str(offer["landlord_id"]), 0))
	if price_hike_percent > 0: offer["rent_due"] = _ceil_percent(int(offer["rent_due"]), 100 + price_hike_percent)
	offer["price_hike_percent"] = price_hike_percent
	var landlord: Dictionary = Dictionary(_state["players"][int(offer["landlord_id"])])
	var character_rent_percent := _character_talent_percent(str(landlord.get("player_id", "")), "standard_rent_percent", 100)
	if character_rent_percent != 100: offer["rent_due"] = _ceil_percent(int(offer["rent_due"]), character_rent_percent)
	offer["character_rent_percent"] = character_rent_percent
	if get_player_divine_profile(int(_state["current_player_index"])) == "POVERTY":
		offer["rent_due"] = int(offer["rent_due"]) * 2; offer["divine_rent_multiplier"] = 2
	return offer

func resolve_pending_standard_property(action: String) -> bool:
	if _mental_denies("denies_voluntary") and action != "CANCEL": return _reject("当前精神状态不能自愿购建")
	if not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_PENDING")
	var landing := get_pending_landing()
	var offer := get_pending_standard_property_offer()
	if landing.is_empty() or offer.is_empty(): return _reject("MAP_F_MATCH_PROPERTY_NOT_PENDING")
	if str(offer.get("outcome", "")) == "RENT_DUE": return _reject("MAP_F_MATCH_RENT_PAYMENT_PENDING")
	if bool(offer.get("divine_build_blocked",false)) and action != "CANCEL": return _reject("MAP_F_MATCH_DIVINE_BUILD_BLOCKED")
	if str(offer.get("reason",""))=="LAND_FREE_CLAIM" and action!="CANCEL": return _reject("MAP_F_MATCH_DIVINE_FREE_CLAIM_PENDING")
	if bool(offer.get("owned_empty_build",false)) and action=="UPGRADE_CONFIRM": return _build_owned_empty_property(landing,offer,"",false)
	var catalog: Dictionary = Dictionary(landing["property"])
	var property_id := str(catalog["property_id"])
	var player: Dictionary = _current_player()
	var actor := {"player_id": int(_state["current_player_index"]), "cash": int(player["cash"])}
	var request_id := "property:%d:%d:%s" % [int(_state["day"]), int(_state["current_player_index"]), property_id]
	var prior_property: Dictionary=_state["properties"][property_id].duplicate(true)
	var result: Dictionary = _property_resolver.resolve(request_id, catalog, Dictionary(_state["properties"][property_id]), actor, _property_resolver.tier_for_property_id(property_id), action)
	if str(result.get("outcome", "")) == "REJECTED": return _reject(str(result.get("error", "MAP_F_MATCH_PROPERTY_REJECTED")))
	if result.has("state"): _state["properties"][property_id] = Dictionary(result["state"]).duplicate(true)
	if str(result.get("outcome",""))=="COMMITTED": _state["properties"][property_id]["investment_basis"]=DivineProperty.record_paid(prior_property,_state["properties"][property_id],int(actor["cash"])-int(result["actor"]["cash"]),"STANDARD",action,_rules.get_rules())
	if result.has("actor"):
		player["cash"] = int(Dictionary(result["actor"])["cash"])
		_state["players"][int(_state["current_player_index"])] = player
	return resolve_final_landing_without_effect()

func get_pending_large_property_offer() -> Dictionary:
	if _mental_denies("denies_voluntary"): return {}
	var landing := get_pending_landing()
	if landing.is_empty() or str(landing.get("kind", "")) != "PROPERTY": return {}
	var catalog: Dictionary = Dictionary(landing.get("property", {}))
	if str(catalog.get("size", "")) != "LARGE_TWO_TILE": return {}
	var property_id := str(catalog.get("property_id", ""))
	if not _state["properties"].has(property_id): return {}
	var runtime: Dictionary=_state["properties"][property_id]
	if int(runtime["owner_id"])==-1 and get_player_divine_profile(int(_state["current_player_index"]))=="LAND": return {"outcome":"NO_ACTION","reason":"LAND_FREE_CLAIM","price":0}
	if int(runtime["owner_id"])==int(_state["current_player_index"]) and int(runtime["building_state"].get("level",0))==0:
		var config: Dictionary=_rules.get_rules()["large_property"]
		return {"outcome":"BUY_AND_BUILD_OFFER","purchase_price":0,"build_price":int(config["build"]),"total_price":int(config["build"]),"available_types":Array(config["available_types"]).duplicate(),"owned_empty_build":true}
	return _large_property_resolver.preview(catalog, runtime, int(_state["current_player_index"]))

func resolve_pending_large_property(action: String, selected_type := "") -> bool:
	if _mental_denies("denies_voluntary") and action != "CANCEL": return _reject("当前精神状态不能自愿购建")
	if not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_PENDING")
	var landing := get_pending_landing()
	var offer := get_pending_large_property_offer()
	if landing.is_empty() or offer.is_empty(): return _reject("MAP_F_MATCH_LARGE_PROPERTY_NOT_PENDING")
	if str(offer.get("reason",""))=="LAND_FREE_CLAIM" and action!="CANCEL": return _reject("MAP_F_MATCH_DIVINE_FREE_CLAIM_PENDING")
	if bool(offer.get("owned_empty_build",false)) and action=="BUY_AND_BUILD_CONFIRM": return _build_owned_empty_property(landing,offer,selected_type,true)
	if str(offer.get("outcome", "")) == "OTHER_OWNER_PENDING_EFFECT": return _reject("MAP_F_MATCH_LARGE_EFFECT_PENDING")
	var catalog: Dictionary = Dictionary(landing["property"])
	var property_id := str(catalog["property_id"])
	var player: Dictionary = _current_player()
	var actor := {"player_id":int(_state["current_player_index"]), "cash":int(player["cash"])}
	var request_id := "large:%d:%d:%s" % [int(_state["day"]), int(_state["current_player_index"]), property_id]
	var prior_property: Dictionary=_state["properties"][property_id].duplicate(true)
	var result: Dictionary = _large_property_resolver.resolve(request_id, catalog, Dictionary(_state["properties"][property_id]), actor, action, selected_type)
	if str(result.get("outcome", "")) == "REJECTED": return _reject(str(result.get("error", "MAP_F_MATCH_LARGE_PROPERTY_REJECTED")))
	if result.has("state"): _state["properties"][property_id] = Dictionary(result["state"]).duplicate(true)
	if result.has("actor"):
		player["cash"] = int(Dictionary(result["actor"])["cash"])
		_state["players"][int(_state["current_player_index"])] = player
	if str(result.get("outcome", "")) == "COMMITTED":
		_state["properties"][property_id]["investment_basis"]=DivineProperty.record_paid(prior_property,_state["properties"][property_id],int(actor["cash"])-int(result["actor"]["cash"]),"LARGE_TWO_TILE",action,_rules.get_rules())
		var effects_result: Dictionary = _large_building_effects.apply_property_commit(property_id, Dictionary(_state["properties"][property_id]), Dictionary(_state["large_effect_state"]))
		if str(effects_result.get("outcome", "")) == "REJECTED": return _reject(str(effects_result.get("error", "MAP_F_MATCH_LARGE_EFFECT_COMMIT_INVALID")))
		_state["large_effect_state"] = Dictionary(effects_result["effect_state"]).duplicate(true)
	return resolve_final_landing_without_effect()

func get_pending_bank_visit() -> Dictionary:
	if is_pending_function_divine_blocked() or _mental_denies("auto_bypass_services"): return {}
	var landing := get_pending_landing()
	if landing.is_empty() or str(landing.get("kind", "")) != "FUNCTION": return {}
	var function_data: Dictionary = Dictionary(landing.get("function", {}))
	if str(function_data.get("type", "")) != "BANK": return {}
	return {"function_id":str(function_data.get("function_id", "")), "visit":Dictionary(_state["pending_bank_visit"]).duplicate(true)}

func transact_pending_bank(action: String, amount: int) -> bool:
	if not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_PENDING")
	if get_pending_bank_visit().is_empty(): return _reject("MAP_F_MATCH_BANK_NOT_PENDING")
	var player: Dictionary = _current_player()
	var request_id := "bank:%d:%d:%d:%s" % [int(_state["day"]), int(_state["current_player_index"]), int(_state["pending_bank_visit"].get("deposit_operations", 0)) + int(_state["pending_bank_visit"].get("withdraw_operations", 0)), action]
	var result: Dictionary = _bank_service.transact(request_id, player, Dictionary(_state["pending_bank_visit"]), action, amount)
	if str(result.get("outcome", "")) == "REJECTED": return _reject(str(result.get("error", "MAP_F_MATCH_BANK_REJECTED")))
	_state["players"][int(_state["current_player_index"])] = Dictionary(result["player"]).duplicate(true)
	_state["pending_bank_visit"] = Dictionary(result["visit"]).duplicate(true)
	_last_error = ""
	return true

func leave_pending_bank() -> bool:
	if not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_PENDING")
	if get_pending_bank_visit().is_empty(): return _reject("MAP_F_MATCH_BANK_NOT_PENDING")
	return resolve_final_landing_without_effect()

func get_pending_card_shop() -> Dictionary:
	if is_pending_function_divine_blocked() or _mental_denies("auto_bypass_services"): return {}
	var landing := get_pending_landing()
	if not _in_phase(PHASE_LANDING) or landing.get("kind", "") != "FUNCTION" or landing.get("function",{}).get("type", "") != "CARD_SHOP": return {}
	var starter_cards: Dictionary = _rules.get_rules().get("starter_cards", {})
	var price_percent := _character_talent_percent(str(_current_player().get("player_id", "")), "card_shop_price_percent", 100)
	var offers := CardSupply.offers(int(_state["day"]))
	var prices := {}; var stocks := {}
	for card_id in offers:
		prices[card_id] = int(int(starter_cards["card_shop_prices"].get(card_id,{"TURTLE":1400,"REVERSE":800,"STAY":1000,"INVITE_GOD":1400,"DISMISS_GOD":1000,"RECOVERY":1000,"PURCHASE":2400,"SWAP_HOUSE":1600,"CONVERT_LARGE":1800,"DIVINE_FAVOR":2600,"HIBERNATE":2000,"SLEEPWALK":1800}.get(card_id,0)))*price_percent/100)
		stocks[card_id] = CardSupply.stock(_state,card_id)
	var count := int(_state["pending_card_shop_visit"].get("purchase_count",0))
	return {"offers":offers,"prices":prices,"stock":stocks,"price_percent":price_percent,"hand":_current_player()["hand"].duplicate(),"hand_limit":6,"visit":_state["pending_card_shop_visit"].duplicate(true),"purchase_count":count,"purchase_limit":2}

func get_turn_start_card_options() -> Array:
	if not _in_phase(PHASE_TURN_START) or not get_pending_card_grant().is_empty() or not get_pending_card_action().is_empty(): return []
	if _mental_denies("denies_active") or _active_card_uses()>=2: return []
	var options: Array = []
	for raw_card_id in Array(_current_player().get("hand", [])):
		var card_id := str(raw_card_id); var config := _card_play_config(card_id)
		if config.is_empty() or str(config.get("timing", "")) != "TURN_START": continue
		var kind := str(config.get("kind", ""))
		var control := get_player_control_status(int(_state["current_player_index"]))
		if bool(control["stay_pending"]) and kind in ["FORCED_DIE","FUNCTION_PORTAL"]: continue
		if card_id == "REMOTE_DIE" and int(control["turtle_remaining"]) > 0: continue
		if kind == "ESTATE_TARGET":
			var targets := get_estate_card_targets(card_id)
			if targets.filter(func(t): return bool(t["legal"])).is_empty(): continue
			options.append({"card_id":card_id,"kind":kind,"label":EstateCards.NAMES[card_id],"targets":targets}); continue
		if kind == "UTILITY_TARGET":
			var targets := get_utility_card_targets(card_id)
			if targets.filter(func(t): return bool(t["legal"])).is_empty(): continue
			options.append({"card_id":card_id,"kind":kind,"label":UtilityCards.NAMES[card_id],"targets":targets}); continue
		if kind == "CONTROL_TARGET":
			var targets := get_control_card_targets(card_id)
			if targets.filter(func(t): return bool(t["legal"])).is_empty(): continue
			options.append({"card_id":card_id,"kind":kind,"label":ControlCards.NAMES[card_id],"targets":targets}); continue
		if kind == "FREE_STANDARD_UPGRADE" and get_machine_worker_targets().is_empty(): continue
		if kind == "FUNCTION_PORTAL" and get_portal_targets().is_empty(): continue
		if kind == "NEXT_STANDARD_RENT_BONUS" and int(Dictionary(_state["card_effect_state"]).get("next_standard_rent_bonus_by_player", {}).get(str(_state["current_player_index"]), 0)) > 0: continue
		options.append({"card_id":card_id, "kind":kind, "label":card_id})
	return options

func get_pending_card_action() -> Dictionary:
	if not _in_phase(PHASE_TURN_START): return {}
	return Dictionary(_state.get("pending_card_action", {})).duplicate(true)

func begin_turn_start_card(card_id: String) -> bool:
	if not _in_phase(PHASE_TURN_START) or not get_pending_card_grant().is_empty() or not get_pending_card_action().is_empty() or card_id not in Array(_current_player().get("hand", [])): return _reject("MAP_F_MATCH_CARD_NOT_AVAILABLE")
	if _mental_denies("denies_active"): return _reject("当前精神状态不能使用主动卡")
	if _active_card_uses()>=2: return _reject("MAP_F_MATCH_ACTIVE_CARD_LIMIT")
	var config := _card_play_config(card_id); var kind := str(config.get("kind", ""))
	if str(config.get("timing", "")) != "TURN_START": return _reject("MAP_F_MATCH_CARD_TIMING_INVALID")
	var control := get_player_control_status(int(_state["current_player_index"]))
	if bool(control["stay_pending"]) and kind in ["FORCED_DIE","FUNCTION_PORTAL"]: return _reject("本次停留，不能确认骰子或随意门")
	if card_id == "REMOTE_DIE" and int(control["turtle_remaining"]) > 0: return _reject("乌龟限制为1步，遥控骰无法增加效果")
	if kind == "ESTATE_TARGET":
		var targets := get_estate_card_targets(card_id)
		if targets.filter(func(t): return bool(t["legal"])).is_empty(): return _reject("没有符合规则的地产目标")
		_state["estate_state"]["command_seq"] += 1
		_state["pending_card_action"] = {"card_id":card_id,"type":"ESTATE_TARGET","command_id":"estate:%d" % int(_state["estate_state"]["command_seq"]),"stage":"OWN_PLOT" if card_id == "SWAP_HOUSE" else "TARGET","own_plot_id":"","targets":targets}
	elif kind == "UTILITY_TARGET":
		var targets := get_utility_card_targets(card_id)
		if targets.filter(func(t): return bool(t["legal"])).is_empty(): return _reject("没有符合规则的来访或恢复目标")
		_state["utility_state"]["command_seq"] += 1
		_state["pending_card_action"] = {"card_id":card_id,"type":"UTILITY_TARGET","command_id":"utility:%d" % int(_state["utility_state"]["command_seq"]),"targets":targets}
	elif kind == "CONTROL_TARGET":
		var targets := get_control_card_targets(card_id)
		if targets.filter(func(t): return bool(t["legal"])).is_empty(): return _reject("没有符合范围和状态的目标")
		_state["control_state"]["command_seq"] += 1
		_state["pending_card_action"] = {"card_id":card_id,"type":"CONTROL_TARGET","command_id":"control:%d" % int(_state["control_state"]["command_seq"]),"targets":targets}
	elif kind == "FORCED_DIE":
		_state["pending_card_action"] = {"card_id":card_id, "type":"DIE_CHOICE", "min":int(config["min"]), "max":1 if card_id == "SUPER_DIE" and int(control["turtle_remaining"]) > 0 else int(config["max"])}
	elif kind == "FREE_STANDARD_UPGRADE":
		var worker_targets := get_machine_worker_targets()
		if worker_targets.is_empty(): return _reject("MAP_F_MATCH_MACHINE_WORKER_NO_TARGET")
		_state["pending_card_action"] = {"card_id":card_id, "type":"MACHINE_WORKER_TARGET", "property_ids":worker_targets}
	elif kind == "NEXT_STANDARD_RENT_BONUS":
		var bonuses: Dictionary = Dictionary(Dictionary(_state["card_effect_state"]).get("next_standard_rent_bonus_by_player", {})).duplicate(true)
		if int(bonuses.get(str(_state["current_player_index"]),0))>0: return _reject("MAP_F_MATCH_PRICE_HIKE_ALREADY_READY")
		if _active_card_fizzles(card_id): return true
		bonuses[str(_state["current_player_index"])] = int(config["percent"]); _state["card_effect_state"]["next_standard_rent_bonus_by_player"] = bonuses
		_consume_current_card(card_id)
	elif kind == "FUNCTION_PORTAL":
		var portal_targets := get_portal_targets()
		if portal_targets.is_empty(): return _reject("MAP_F_MATCH_PORTAL_NO_TARGET")
		_state["pending_card_action"] = {"card_id":card_id, "type":"PORTAL_TARGET", "function_ids":portal_targets}
	else: return _reject("MAP_F_MATCH_CARD_KIND_INVALID")
	_last_error = ""
	return true

## Targeted card choices are not committed until a legal target or die value
## is selected. Cancelling leaves the card, property state and player position
## untouched, then returns to the normal turn-start window.
func cancel_pending_card_action() -> bool:
	if not _in_phase(PHASE_TURN_START) or get_pending_card_action().is_empty(): return _reject("MAP_F_MATCH_CARD_ACTION_NOT_PENDING")
	_state["pending_card_action"] = {}
	_last_error = ""
	return true

func choose_pending_card_die(value: int) -> bool:
	if _mental_denies("denies_active"): return _reject("当前精神状态不能确认主动卡")
	var action := get_pending_card_action()
	if str(action.get("type", "")) != "DIE_CHOICE" or value < int(action.get("min", 0)) or value > int(action.get("max", 0)): return _reject("MAP_F_MATCH_CARD_DIE_VALUE_INVALID")
	if action["card_id"] == "SUPER_DIE" and int(get_player_control_status(int(_state["current_player_index"]))["turtle_remaining"]) > 0:
		if value != 1: return _reject("乌龟期间超级骰只可选择1步")
		var cells := ControlCards.edges(_graph,_current_player())
		if cells.is_empty(): return _reject("没有合法的一步道路")
		_state["control_state"]["command_seq"] += 1
		_state["pending_card_action"] = {"card_id":"SUPER_DIE","type":"SUPER_EDGE_CHOICE","command_id":"super-edge:%d" % int(_state["control_state"]["command_seq"]),"cell_ids":cells}
		return true
	if _active_card_fizzles(str(action["card_id"])): return true
	_state["divine_schedule"]["effect_runtime"]["forced_move_kind"]=str(action["card_id"])
	_consume_current_card(str(action["card_id"])); _state["card_effect_state"]["forced_die"] = value; _state["pending_card_action"] = {}; _state["phase"] = PHASE_ROLL; _last_error = ""
	return true

func get_machine_worker_targets() -> Array[String]:
	if not _in_phase(PHASE_TURN_START): return []
	var targets: Array[String] = []; var actor := int(_state["current_player_index"])
	for raw_property_id in _state["properties"]:
		var property_id := str(raw_property_id); var runtime: Dictionary = Dictionary(_state["properties"][raw_property_id]); var building: Dictionary = Dictionary(runtime.get("building_state", {}))
		if int(runtime.get("owner_id", -1)) == actor and str(_graph.get_property(property_id).get("size",""))=="STANDARD" and int(building.get("level", 0)) >= 0 and int(building.get("level", 0)) < int(Dictionary(_rules.get_rules()["standard_property"]).get("max_level", 3)): targets.append(property_id)
	targets.sort(); return targets

func choose_machine_worker_target(property_id: String) -> bool:
	if _mental_denies("denies_active"): return _reject("当前精神状态不能确认主动卡")
	var action := get_pending_card_action()
	if str(action.get("type", "")) != "MACHINE_WORKER_TARGET" or property_id not in Array(action.get("property_ids", [])): return _reject("MAP_F_MATCH_MACHINE_WORKER_TARGET_INVALID")
	var runtime: Dictionary = Dictionary(_state["properties"].get(property_id, {})).duplicate(true); var building: Dictionary = Dictionary(runtime.get("building_state", {})).duplicate(true)
	if int(runtime.get("owner_id", -1)) != int(_state["current_player_index"]) or str(_graph.get_property(property_id).get("size",""))!="STANDARD" or int(building.get("level", 0)) >= 3: return _reject("MAP_F_MATCH_MACHINE_WORKER_TARGET_INVALID")
	if _active_card_fizzles(str(action["card_id"])): return true
	var basis := DivineProperty.basis_of(runtime); basis["layers"].append(0); runtime["investment_basis"]=basis
	if building.is_empty(): building={"kind":"STANDARD_OUTPOST","tier":_property_resolver.tier_for_property_id(property_id),"level":0}
	building["level"] = int(building["level"]) + 1; runtime["building_state"] = building; _state["properties"][property_id] = runtime; _consume_current_card(str(action["card_id"])); _state["pending_card_action"] = {}; _last_error = ""
	return true

func get_portal_targets() -> Array[String]:
	if not _in_phase(PHASE_TURN_START): return []
	var targets: Array[String] = []
	for function_id in _graph.get_function_ids():
		var function_data: Dictionary = _graph.get_function(function_id)
		if str(function_data.get("type", "")) != "START" and not str(function_data.get("landing_cell_id", "")).is_empty(): targets.append(function_id)
	return targets

func choose_portal_target(function_id: String) -> bool:
	if _mental_denies("denies_active"): return _reject("当前精神状态不能确认主动卡")
	var action := get_pending_card_action()
	if str(action.get("type", "")) != "PORTAL_TARGET" or function_id not in Array(action.get("function_ids", [])): return _reject("MAP_F_MATCH_PORTAL_TARGET_INVALID")
	var function_data: Dictionary = _graph.get_function(function_id); var landing_cell_id := str(function_data.get("landing_cell_id", "")); var ingress: Array[String] = _graph.get_allowed_neighbors(landing_cell_id)
	if landing_cell_id.is_empty() or ingress.is_empty(): return _reject("MAP_F_MATCH_PORTAL_TARGET_INVALID")
	if _active_card_fizzles(str(action["card_id"])): return true
	var player := _current_player(); player["previous_cell_id"] = ingress[0]; player["current_cell_id"] = landing_cell_id; _state["players"][int(_state["current_player_index"])] = player
	_consume_current_card(str(action["card_id"])); _state["pending_card_action"] = {}; _movement = null; _state["pending_landing"] = {"cell_id":landing_cell_id, "kind":"FUNCTION", "function":function_data.duplicate(true), "portal_arrival":true}; _state["phase"] = PHASE_LANDING
	ControlCards.clear_heading(_state,int(_state["current_player_index"]))
	if not _divine.contact(_state,landing_cell_id): return _reject("MAP_F_MATCH_DIVINE_PORTAL_CONTACT_INVALID")
	_divine_landing_feedback()
	if str(_character_talent(str(player.get("player_id", ""))).get("portal_grant", "")) == "SUPER_DIE_IF_HAND_SPACE" and _grant_character_card_if_room("SUPER_DIE"):
		_state["last_character_talent"] = {"player_id":str(player.get("player_id", "")), "trigger":"PORTAL", "card_id":"SUPER_DIE"}
	_last_error = ""
	return true

func buy_pending_card(card_id: String, discard_choice := "") -> bool:
	var shop := get_pending_card_shop()
	if shop.is_empty() or not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_SHOP_NOT_PENDING")
	if card_id not in shop["offers"] or int(shop["purchase_count"]) >= 2 or int(shop["stock"].get(card_id,0)) <= 0: return _reject("MAP_F_MATCH_CARD_SHOP_SOLD_OUT")
	var price := int(shop["prices"][card_id])
	if int(_current_player()["cash"]) < price: return _reject("MAP_F_MATCH_CARD_SHOP_CASH")
	if not _valid_grant_choice(discard_choice): return _reject("MAP_F_MATCH_CARD_SHOP_DISCARD_INVALID")
	var request_id := "shop:%d:%d:%d" % [int(_state["day"]),int(_state["current_player_index"]),int(shop["purchase_count"])]
	var receipt := CardSupply.grant(_state,int(_state["current_player_index"]),"SHOP",1,[card_id],request_id,request_id)
	if not receipt.get("ok",false) or int(receipt.get("queued",0)) != 1: return _reject("MAP_F_MATCH_CARD_SHOP_SUPPLY")
	_state["players"][int(_state["current_player_index"])]["cash"] -= price
	_state["pending_card_shop_visit"]["purchase_count"] = int(shop["purchase_count"])+1
	_state["pending_card_shop_visit"]["bought"] = int(shop["purchase_count"])+1 >= 2
	return _settle_grant_if_ready(discard_choice)

func leave_pending_card_shop() -> bool:
	if not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_PENDING")
	if get_pending_card_shop().is_empty(): return _reject("MAP_F_MATCH_CARD_SHOP_NOT_PENDING")
	var player := _current_player()
	if str(_character_talent(str(player.get("player_id", ""))).get("card_shop_exit_grant", "")) == "RANDOM_STARTER_CARD_IF_HAND_SPACE":
		var grant_id := ""
		if _grant_character_card_if_room(grant_id):
			_state["last_character_talent"] = {"player_id":str(player.get("player_id", "")), "trigger":"CARD_SHOP_EXIT", "card_id":grant_id}
	return resolve_final_landing_without_effect()

func get_last_card_supply_result() -> Dictionary:
	return Dictionary(_state.get("card_supply",{}).get("last_result",{})).duplicate(true)

func get_card_supply_results(excluded_ids: Dictionary = {}) -> Array:
	return CardSupply.public_results(_state,excluded_ids)

## Transient public notices, deliberately excluded from snapshot/save payloads.
## The sequence stays monotonic across successful restores on this Match object.
func get_turn_income_results(after_id := 0) -> Array:
	return _turn_income_results.filter(func(event): return int(event["id"]) > int(after_id)).duplicate(true)

## Public, committed bank interest only; no save fields or replay on restore.
func get_day_close_results(after_id := 0) -> Array:
	return _day_close_results.filter(func(event): return int(event["id"]) > int(after_id)).duplicate(true)

func get_pending_card_grant() -> Dictionary:
	if _state.is_empty(): return {}
	return CardSupply.pending(_state,int(_state["current_player_index"]))

func resolve_pending_card_grant(choice := "", expected_grant_id := "") -> bool:
	var grant := get_pending_card_grant()
	if not expected_grant_id.is_empty():
		var token := "receive:"+expected_grant_id
		if _state.get("card_supply",{}).get("receipts",{}).has(token):
			return bool(CardSupply.resolve(_state,int(_state["current_player_index"]),choice,token).get("ok",false))
		if grant.get("grant_id","") != expected_grant_id: return _reject("MAP_F_MATCH_CARD_GRANT_STALE")
	if grant.is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_NOT_PENDING")
	var result := CardSupply.resolve(_state,int(_state["current_player_index"]),choice,"receive:"+str(grant["grant_id"]))
	if not result.get("ok",false): return _reject("MAP_F_MATCH_CARD_GRANT_CHOICE_INVALID")
	_last_error = ""
	return true

func get_pending_research_card_grant() -> Dictionary:
	var grant := get_pending_card_grant()
	if not str(grant.get("source","")).begins_with("RESEARCH:"): return {}
	grant["source_property_id"] = str(grant["source"]).trim_prefix("RESEARCH:")
	return grant

func resolve_pending_research_card_grant(discard_choice := "") -> bool:
	var grant := get_pending_research_card_grant()
	return resolve_pending_card_grant(discard_choice,str(grant.get("grant_id",""))) if not grant.is_empty() else _reject("MAP_F_MATCH_RESEARCH_GRANT_NOT_PENDING")

func _valid_grant_choice(choice: String) -> bool:
	if choice.is_empty() or choice == "FORGO": return true
	if _current_player()["hand"].size() < 6: return false
	var reserved := CardSupply._reserved(_state,int(_state["current_player_index"]))
	for index in _current_player()["hand"].size():
		var id: String = _current_player()["hand_instance_ids"][index]
		if id != reserved and choice in [id,_current_player()["hand"][index]]: return true
	return false

func _settle_grant_if_ready(choice: String) -> bool:
	var pending := get_pending_card_grant()
	if pending.is_empty(): return true
	if pending["hand"].size() < 6 or not choice.is_empty(): return resolve_pending_card_grant(choice,str(pending["grant_id"]))
	return true

func _card_root() -> String:
	return str(_state["card_supply"].get("last_consume_root","turn:%d:%d" % [int(_state["day"]),int(_state["current_player_index"])]))

func get_pending_magic_event() -> Dictionary:
	if is_pending_function_divine_blocked(): return {}
	var landing := get_pending_landing()
	if landing.is_empty() or str(landing.get("kind", "")) != "FUNCTION" or bool(Dictionary(_state.get("pending_road_effect_visit", {})).get("resolved", false)): return {}
	var function_data: Dictionary = Dictionary(landing.get("function", {})); var function_type := str(function_data.get("type", "")); var function_id := str(function_data.get("function_id", ""))
	if function_type == "MAGIC_HOUSE" and _mental_denies("auto_bypass_services"): return {}
	if function_type not in ["MAGIC_HOUSE", "RANDOM_EVENT"] or function_id.is_empty(): return {}
	var selected_ids: Array = []
	if function_type == "MAGIC_HOUSE": selected_ids = _magic_event_service.magic_house_choices()
	else:
		var random_id: String = _magic_event_service.random_event_choice(int(_state["seed"]), int(_state["day"]), int(_state["current_player_index"]), function_id)
		if random_id.is_empty(): return {}
		selected_ids = [random_id]
	var choices: Array = []
	for effect_id in selected_ids:
		var effect: Dictionary = _magic_event_service.effect(str(effect_id))
		if effect.is_empty(): return {}
		choices.append({"effect_id":str(effect_id), "label":str(effect.get("label", "")), "kind":str(effect.get("kind", ""))})
	var starter_cards: Dictionary = Dictionary(_rules.get_rules().get("starter_cards", {}))
	return {"function_type":function_type, "function_id":function_id, "choices":choices, "hand":Array(_current_player().get("hand", [])).duplicate(), "hand_limit":int(starter_cards.get("hand_limit", 0)), "visit":Dictionary(_state["pending_road_effect_visit"]).duplicate(true)}

func resolve_pending_magic_event(effect_id: String, discard_choice := "") -> bool:
	var pending := get_pending_magic_event()
	if pending.is_empty(): return _reject("MAP_F_MATCH_ROAD_EFFECT_NOT_PENDING")
	var valid := false
	for choice in Array(pending["choices"]):
		if str(Dictionary(choice).get("effect_id", "")) == effect_id: valid = true
	if not valid: return _reject("MAP_F_MATCH_ROAD_EFFECT_CHOICE_INVALID")
	var request_id := "road:%d:%d:%s" % [int(_state["day"]), int(_state["current_player_index"]), str(pending["function_id"])]
	var player := _current_player()
	var talent: Dictionary = _character_talent(str(player.get("player_id", "")))
	var selected_effect: Dictionary = _magic_event_service.effect(effect_id)
	var negate_negative_cash := bool(talent.get("negate_negative_cash_road_effect", false)) and str(selected_effect.get("kind", "")) == "CASH" and int(selected_effect.get("delta", 0)) < 0
	if str(selected_effect.get("kind","")) == "CARD":
		if not get_pending_card_grant().is_empty() or not _valid_grant_choice(discard_choice): return _reject("MAP_F_MATCH_ROAD_CARD_PENDING")
		var receipt := CardSupply.grant(_state,int(_state["current_player_index"]),"ROAD",1,[str(selected_effect["card_id"])],request_id,request_id)
		if not receipt.get("ok",false): return _reject("MAP_F_MATCH_ROAD_SUPPLY_INVALID")
		_state["pending_road_effect_visit"] = {"resolved":true}
		_state["last_road_effect"] = {"function_id":pending["function_id"],"effect_id":effect_id,"outcome":"PENDING" if int(receipt["queued"]) > 0 else "SHORTFALL","effect":selected_effect.duplicate(true),"queued":receipt["queued"],"shortfall":receipt["shortfall"]}
		var settled := _settle_grant_if_ready(discard_choice)
		if get_pending_card_grant().is_empty() and int(receipt["queued"]) > 0: _state["last_road_effect"]["outcome"] = "FORGONE" if discard_choice == "FORGO" else "COMMITTED"
		return settled
	var result: Dictionary = _magic_event_service.resolve(request_id, player, effect_id, discard_choice, negate_negative_cash)
	var outcome := str(result.get("outcome", ""))
	if outcome == "DISCARD_REQUIRED": return _reject("MAP_F_MATCH_ROAD_EFFECT_DISCARD_REQUIRED")
	if outcome not in ["COMMITTED", "FORGONE"]: return _reject("MAP_F_MATCH_ROAD_EFFECT_REJECTED")
	_state["players"][int(_state["current_player_index"])] = Dictionary(result["player"]).duplicate(true)
	_state["pending_road_effect_visit"] = {"resolved":true}
	_state["last_road_effect"] = {"function_id":str(pending["function_id"]), "effect_id":effect_id, "outcome":outcome, "effect":Dictionary(result.get("effect", {})).duplicate(true)}
	if bool(Dictionary(result.get("effect", {})).get("character_talent_negated", false)):
		_state["last_character_talent"] = {"player_id":str(player.get("player_id", "")), "trigger":"NEGATIVE_CASH_ROAD_EFFECT", "effect_id":effect_id}
	_last_error = ""
	return true

func pay_pending_standard_rent() -> bool:
	if not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_PENDING")
	var landing := get_pending_landing(); var offer := get_pending_standard_property_offer()
	if landing.is_empty() or str(offer.get("outcome", "")) != "RENT_DUE": return _reject("MAP_F_MATCH_RENT_NOT_PENDING")
	var payer_index := int(_state["current_player_index"]); var landlord_index := int(offer["landlord_id"])
	if landlord_index < 0 or landlord_index >= _state["players"].size(): return _reject("MAP_F_MATCH_RENT_LANDLORD_MISSING")
	var payer: Dictionary = _current_player(); var landlord: Dictionary = Dictionary(_state["players"][landlord_index]).duplicate(true); var due := int(offer["rent_due"])
	if bool(offer.get("team_rent_exempt", false)) or bool(offer.get("divine_rent_exempt", false)) or bool(offer.get("bare_land_no_rent",false)):
		if bool(offer.get("divine_rent_exempt", false)): _divine.notice(_state,payer_index,"RENT_WAIVED","秋栗到访：本次普通地产租金全免。",_divine_notice_key("rent"))
		return _finish_paid_rent()
	if int(payer["cash"]) >= due:
		payer["cash"] = int(payer["cash"]) - due; landlord["cash"] = int(landlord["cash"]) + due
		_state["players"][payer_index] = payer; _state["players"][landlord_index] = landlord
		_state["large_effect_state"] = Dictionary(offer.get("large_effect_state_after_rent", _state["large_effect_state"])).duplicate(true)
		_consume_next_standard_rent_bonus(landlord_index)
		return _finish_paid_rent()
	var owned: Array[String] = []
	for raw_id in _state["properties"]:
		if int(Dictionary(_state["properties"][raw_id]).get("owner_id", -1)) == payer_index: owned.append(str(raw_id))
	var transaction := RentBankruptcy.new(_graph)
	var request := {"landing_cell_id":str(landing["cell_id"]), "payer":{"player_id":payer_index,"cash":int(payer["cash"]),"bank":int(payer.get("deposit",0)),"hand":[],"property_ids":owned,"bankrupt":false}, "landlord":{"player_id":landlord_index,"cash":int(landlord["cash"]),"bank":int(landlord.get("deposit",0)),"bankrupt":false}, "runtime_properties":Dictionary(_state["properties"]).duplicate(true), "rent_due":due}
	if not transaction.resolve_unpaid_landlord_rent(request): return _reject(transaction.get_last_error())
	var result: Dictionary = transaction.snapshot(); var next_payer: Dictionary = payer.duplicate(true); var next_landlord: Dictionary = landlord.duplicate(true)
	next_payer["cash"] = int(result["payer"]["cash"]); next_payer["deposit"] = int(result["payer"]["bank"]); next_payer["bankrupt"] = true
	next_landlord["cash"] = int(result["landlord"]["cash"]); next_landlord["deposit"] = int(result["landlord"]["bank"])
	_state["players"][payer_index] = next_payer; _state["players"][landlord_index] = next_landlord; _state["properties"] = Dictionary(result["runtime_properties"]).duplicate(true)
	_state["control_state"]["players"][str(payer_index)] = ControlCards.empty_player()
	Mental.clear(_state,payer_index)
	CardSupply.discard_player(_state,payer_index,"bankrupt:%d:%d" % [int(_state["day"]),payer_index])
	var cleared_effects: Dictionary = _large_building_effects.clear_bankruptcy_effects(Dictionary(offer.get("large_effect_state_after_rent", _state["large_effect_state"])), payer_index, owned)
	if str(cleared_effects.get("outcome", "")) == "REJECTED": return _reject(str(cleared_effects.get("error", "MAP_F_MATCH_LARGE_EFFECT_BANKRUPTCY_CLEAR_INVALID")))
	_state["large_effect_state"] = Dictionary(cleared_effects["effect_state"]).duplicate(true)
	_consume_next_standard_rent_bonus(landlord_index)
	_state["pending_research_card_grants"] = Array(_state["pending_research_card_grants"]).filter(func(grant): return int(grant.get("player_id", -1)) != payer_index)
	if not _divine.retire_player(_state,payer_index): return _reject("MAP_F_MATCH_DIVINE_BANKRUPTCY_INVALID")
	return resolve_final_landing_without_effect()

func can_use_free_card_on_pending_rent() -> bool:
	var offer := get_pending_standard_property_offer()
	return not _mental_denies("denies_reaction") and not offer.is_empty() and str(offer.get("outcome", "")) == "RENT_DUE" and int(offer.get("rent_due", 0)) > 0 and not bool(offer.get("team_rent_exempt", false)) and "FREE" in Array(_current_player().get("hand", []))

func use_free_card_on_pending_rent() -> bool:
	if not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_PENDING")
	if not can_use_free_card_on_pending_rent(): return _reject("MAP_F_MATCH_FREE_CARD_NOT_AVAILABLE")
	var player := _current_player()
	_consume_current_card("FREE")
	if str(_character_talent(str(player.get("player_id", ""))).get("free_rent_grant", "")) == "REMOTE_DIE_IF_HAND_SPACE" and _grant_character_card_if_room("REMOTE_DIE"):
		_state["last_character_talent"] = {"player_id":str(player.get("player_id", "")), "trigger":"FREE_RENT", "card_id":"REMOTE_DIE"}
	return resolve_final_landing_without_effect()

## Later batches replace this handoff with property/service resolvers.
func resolve_final_landing_without_effect() -> bool:
	if not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_PENDING")
	if not _in_phase(PHASE_LANDING): return _reject("MAP_F_MATCH_LANDING_INVALID")
	if _mental_denies("denies_voluntary") and get_pending_magic_event().get("function_type") == "RANDOM_EVENT": return _reject("请先确认本次随机事件，不能跳过")
	if _mental_denies("denies_voluntary") and not bool(_state["mental_state"]["active_gate"].get("debt_paid",false)) and get_pending_standard_property_offer().get("outcome") == "RENT_DUE": return pay_pending_standard_rent()
	var landing: Dictionary = get_pending_landing()
	if landing.is_empty(): return _reject("MAP_F_MATCH_LANDING_EMPTY")
	if _movement != null:
		var player: Dictionary = _current_player(); var moved: Dictionary = _movement.snapshot()
		player["current_cell_id"] = str(moved["current_cell_id"]); player["previous_cell_id"] = str(moved["previous_cell_id"])
		_state["players"][int(_state["current_player_index"])] = player
	_state["pending_landing"] = landing
	if not _apply_divine_property_post(): return false
	if not _divine.end_gate(_state): return _reject("MAP_F_MATCH_DIVINE_GATE_END_INVALID")
	_state["divine_schedule"]["effect_runtime"]["landing_context"]={}
	Mental.finish_gate(_state)
	ControlCards.finish_gate(_state)
	_state["phase"] = PHASE_END
	_last_error = ""
	return true

func end_turn() -> bool:
	if not get_pending_card_grant().is_empty(): return _reject("MAP_F_MATCH_CARD_GRANT_PENDING")
	if not _in_phase(PHASE_END): return _reject("MAP_F_MATCH_NOT_END_TURN")
	var terminal_reason := _elimination_reason()
	if not terminal_reason.is_empty(): return _finish_match(terminal_reason)
	var next_index := int(_state["current_player_index"]) + 1
	# Eliminated seats take no turns, earn no effects and cannot buy property.
	while next_index < _state["players"].size() and bool(_state["players"][next_index]["bankrupt"]): next_index += 1
	if next_index >= _state["players"].size():
		_state["completed_days"] = int(_state["completed_days"]) + 1
		_apply_completed_day_interest()
		if int(_state["completed_days"]) >= int(_state["day_limit"]): return _finish_match("DAY_LIMIT")
		next_index = 0
		while bool(_state["players"][next_index]["bankrupt"]): next_index += 1
		_state["day"] = int(_state["completed_days"]) + 1
	_state["current_player_index"] = next_index
	_state["pending_landing"] = {}
	_state["pending_bank_visit"] = _bank_service.new_visit()
	_state["pending_card_shop_visit"] = {"bought":false,"purchase_count":0}
	_state["pending_road_effect_visit"] = {"resolved":false}
	_state["last_road_effect"] = {}
	_state["pending_card_action"] = {}
	_state["phase"] = PHASE_TURN_START
	if not _divine.tick_day(_state): return _reject("MAP_F_MATCH_DIVINE_SCHEDULE_INVALID")
	if not _apply_large_turn_start_effects(): return false
	_last_error = ""
	return true

func is_current_player_ai() -> bool:
	return not _state.is_empty() and bool(_current_player().get("is_ai", false))

func drive_current_ai_turn(action_budget: int = 64) -> bool:
	if not is_current_player_ai() or _local_ai == null: return _reject("MAP_F_AI_NOT_CURRENT")
	if action_budget < 1 or action_budget > 64: return _reject("MAP_F_AI_ACTION_BUDGET_INVALID")
	var initial_index := int(_state["current_player_index"]); var guard := 0
	while not _in_phase(PHASE_FINISHED) and int(_state["current_player_index"]) == initial_index and guard < action_budget:
		guard += 1
		var generic_grant := get_pending_card_grant()
		if not generic_grant.is_empty():
			var choice: String = _local_ai.choose_discard_or_forgo(generic_grant["hand"],generic_grant["card_id"],6)
			if not resolve_pending_card_grant(choice,str(generic_grant["grant_id"])): return false
			continue
		if _in_phase(PHASE_TURN_START):
			var research := get_pending_research_card_grant()
			if not research.is_empty():
				var research_discard: String = _local_ai.choose_discard_or_forgo(Array(research["hand"]), str(research["card_id"]), int(research["hand_limit"]))
				if not resolve_pending_research_card_grant(research_discard): return false
				continue
			var pending_action := get_pending_card_action()
			if not pending_action.is_empty():
				var action_type := str(pending_action.get("type", "")); var selected := ""
				if action_type == "DIE_CHOICE":
					if not choose_pending_card_die(_local_ai.choose_forced_die(str(pending_action["card_id"]), int(_state["seed"]), int(_state["day"]), initial_index, int(pending_action["min"]), int(pending_action["max"]))): return false
				elif action_type == "ESTATE_TARGET":
					var choice: String = _local_ai.choose_estate_target(str(pending_action["card_id"]),pending_action["targets"],str(pending_action["stage"]))
					if choice.is_empty():
						if not cancel_pending_card_action(): return false
					elif pending_action["stage"] == "OWN_PLOT":
						if not select_estate_swap_source(choice.trim_prefix("source:"),str(pending_action["command_id"])): return false
					elif not choose_estate_card_target(choice,str(pending_action["command_id"])): return false
				elif action_type == "UTILITY_TARGET":
					var choice: String = _local_ai.choose_utility_target(str(pending_action["card_id"]),Array(pending_action["targets"]))
					if choice.is_empty():
						if not cancel_pending_card_action(): return false
					elif not choose_utility_card_target(choice,str(pending_action["command_id"])): return false
				elif action_type == "CONTROL_TARGET":
					var target: int = _local_ai.choose_control_target(Array(pending_action["targets"]))
					if target < 0:
						if not cancel_pending_card_action(): return false
					elif not choose_control_card_target(target,str(pending_action["command_id"])): return false
				elif action_type == "SUPER_EDGE_CHOICE":
					var cells: Array = pending_action["cell_ids"]
					if cells.is_empty() or not choose_pending_super_edge(str(cells[0]),str(pending_action["command_id"])): return false
				elif action_type == "MACHINE_WORKER_TARGET":
					selected = _local_ai.choose_machine_worker_target(Array(pending_action["property_ids"]))
					if selected.is_empty() or not choose_machine_worker_target(selected): return _reject("MAP_F_AI_MACHINE_WORKER_TARGET_INVALID")
				elif action_type == "PORTAL_TARGET":
					selected = _local_ai.choose_portal_target(Array(pending_action["function_ids"]))
					if selected.is_empty() or not choose_portal_target(selected): return _reject("MAP_F_AI_PORTAL_TARGET_INVALID")
				else: return _reject("MAP_F_AI_CARD_ACTION_UNSUPPORTED")
				continue
			var turn_card_id: String = _local_ai.choose_turn_start_card(get_turn_start_card_options())
			if not turn_card_id.is_empty():
				if not begin_turn_start_card(turn_card_id): return false
				continue
			if not close_turn_start_card_window(): return false
		elif _in_phase(PHASE_ROLL):
			var forced_die := int(Dictionary(_state.get("card_effect_state", {})).get("forced_die", 0))
			var ai_steps: int = forced_die if forced_die > 0 else int(_local_ai.choose_die(int(_state["seed"]), int(_state["day"]), initial_index))
			if not roll_die(ai_steps): return false
		elif _in_phase(PHASE_ROUTE):
			var route: String = _local_ai.choose_route(get_route_options())
			if route.is_empty() or not choose_route(route): return _reject("MAP_F_AI_ROUTE_INVALID")
		elif _in_phase(PHASE_LANDING):
			var standard := get_pending_standard_property_offer()
			if not standard.is_empty():
				if str(standard.get("outcome", "")) == "RENT_DUE":
					if can_use_free_card_on_pending_rent():
						if not use_free_card_on_pending_rent(): return false
					elif not pay_pending_standard_rent(): return false
				else:
					if not resolve_pending_standard_property(_local_ai.buy_or_upgrade(int(_current_player()["cash"]), standard)): return false
				continue
			var large := get_pending_large_property_offer()
			if not large.is_empty():
				var large_outcome := str(large.get("outcome", ""))
				if large_outcome == "BUY_AND_BUILD_OFFER":
					if int(_current_player()["cash"]) >= int(large["total_price"]):
						if not resolve_pending_large_property("BUY_AND_BUILD_CONFIRM", _local_ai.choose_large_type(Array(large["available_types"]))): return false
					else: if not resolve_pending_large_property("CANCEL"): return false
				elif large_outcome == "RECLAIM_OFFER":
					if int(_current_player()["cash"]) >= int(large["price"]):
						if not resolve_pending_large_property("RECLAIM_CONFIRM"): return false
					else: if not resolve_pending_large_property("CANCEL"): return false
				elif large_outcome == "UPGRADE_OFFER":
					if not resolve_pending_large_property(_local_ai.buy_or_upgrade(int(_current_player()["cash"]), large)): return false
				else: if not resolve_final_landing_without_effect(): return false
				continue
			if not get_pending_bank_visit().is_empty():
				if not leave_pending_bank(): return false
				continue
			if not get_pending_card_shop().is_empty():
				var shop := get_pending_card_shop(); shop["offers"] = Array(shop["offers"]).filter(func(card): return int(shop["stock"].get(card,0)) > 0); var purchase: Dictionary = _local_ai.choose_card_shop_purchase(int(_current_player()["cash"]), Array(shop["offers"]), Dictionary(shop["prices"]), Array(shop["hand"]), int(shop["hand_limit"]))
				if not purchase.is_empty() and not buy_pending_card(str(purchase["card_id"]), str(purchase["discard_choice"])): return false
				if not get_pending_card_grant().is_empty(): continue
				if not leave_pending_card_shop(): return false
				continue
			var road_effect := get_pending_magic_event()
			if not road_effect.is_empty():
				var effect_id: String = _local_ai.choose_magic_effect(Array(road_effect["choices"]))
				var magic_discard: String = _local_ai.choose_discard_or_forgo(Array(road_effect["hand"]), "", int(road_effect["hand_limit"]))
				if effect_id.is_empty() or not resolve_pending_magic_event(effect_id, magic_discard): return false
				continue
			if not resolve_final_landing_without_effect(): return false
		elif _in_phase(PHASE_END):
			if not end_turn(): return false
		else: return _reject("MAP_F_AI_PHASE_INVALID")
	if guard >= 64 and not _in_phase(PHASE_FINISHED) and int(_state["current_player_index"]) == initial_index: return _reject("MAP_F_AI_GUARD_EXCEEDED")
	_last_error = ""
	return true

func _apply_large_turn_start_effects() -> bool:
	if _state.is_empty(): return _reject("MAP_F_MATCH_LARGE_EFFECT_STATE_EMPTY")
	var player: Dictionary = _current_player()
	var cash_before := int(player["cash"]); var deposit_before := int(player["deposit"])
	var progress_before: Dictionary = _state["large_effect_state"]["research_turns_by_property"].duplicate(true)
	var result: Dictionary = _large_building_effects.apply_turn_start(Dictionary(_state["properties"]), Dictionary(_state["large_effect_state"]), int(_state["current_player_index"]), int(player["cash"]))
	if str(result.get("outcome", "")) == "REJECTED": return _reject(str(result.get("error", "MAP_F_MATCH_LARGE_EFFECT_TURN_START_INVALID")))
	player["cash"] = int(result["cash"])
	_state["players"][int(_state["current_player_index"])] = player
	_state["large_effect_state"] = Dictionary(result["effect_state"]).duplicate(true)
	var issued: Dictionary = {}
	for raw_grant in Array(result.get("card_grants", [])):
		var source_id := str(raw_grant["source_property_id"])
		var level := int(_state["properties"][source_id]["building_state"].get("level",1))
		var eligible: Array = CardSupply.research_eligible(level)
		var token := "research:%d:%d:%s" % [int(_state["day"]),int(_state["current_player_index"]),source_id]
		var receipt := CardSupply.grant(_state,int(_state["current_player_index"]),"RESEARCH:"+source_id,1,eligible,token)
		issued[source_id] = {"grant_id":token,"recorded":bool(receipt.get("ok",false)),"requested":int(receipt.get("requested",0)),"queued":int(receipt.get("queued",0)),"shortfall":int(receipt.get("shortfall",0))}
	_state["pending_research_card_grants"] = []
	_record_turn_income(result,cash_before,deposit_before,progress_before,issued)
	return true

func _record_turn_income(result: Dictionary, cash_before: int, deposit_before: int, progress_before: Dictionary, issued: Dictionary) -> void:
	var seat := int(_state["current_player_index"]); var energy: Array = []; var research: Array = []; var energy_sum := 0
	var progress: Dictionary = result["effect_state"]["research_turns_by_property"]
	var threshold := int(_rules.get_rules()["large_property"]["effects"]["RESEARCH_INSTITUTE"]["own_turns_per_card"])
	var ids: Array = _state["properties"].keys(); ids.sort()
	for id in ids:
		var property: Dictionary = _state["properties"][id]; var building: Dictionary = property.get("building_state",{})
		if int(property.get("owner_id",-1)) != seat: continue
		if building.get("type") == "ENERGY_CENTER":
			# This service is pure: it returns copied inputs and issues no money or
			# cards. Audit each source through the same resolver, then reconcile
			# against the one aggregate result actually committed above.
			var single: Dictionary = {}; single[id] = property
			var component: Dictionary = _large_building_effects.apply_turn_start(single,_large_building_effects.empty_state(),seat,0)
			var amount := int(component.get("energy_grant",0))
			if amount > 0:
				energy.append({"property_id":id,"level":int(building["level"]),"amount":amount}); energy_sum += amount
		elif building.get("type") == "RESEARCH_INSTITUTE" and progress.has(id):
			var row := {"property_id":id,"level":int(building["level"]),"progress_before":int(progress_before.get(id,0)),"progress_after":int(progress[id]),"threshold":threshold,"due":issued.has(id),"recorded":true,"grant_id":"","requested":0,"queued":0,"shortfall":0}
			if issued.has(id): row.merge(issued[id],true)
			research.append(row)
	if energy.is_empty() and research.is_empty() and int(result.get("energy_grant",0)) == 0: return
	var verified := energy_sum == int(result["energy_grant"]) and int(result["cash"])-cash_before == int(result["energy_grant"])
	if not verified: energy.clear() # Never invent a per-source allocation.
	_turn_income_seq += 1
	_turn_income_results.append({"id":_turn_income_seq,"kind":"OWNER_TURN_INCOME","day":int(_state["day"]),"seat":seat,"player_id":str(_current_player()["player_id"]),"cash_before":cash_before,"cash_after":int(result["cash"]),"deposit_before":deposit_before,"deposit_after":int(_current_player()["deposit"]),"total_energy":int(result["energy_grant"]),"energy_sources_verified":verified,"energy_sources":energy,"research_sources":research})
	while _turn_income_results.size() > 64: _turn_income_results.pop_front()

func _apply_completed_day_interest() -> void:
	var sources: Array[Dictionary] = []
	var total_interest := 0
	for index in range(_state["players"].size()):
		var player: Dictionary = Dictionary(_state["players"][index]).duplicate(true)
		if bool(player.get("bankrupt", false)): continue
		var result: Dictionary = _bank_service.apply_interest(player, int(_state["completed_days"]))
		if str(result.get("outcome", "")) == "INTEREST_APPLIED":
			_state["players"][index] = Dictionary(result["player"]).duplicate(true)
			var interest := int(result["interest"])
			total_interest += interest
			sources.append({"seat":index,"player_id":str(player["player_id"]),"deposit_before":int(player["deposit"]),"deposit_after":int(result["player"]["deposit"]),"interest":interest})
	# A zero-income day needs no interruption. Keep zero rows in positive batches
	# so the public statement covers every surviving seat in that same settlement.
	if total_interest <= 0: return
	_day_close_seq += 1
	_day_close_results.append({"id":_day_close_seq,"kind":"DAY_CLOSE_INTEREST","completed_day":int(_state["completed_days"]),"total_interest":total_interest,"sources":sources})
	while _day_close_results.size() > 64: _day_close_results.pop_front()

func _active_player_count() -> int:
	var count := 0
	for player in _state["players"]:
		if not bool(Dictionary(player).get("bankrupt", false)): count += 1
	return count

func same_team(left_player_index: int, right_player_index: int) -> bool:
	return TeamRules.same_team(_state, left_player_index, right_player_index)

func _elimination_reason() -> String:
	if _active_player_count() == 0: return "ALL_BANKRUPT"
	if str(_state.get("match_mode", "FFA")) == "TEAM_2V2":
		if TeamRules.active_team_ids(_state).size() == 1: return "LAST_TEAM_STANDING"
	elif _active_player_count() == 1: return "LAST_SURVIVOR"
	return ""

func _finish_match(reason := "") -> bool:
	var results: Array[Dictionary] = []
	for index in range(_state["players"].size()):
		var player: Dictionary = Dictionary(_state["players"][index])
		results.append({"player_index":index, "player_id":str(player["player_id"]), "bankrupt":bool(player["bankrupt"]), "score":_score_player(index)})
	results.sort_custom(func(left, right): return int(left["score"]) > int(right["score"]) or (int(left["score"]) == int(right["score"]) and int(left["player_index"]) < int(right["player_index"])))
	var previous_score := -1; var rank := 0
	for position in range(results.size()):
		if int(results[position]["score"]) != previous_score: rank = position + 1; previous_score = int(results[position]["score"])
		results[position]["rank"] = rank
	var active_count := _active_player_count(); var winners: Array[int] = []
	if active_count > 0 and not results.is_empty():
		var leading_score := int(results[0]["score"])
		for result in results:
			if not bool(result["bankrupt"]) and int(result["score"]) == leading_score: winners.append(int(result["player_index"]))
	var resolved_reason := "ALL_BANKRUPT" if active_count == 0 else reason
	_state["results"] = results; _state["result_summary"] = {"reason":resolved_reason, "all_bankrupt":active_count == 0, "winner_player_indices":winners}; _state["phase"] = PHASE_FINISHED; _state["pending_landing"] = {}; _state["pending_bank_visit"] = _bank_service.new_visit(); _state["pending_road_effect_visit"] = {"resolved":false}; _state["pending_card_action"] = {}; _last_error = ""
	_state["result_summary"]["match_mode"] = str(_state.get("match_mode", "FFA"))
	_state["result_summary"]["team_results"] = []; _state["result_summary"]["winner_team_ids"] = []
	if str(_state.get("match_mode", "FFA")) == "TEAM_2V2":
		_state["result_summary"].merge(TeamRules.summarize(_state, results, resolved_reason), true)
	return true

func _score_player(player_index: int) -> int:
	var player: Dictionary = Dictionary(_state["players"][player_index])
	var score := int(player["cash"]) + int(player["deposit"])
	for raw_property_id in _state["properties"]:
		var property_id := str(raw_property_id); var property_state: Dictionary = Dictionary(_state["properties"][raw_property_id])
		if int(property_state.get("owner_id", -1)) != player_index: continue
		var catalog: Dictionary = _graph.get_property(property_id); var building: Dictionary = Dictionary(property_state.get("building_state", {})); var level := int(building.get("level", 0))
		if str(catalog.get("size", "")) == "STANDARD":
			var tier: String = _property_resolver.tier_for_property_id(property_id); var table: Dictionary = Dictionary(Dictionary(_rules.get_rules()["standard_property"])["tiers"][tier])
			score += int(table["purchase"])
			for upgrade_index in range(max(level - 1, 0)): score += int(Array(table["upgrade"])[upgrade_index])
		elif str(catalog.get("size", "")) == "LARGE_TWO_TILE":
			var large: Dictionary = Dictionary(_rules.get_rules()["large_property"]); score += int(large["purchase"]) + (int(large["build"]) if level>0 else 0)
			for upgrade_index in range(max(level - 1, 0)): score += int(Array(large["upgrade"])[upgrade_index])
	return score

func _advance_movement_phase() -> bool:
	var automatic := _mental_denies("auto_route"); var full_path: Array[String] = []; var guard := 0
	while guard < 14:
		guard += 1
		var path: Array[String] = _movement.get_visual_path()
		if full_path.is_empty(): full_path.assign(path)
		else: full_path.append_array(path.slice(1))
		for index in range(1,path.size()):
			if not _divine.contact(_state,path[index]): return _reject("MAP_F_MATCH_DIVINE_CONTACT_INVALID")
			var function_data: Dictionary = _graph.get_function_at_landing(path[index])
			if str(function_data.get("type","")) == "START": _state["players"][int(_state["current_player_index"])]["cash"] += int(Dictionary(_rules.get_rules().get("spawn",{})).get("normal_die_pass_start_grant",0))
		if automatic and _movement.is_waiting_for_route():
			var selected := Mental.choose_route(_state,_graph,_movement)
			if selected.is_empty() or not _movement.choose_route(selected): return _reject("梦游自动道路无效")
			continue
		break
	if automatic: _state["mental_state"]["visual_path"] = full_path
	if _movement.is_waiting_for_route(): _state["phase"] = PHASE_ROUTE
	elif _movement.is_landed(): _state["phase"] = PHASE_LANDING
	else: return _reject("MAP_F_MATCH_MOVEMENT_PHASE_INVALID")
	if _in_phase(PHASE_LANDING):
		_divine_landing_feedback()
		_mental_landing_feedback()
	_last_error = ""
	return true

func _ready_to_start() -> bool:
	return _graph != null and _graph.is_valid() and _rules != null and _rules.is_valid()

func _valid_property_economy(candidate: Dictionary, large_limit: int) -> bool:
	var properties: Variant = candidate.get("properties")
	if not properties is Dictionary: return false
	var rules: Dictionary = _rules.get_rules()
	for id in properties:
		if not id is String or not properties[id] is Dictionary: return false
		var p: Dictionary = properties[id]; var catalog: Dictionary = _graph.get_property(id)
		if catalog.is_empty() or not p.get("owner_id") is int or p["owner_id"] < -1 or p["owner_id"] > 3 or not p.get("building_state") is Dictionary: return false
		var b: Dictionary = p["building_state"]
		if not b.is_empty():
			if not b.get("level") is int or b["level"] < 1: return false
			if catalog["size"] == "STANDARD":
				if b.get("kind") != "STANDARD_OUTPOST" or b.get("tier") != _property_resolver.tier_for_property_id(id) or b["level"] > int(rules["standard_property"]["max_level"]): return false
			elif b.get("kind") != "LARGE_SITE" or b.get("type") not in rules["large_property"]["available_types"] or b["level"] > large_limit: return false
		if not DivineProperty.valid_basis(p): return false
	var effects: Variant = candidate.get("large_effect_state")
	if not effects is Dictionary or not effects.get("research_turns_by_property") is Dictionary or not effects.get("park_next_rent_discount_by_player") is Dictionary: return false
	for id in effects["research_turns_by_property"]:
		var count: Variant = effects["research_turns_by_property"][id]
		if not id is String or not properties.has(id) or not count is int or count < 0 or count >= int(rules["large_property"]["effects"]["RESEARCH_INSTITUTE"]["own_turns_per_card"]): return false
		var p: Dictionary = properties[id]
		if p["owner_id"] < 0 or p["building_state"].get("type") != "RESEARCH_INSTITUTE": return false
	for seat in effects["park_next_rent_discount_by_player"]:
		var discount: Variant = effects["park_next_rent_discount_by_player"][seat]
		if seat not in ["0","1","2","3"] or not discount is int or discount < 0 or discount > 100: return false
	return true

func _valid_restored_state(candidate: Dictionary) -> bool:
	if not TeamRules.valid_assignment(candidate.get("match_mode"), candidate.get("team_ids")): return false
	for field in ["seed", "current_player_index", "day", "completed_days", "day_limit", "random_roll_index"]:
		if not candidate.get(field, null) is int: return false
	var presets: Dictionary = _rules.get_rules().get("presets", {})
	if not candidate.get("preset", null) is String or not presets.has(candidate["preset"]): return false
	if int(candidate["day_limit"]) != int(presets[candidate["preset"]]["day_limit"]): return false
	if int(candidate["day"]) != int(candidate["completed_days"]) + 1 or int(candidate["completed_days"]) >= int(candidate["day_limit"]): return false
	if str(candidate.get("phase", "")) not in [PHASE_ROLL,PHASE_END,PHASE_LANDING] or not candidate.get("players", null) is Array or Array(candidate["players"]).size() != 4 or not candidate.get("properties", null) is Dictionary: return false
	if _layout_contract == null or not bool(_layout_contract.validate_current_properties(candidate["properties"]).get("valid", false)): return false
	if int(candidate.get("current_player_index", -1)) < 0 or int(candidate.get("current_player_index", -1)) >= 4 or int(candidate.get("day", 0)) < 1 or int(candidate.get("completed_days", -1)) < 0 or int(candidate.get("day_limit", 0)) < 1: return false
	if not _has_valid_random_roll_index(candidate): return false
	if not candidate.get("pending_landing", null) is Dictionary or not candidate.get("large_effect_state", null) is Dictionary or not candidate.get("pending_research_card_grants", null) is Array or not candidate.get("pending_bank_visit", null) is Dictionary or not candidate.get("pending_card_shop_visit", null) is Dictionary or not candidate.get("pending_road_effect_visit", null) is Dictionary or not candidate.get("last_road_effect", null) is Dictionary or not candidate.get("pending_card_action", null) is Dictionary or not candidate.get("card_effect_state", null) is Dictionary or not candidate.get("last_character_talent", null) is Dictionary or not candidate.get("results", null) is Array or not candidate.get("result_summary", null) is Dictionary: return false
	var restored_ids: Array[String] = []
	for player_raw in Array(candidate["players"]):
		if not player_raw is Dictionary: return false
		var player: Dictionary = player_raw
		if not player.get("cash", null) is int or not player.get("deposit", null) is int: return false
		if not player.get("player_id", null) is String or int(player.get("cash", -1)) < 0 or int(player.get("deposit", -1)) < 0 or not player.get("bankrupt", null) is bool or not player.get("is_ai", null) is bool: return false
		if not player.get("seat_color", null) is String or not Color.html_is_valid(str(player.get("seat_color", ""))): return false
		restored_ids.append(str(player["player_id"]))
		if _graph.get_cell(str(player.get("current_cell_id", ""))).is_empty() or _graph.get_cell(str(player.get("previous_cell_id", ""))).is_empty(): return false
	if _duplicate_or_empty(restored_ids): return false
	for property_id in Dictionary(candidate["properties"]):
		if not property_id is String: return false
		if _graph.get_property(str(property_id)).is_empty() or not Dictionary(candidate["properties"])[property_id] is Dictionary: return false
		if not DivineProperty.valid_basis(candidate["properties"][property_id]): return false
	return true

func get_player_divine_profile(player_index: int) -> String:
	return _divine.profile(_state,player_index) if _divine != null and not _state.is_empty() else ""

func get_divine_events_after(last_seen_id: int) -> Array:
	return Array(_state.get("divine_events",[])).filter(func(event): return int(event["id"]) > last_seen_id).duplicate(true)

func is_pending_function_divine_blocked() -> bool:
	if _state.is_empty() or get_player_divine_profile(int(_state["current_player_index"])) != "FEROCITY": return false
	var landing := get_pending_landing()
	return str(Dictionary(landing.get("function",{})).get("type","")) in ["BANK","CARD_SHOP","MAGIC_HOUSE","RANDOM_EVENT"]

func _divine_notice_key(kind: String) -> String:
	return "%s:%d:%d:%s" % [kind,int(_state["day"]),int(_state["current_player_index"]),str(get_pending_landing().get("cell_id",""))]

func _divine_landing_feedback() -> void:
	var seat := int(_state["current_player_index"])
	var landing := get_pending_landing()
	var runtime: Dictionary=_state["divine_schedule"]["effect_runtime"]
	if runtime["landing_context"].is_empty() and str(landing.get("kind",""))=="PROPERTY":
		var catalog: Dictionary=landing["property"]; var id := str(catalog["property_id"])
		runtime["landing_context"]={"property_id":id,"owner_at_landing":int(_state["properties"][id]["owner_id"]),"profile_id":get_player_divine_profile(seat),"entity_id":str(_divine.attached(_state,seat).get("entity_id","")),"size":str(catalog["size"]),"tier":_property_resolver.tier_for_property_id(id),"slot_key":"property-post:%d" % int(_state["divine_schedule"]["command_seq"])}
	if is_pending_function_divine_blocked():
		_divine.notice(_state,seat,"FUNCTION_BLOCKED","洛茜到访：本次设施/道路事件已屏蔽，不发放奖励，也不触发离店天赋。",_divine_notice_key("function"))
	var standard := get_pending_standard_property_offer()
	if bool(standard.get("divine_build_blocked",false)):
		_divine.notice(_state,seat,"BUILD_BLOCKED","伊冯到访：本次自有普通地产的自愿升级已屏蔽；购买新地不受影响。",_divine_notice_key("build"))

func _seat_color_for_index(player_colors: Array[String], index: int) -> String:
	var fallback := str(DEFAULT_SEAT_COLORS[index % DEFAULT_SEAT_COLORS.size()])
	var value := str(player_colors[index]) if index >= 0 and index < player_colors.size() else fallback
	return Color.from_string(value, Color.from_string(fallback, Color.WHITE)).to_html(false)

func _active_card_uses() -> int:
	var runtime: Dictionary=_state["divine_schedule"]["effect_runtime"]
	var key := "%d:%d" % [int(_state["day"]),int(_state["current_player_index"])]
	return int(runtime["active_used"]) if runtime["active_turn_key"]==key else 0

func _active_card_fizzles(card_id: String) -> bool:
	var runtime: Dictionary=_state["divine_schedule"]["effect_runtime"]
	var key := "%d:%d" % [int(_state["day"]),int(_state["current_player_index"])]
	if runtime["active_turn_key"]!=key: runtime["active_turn_key"]=key; runtime["active_used"]=0
	runtime["active_used"]+=1
	if get_player_divine_profile(int(_state["current_player_index"]))!="CONFUSION": return false
	var rng := RandomNumberGenerator.new(); rng.seed=int(_state["seed"])+19331+int(runtime["fizzle_index"])*7919
	runtime["fizzle_index"]+=1
	if rng.randi_range(0,3)!=0: return false
	_consume_current_card(card_id); _state["pending_card_action"]={}
	_divine.notice(_state,int(_state["current_player_index"]),"CARD_FIZZLED","萤石到访：本次主动卡失败，仅消耗该牌与一次主动额度。","fizzle:%d" % int(runtime["fizzle_index"]),{"card_result":{"card_id":card_id,"outcome":"FIZZLED"},"effects_applied":true})
	_last_error=""
	return true

func _divine_heading_plan(move_kind: String) -> Dictionary:
	if get_player_divine_profile(int(_state["current_player_index"]))!="CONFUSION" or move_kind not in ["NORMAL","REMOTE_DIE"]: return {}
	var player := _current_player(); var cell := str(player["current_cell_id"]); var ingress_by_next := {}
	for previous in _graph.get_allowed_neighbors(cell):
		for next in _graph.get_next_cells(cell,previous):
			if not ingress_by_next.has(next): ingress_by_next[next]=previous
	var choices: Array=ingress_by_next.keys(); choices.sort()
	if choices.is_empty(): return {}
	var rng := RandomNumberGenerator.new(); rng.seed=int(_state["seed"])+8171+int(_state["divine_schedule"]["effect_runtime"]["heading_index"])*104729
	var next := str(choices[rng.randi_range(0,choices.size()-1)])
	return {"next_cell_id":next,"previous_cell_id":ingress_by_next[next]}

func _build_owned_empty_property(landing: Dictionary, offer: Dictionary, selected_type: String, large: bool) -> bool:
	var catalog: Dictionary=landing["property"]; var id := str(catalog["property_id"])
	var cost := int(offer.get("total_price",offer.get("price",0))); var seat := int(_state["current_player_index"])
	if cost<=0 or int(_state["players"][seat]["cash"])<cost: return _reject("MAP_F_MATCH_EMPTY_BUILD_CASH_INVALID")
	if large and selected_type not in Array(offer.get("available_types",[])): return _reject("MAP_F_MATCH_EMPTY_BUILD_TYPE_INVALID")
	var runtime: Dictionary=_state["properties"][id].duplicate(true)
	if int(runtime["owner_id"])!=seat or int(runtime["building_state"].get("level",0))!=0: return _reject("MAP_F_MATCH_EMPTY_BUILD_STATE_INVALID")
	var basis := DivineProperty.basis_of(runtime); basis["layers"].append(cost)
	runtime["investment_basis"]=basis
	runtime["building_state"]={"kind":"LARGE_SITE","type":selected_type,"level":1} if large else {"kind":"STANDARD_OUTPOST","tier":_property_resolver.tier_for_property_id(id),"level":1}
	_state["properties"][id]=runtime; _state["players"][seat]["cash"]-=cost
	if large:
		var effects: Dictionary=_large_building_effects.apply_property_commit(id,runtime,_state["large_effect_state"])
		if effects.get("outcome")=="REJECTED": return _reject("MAP_F_MATCH_EMPTY_BUILD_EFFECT_INVALID")
		_state["large_effect_state"]=effects["effect_state"]
	return resolve_final_landing_without_effect()

func _apply_divine_property_post() -> bool:
	var context: Dictionary=_state["divine_schedule"]["effect_runtime"]["landing_context"]
	if context.is_empty(): return true
	var slot := str(context["slot_key"])
	if _state["divine_schedule"]["notices"].has(slot): return true
	var seat := int(_state["current_player_index"])
	if _state["players"][seat]["bankrupt"] or str(_divine.attached(_state,seat).get("entity_id",""))!=str(context["entity_id"]):
		_state["divine_schedule"]["notices"][slot]=true; return true
	var result := DivineProperty.apply(_state,context,_rules.get_rules())
	if not bool(result.get("changed",false)):
		_state["divine_schedule"]["notices"][slot]=true; return true
	if int(result.get("new_park_level",0))>0:
		var id := str(context["property_id"]); var effects: Dictionary=_large_building_effects.apply_property_commit(id,_state["properties"][id],_state["large_effect_state"])
		if effects.get("outcome")=="REJECTED": return _reject("MAP_F_MATCH_DIVINE_PARK_INVALID")
		_state["large_effect_state"]=effects["effect_state"]
	var descriptions := {"FORTUNE":"大潘到访：落地前已有的己方地产免费增加一层。","ANGEL":"艾尔黛拉到访：落地前已有主地产免费增加一层。","DEMON":"莱万汀到访：原费用结清后，当前建筑减少一层；地权保留。","LAND":"汤汤到访：原费用结清且角色存活，免费接管非己方地权；建筑保留。"}
	_divine.notice(_state,seat,"PROPERTY_EFFECT",str(descriptions.get(context["profile_id"],"处理完租金后已处理。")),slot,{"property_changes":result["property_changes"],"effects_applied":true})
	return true

func preview_divine_selection_range(range_kind: String, base_edges: int, candidate_cell_ids: Array[String]) -> Dictionary:
	if _state.is_empty() or base_edges<0 or base_edges>334 or range_kind not in ["FINITE_SELECTION","SELF","GLOBAL","NEAREST_SEARCH"]: return {"ok":false,"error":"RANGE_CONTRACT_INVALID"}
	var seat := int(_state["current_player_index"]); var source := str(_state["players"][seat]["current_cell_id"])
	var bonus := 3 if range_kind=="FINITE_SELECTION" and get_player_divine_profile(seat)=="MARTIAL" else 0
	var effective := mini(334,base_edges+bonus); var distances := {source:0}; var queue: Array[String]=[source]; var cursor := 0
	while cursor<queue.size():
		var cell := queue[cursor]; cursor+=1
		if int(distances[cell])>=effective: continue
		for next in _graph.get_allowed_neighbors(cell):
			if not distances.has(next): distances[next]=int(distances[cell])+1; queue.append(next)
	var targets: Array[String]=[]
	for cell in candidate_cell_ids:
		if not bool(_graph.get_cell(cell).get("walkable",false)) or cell in targets: continue
		if range_kind=="FINITE_SELECTION" and not distances.has(cell): continue
		if range_kind=="SELF" and cell!=source: continue
		targets.append(cell)
	targets.sort()
	return {"ok":true,"effect_status":"IMPLEMENTED","binding_status":"CONTROL_CARDS_BOUND","range_kind":range_kind,"base_edges":base_edges,"effective_edges":effective,"bonus_edges":bonus,"candidate_count":targets.size(),"targets":targets}

func _ensure_player_seat_colors(candidate: Dictionary) -> void:
	var raw_players: Variant = candidate.get("players", [])
	if not raw_players is Array:
		return
	var players: Array = raw_players
	for index in range(players.size()):
		if not players[index] is Dictionary:
			continue
		var player: Dictionary = Dictionary(players[index]).duplicate(true)
		player["seat_color"] = _seat_color_for_index([str(player.get("seat_color", ""))], 0) if Color.html_is_valid(str(player.get("seat_color", ""))) else _seat_color_for_index([], index)
		players[index] = player
	candidate["players"] = players

func _has_unresolved_roll_choice() -> bool:
	if not get_pending_card_grant().is_empty(): return true
	if not Dictionary(_state.get("pending_card_action", {})).is_empty(): return true
	for grant in Array(_state.get("pending_research_card_grants", [])):
		if grant is Dictionary and int(grant.get("player_id", -1)) == int(_state.get("current_player_index", -2)): return true
	return false

func _has_valid_random_roll_index(candidate: Dictionary) -> bool:
	var value: Variant = candidate.get("random_roll_index", null)
	if typeof(value) == TYPE_INT: return int(value) >= 0 and int(value) <= 1000000
	# JSON readers may materialize whole numbers as floats. Accept only exact,
	# non-negative integral values; strings, fractions and negative values remain
	# invalid so restore cannot silently coerce a malformed counter.
	if typeof(value) != TYPE_FLOAT: return false
	var number := float(value)
	return number >= 0.0 and number <= 1000000.0 and is_finite(number) and floor(number) == number

func _saved_numbers_are_integral(value: Variant) -> bool:
	if typeof(value) in [TYPE_INT, TYPE_FLOAT]:
		var number := float(value)
		return is_finite(number) and abs(number) <= 9007199254740991.0 and floor(number) == number
	if value is Array:
		for item in value:
			if not _saved_numbers_are_integral(item): return false
	elif value is Dictionary:
		for item in value.values():
			if not _saved_numbers_are_integral(item): return false
	return true

func _normalize_saved_numbers(value: Variant) -> Variant:
	if typeof(value) == TYPE_FLOAT: return int(value)
	if value is Array:
		var normalized: Array = []
		for item in value: normalized.append(_normalize_saved_numbers(item))
		return normalized
	if value is Dictionary:
		var normalized: Dictionary = {}
		for key in value: normalized[key] = _normalize_saved_numbers(value[key])
		return normalized
	return value

func _draw_persisted_player_die(seed: int, roll_index: int) -> int:
	var rng := RandomNumberGenerator.new()
	# Constant-time reconstruction; never loop over an untrusted save counter.
	rng.seed = ("%d:human-die:%d" % [seed, roll_index]).hash()
	return rng.randi_range(1, 6)

func _in_phase(phase: String) -> bool:
	return not _state.is_empty() and str(_state.get("phase", "")) == phase

func _current_player() -> Dictionary:
	return Dictionary(_state["players"][int(_state["current_player_index"])]).duplicate(true)

func _character_talent(player_id: String) -> Dictionary:
	return Dictionary(Dictionary(_rules.get_rules().get("character_talents", {})).get(player_id, {})).duplicate(true)

func _character_talent_percent(player_id: String, key: String, fallback: int) -> int:
	var value := int(_character_talent(player_id).get(key, fallback))
	return value if value >= 1 and value <= 200 else fallback

func _deterministic_character_starter_card(player_id: String, trigger: String) -> String:
	var choices: Array = Array(Dictionary(_rules.get_rules().get("starter_cards", {})).get("research_grant_allowed_ids", []))
	if choices.is_empty(): return ""
	return str(choices[posmod(int(_state.get("seed", 0)) + int(_state.get("day", 0)) * 43 + player_id.hash() + trigger.hash(), choices.size())])

func _grant_character_card_if_room(card_id: String) -> bool:
	var token := "talent:%d:%d:%s" % [int(_state["day"]),int(_state["current_player_index"]),card_id]
	var eligible: Array = [card_id] if not card_id.is_empty() else CardSupply.ENABLED.duplicate()
	var received := CardSupply.grant(_state,int(_state["current_player_index"]),"TALENT",1,eligible,token,_card_root(),true)
	if not received.get("ok",false) or int(received.get("queued",0)) == 0: return false
	return _settle_grant_if_ready("")

func _card_play_config(card_id: String) -> Dictionary:
	if card_id in EstateCards.CARDS: return {"timing":"TURN_START","kind":"ESTATE_TARGET"}
	if card_id in UtilityCards.CARDS: return {"timing":"TURN_START","kind":"UTILITY_TARGET"}
	if card_id in ControlCards.CARDS: return {"timing":"TURN_START","kind":"CONTROL_TARGET"}
	return Dictionary(Dictionary(Dictionary(_rules.get_rules().get("starter_cards", {})).get("play", {})).get(card_id, {})).duplicate(true)

func _consume_current_card(card_id: String) -> void:
	var player := _current_player()
	var index: int = player["hand"].find(card_id)
	if index >= 0:
		_state["card_supply"]["consume_seq"] = int(_state["card_supply"].get("consume_seq",0))+1
		_state["card_supply"]["last_consume_root"] = "consume:%d" % int(_state["card_supply"]["consume_seq"])
		CardSupply.discard(_state,int(_state["current_player_index"]),str(player["hand_instance_ids"][index]),_card_root())

func _consume_next_standard_rent_bonus(landlord_index: int) -> void:
	var effects: Dictionary = Dictionary(_state.get("card_effect_state", {})); var bonuses: Dictionary = Dictionary(effects.get("next_standard_rent_bonus_by_player", {})).duplicate(true)
	if int(bonuses.get(str(landlord_index), 0)) > 0: bonuses.erase(str(landlord_index))
	effects["next_standard_rent_bonus_by_player"] = bonuses; _state["card_effect_state"] = effects

func _ceil_percent(amount: int, percentage: int) -> int:
	return int((amount * percentage + 99) / 100)

func _duplicate_or_empty(values: Array[String]) -> bool:
	var seen: Dictionary = {}
	for value in values:
		if value.is_empty() or seen.has(value): return true
		seen[value] = true
	return false

func _reject(message: String) -> bool:
	_last_error = message
	return false



func get_player_control_status(seat: int) -> Dictionary:
	return ControlCards.status(_state,seat)

func get_control_events_after(last_seen_id: int) -> Array:
	return Array(_state.get("control_state",{}).get("events",[])).filter(func(e): return int(e["id"]) > last_seen_id).duplicate(true)

func get_control_card_targets(card_id: String) -> Array:
	var targets: Array = []
	if _state.is_empty() or card_id not in ControlCards.CARDS: return targets
	for seat in 4: targets.append(preview_control_card(card_id,seat))
	return targets

func preview_control_card(card_id: String, target_seat: int) -> Dictionary:
	if _state.is_empty(): return {"ok":false,"legal":false,"reason":"尚未开始对局"}
	var result := ControlCards.preview(_state,_graph,card_id,target_seat,get_player_divine_profile(int(_state["current_player_index"])) == "MARTIAL")
	if not _in_phase(PHASE_TURN_START) or not get_pending_card_grant().is_empty() or card_id not in _current_player()["hand"] or _active_card_uses() >= 2 or _mental_denies("denies_active"):
		result["ok"] = false; result["legal"] = false; result["reason"] = "当前不能使用此牌"
	result["version"] = ControlCards.version(_state,card_id,target_seat,result)
	return result

func choose_control_card_target(target_seat: int, expected_command_id := "") -> bool:
	var action := get_pending_card_action(); var actor := int(_state["current_player_index"])
	var command := expected_command_id if not expected_command_id.is_empty() else str(action.get("command_id",""))
	if _state["control_state"]["receipts"].has(command):
		var prior: Dictionary = _state["control_state"]["receipts"][command]
		return prior["payload"].size() == 3 and prior["payload"][0] == actor and prior["payload"][2] == target_seat
	if action.get("type") != "CONTROL_TARGET" or action.get("command_id") != command: return _reject("控制牌确认已过期")
	var card := str(action["card_id"]); var preview := preview_control_card(card,target_seat)
	if not bool(preview.get("ok",false)): return _reject(str(preview.get("reason","目标无效")))
	var frozen := {}
	for target in action["targets"]:
		if int(target["seat"]) == target_seat: frozen = target
	if frozen.get("version") != preview.get("version"): return _reject("目标情况已变化，请重新选择")
	var fizzled := _active_card_fizzles(card)
	if not fizzled:
		ControlCards.commit(_state,card,target_seat,preview)
		_consume_current_card(card); _state["pending_card_action"] = {}
	var outcome := "FIZZLED" if fizzled else "COMMITTED"
	_state["control_state"]["receipts"][command] = {"payload":[actor,card,target_seat],"outcome":outcome}
	ControlCards.emit(_state,"CARD_RESULT",actor,target_seat,card,"本次用牌失败，已消耗卡牌与一次用牌机会。" if fizzled else str(preview["description"]),{"outcome":outcome,"remaining_before":preview["remaining_before"],"remaining_after":preview["remaining_before"] if fizzled else preview["remaining_after"],"next_cell_id":preview["next_cell_id"],"effective_edges":preview["effective_edges"],"relation":preview["relation"],"range_kind":preview["range_kind"],"mental_kind_before":preview["mental_kind_before"],"mental_kind_after":preview["mental_kind_before"] if fizzled else preview["mental_kind_after"],"replaces_mental":preview["replaces_mental"]})
	_last_error = ""
	return true

func choose_pending_super_edge(next_cell_id: String, expected_command_id := "") -> bool:
	if _mental_denies("denies_active"): return _reject("当前精神状态不能确认主动卡")
	var action := get_pending_card_action(); var actor := int(_state["current_player_index"])
	var command := expected_command_id if not expected_command_id.is_empty() else str(action.get("command_id",""))
	var payload := [actor,"SUPER_DIE",next_cell_id]
	if _state["control_state"]["receipts"].has(command): return _state["control_state"]["receipts"][command]["payload"] == payload
	if action.get("type") != "SUPER_EDGE_CHOICE" or action.get("command_id") != command or next_cell_id not in action["cell_ids"] or next_cell_id not in ControlCards.edges(_graph,_current_player()) or _active_card_uses() >= 2 or _mental_denies("denies_active"): return _reject("超级骰道路选择已失效")
	var fizzled := _active_card_fizzles("SUPER_DIE")
	if not fizzled:
		_consume_current_card("SUPER_DIE"); _state["pending_card_action"] = {}; _state["card_effect_state"]["forced_die"] = 1
		_state["divine_schedule"]["effect_runtime"]["forced_move_kind"] = "SUPER_DIE"
		_state["control_state"]["super_edge"] = ControlCards.heading_for_edge(_graph,str(_current_player()["current_cell_id"]),next_cell_id)
		_state["phase"] = PHASE_ROLL
	_state["control_state"]["receipts"][command] = {"payload":payload,"outcome":"FIZZLED" if fizzled else "COMMITTED"}
	ControlCards.emit(_state,"CARD_RESULT",actor,actor,"SUPER_DIE","超级骰用牌失败。" if fizzled else "超级骰已确认沿所选道路走1步。",{"outcome":"FIZZLED" if fizzled else "COMMITTED","next_cell_id":next_cell_id,"steps":1})
	return true

func get_utility_card_targets(card_id: String) -> Array:
	if _state.is_empty() or card_id not in UtilityCards.CARDS: return []
	var targets := UtilityCards.targets(_state,_graph,card_id,_divine)
	for row in targets:
		if not _in_phase(PHASE_TURN_START) or not get_pending_card_grant().is_empty() or card_id not in _current_player()["hand"] or _active_card_uses() >= 2 or _mental_denies("denies_active"):
			row["ok"] = false; row["legal"] = false; row["reason"] = "当前不能使用此牌"
		row["version"] = UtilityCards.version(_state,row,card_id)
	return targets

func preview_utility_card(card_id: String, choice_id: String) -> Dictionary:
	for row in get_utility_card_targets(card_id):
		if row["choice_id"] == choice_id: return row
	return {"ok":false,"legal":false,"choice_id":choice_id,"reason":"所选神明或状态已不存在"}

func get_utility_events_after(last_seen_id: int) -> Array:
	return Array(_state.get("utility_state",{}).get("events",[])).filter(func(e): return int(e["id"]) > last_seen_id).duplicate(true)

func choose_utility_card_target(choice_id: String, expected_command_id := "") -> bool:
	if _state.is_empty(): return _reject("尚未开始对局")
	var action := get_pending_card_action(); var actor := int(_state["current_player_index"])
	var command := expected_command_id if not expected_command_id.is_empty() else str(action.get("command_id",""))
	if _state["utility_state"]["receipts"].has(command):
		var previous: Array = _state["utility_state"]["receipts"][command]["payload"]
		return previous[0] == actor and previous[2] == choice_id
	if action.get("type") != "UTILITY_TARGET" or action.get("command_id") != command: return _reject("功能牌确认已过期")
	var card := str(action["card_id"]); var preview := preview_utility_card(card,choice_id)
	if not bool(preview.get("ok",false)): return _reject(str(preview.get("reason","目标无效")))
	var frozen := {}
	for row in action["targets"]:
		if row["choice_id"] == choice_id: frozen = row
	if frozen.get("version") != preview.get("version"): return _reject("目标情况已变化，请重新选择")
	var before := _state.duplicate(true); var before_event := int(_state["divine_schedule"]["event_seq"])
	var fizzled := _active_card_fizzles(card)
	if not fizzled:
		var applied := true
		if card == "INVITE_GOD": applied = _divine.invite(_state,actor,str(preview["entity_id"]),int(preview["generation"]),command)
		elif card == "DIVINE_FAVOR": applied = _divine.favor(_state,actor,str(preview["entity_id"]),int(preview["generation"]),command)
		elif card == "DISMISS_GOD": applied = _divine.dismiss(_state,int(preview["target_seat"]),str(preview["entity_id"]),int(preview["generation"]),command)
		else:
			var control: Dictionary = _state["control_state"]["players"][str(preview["target_seat"])]
			if preview["effect_id"] == "STAY": control["stay_pending"] = false
			elif preview["effect_id"] == "TURTLE": control["turtle_remaining"] = 0
			elif preview["effect_id"] == "MENTAL": Mental.clear(_state,int(preview["target_seat"]))
			else: applied = false
		if not applied:
			_state = before; return _reject("目标事务校验失败，未消耗卡牌")
		_consume_current_card(card); _state["pending_card_action"] = {}
	var outcome := "FIZZLED" if fizzled else "COMMITTED"
	_state["utility_state"]["receipts"][command] = {"payload":[actor,card,choice_id],"version":preview["version"],"outcome":outcome}
	var divine_ids: Array = []
	for event in _state["divine_events"]:
		if int(event["id"]) > before_event: divine_ids.append(int(event["id"]))
	UtilityCards.emit(_state,actor,card,preview,outcome,divine_ids,command)
	_last_error = ""
	return true

func _estate_targets(card: String, own_id := "") -> Array:
	if _state.is_empty() or card not in EstateCards.CARDS: return []
	var bonus := 3 if get_player_divine_profile(int(_state["current_player_index"])) == "MARTIAL" else 0
	var rows := EstateCards.targets(_state,_graph,_rules.get_rules(),_property_resolver,bonus,card,own_id)
	for row in rows:
		if not _in_phase(PHASE_TURN_START) or not get_pending_card_grant().is_empty() or card not in _current_player()["hand"] or _active_card_uses() >= 2 or _mental_denies("denies_active"): EstateCards.deny(row,"当前不能使用此牌")
		row["version"] = EstateCards.version(_state,row,card,_rules.get_rules())
	return rows

func get_estate_card_targets(card_id: String) -> Array:
	var rows := _estate_targets(card_id)
	if card_id == "SWAP_HOUSE":
		for row in rows:
			var pairs := _estate_targets(card_id,str(row["own_plot_id"]))
			var legal := pairs.filter(func(pair): return pair["legal"])
			row["ai_gain"] = 0
			for pair in legal:
				row["ai_gain"] = maxi(int(row["ai_gain"]),int(pair["from_level"])-int(pair["to_level"]))
			if legal.is_empty(): EstateCards.deny(row,"范围内没有可交换的敌方住宅")
			row.erase("version"); row["version"] = EstateCards.version(_state,row,card_id,_rules.get_rules())
	return rows

func get_estate_swap_targets(own_plot_id: String) -> Array:
	return _estate_targets("SWAP_HOUSE",own_plot_id)

func preview_estate_card(card_id: String, choice_id: String) -> Dictionary:
	var parts := choice_id.split(":")
	var rows := get_estate_swap_targets(parts[1]) if card_id == "SWAP_HOUSE" and parts.size() == 3 and parts[0] == "swap" else get_estate_card_targets(card_id)
	for row in rows:
		if row["choice_id"] == choice_id: return row
	return {"ok":false,"legal":false,"choice_id":choice_id,"reason":"所选地产已变化或超出范围"}

func select_estate_swap_source(own_plot_id: String, expected_command_id := "") -> bool:
	var pending := get_pending_card_action()
	if pending.get("type") != "ESTATE_TARGET" or pending.get("card_id") != "SWAP_HOUSE" or (not expected_command_id.is_empty() and pending.get("command_id") != expected_command_id): return _reject("换屋选择已过期")
	var source := preview_estate_card("SWAP_HOUSE","source:"+own_plot_id)
	if not source.get("legal",false): return _reject(str(source.get("reason","住宅无效")))
	if pending.get("stage") == "OWN_PLOT":
		var frozen := {}
		for row in pending["targets"]:
			if row["own_plot_id"] == own_plot_id: frozen = row
		if frozen.get("version") != source.get("version"): return _reject("住宅情况已变化，请返回重选")
	pending["stage"] = "TARGET"; pending["own_plot_id"] = own_plot_id; pending["targets"] = get_estate_swap_targets(own_plot_id)
	_state["pending_card_action"] = pending
	return true

func reset_estate_swap_source(expected_command_id := "") -> bool:
	var pending := get_pending_card_action()
	if pending.get("type") != "ESTATE_TARGET" or pending.get("card_id") != "SWAP_HOUSE" or (not expected_command_id.is_empty() and pending.get("command_id") != expected_command_id): return _reject("换屋选择已过期")
	pending["stage"] = "OWN_PLOT"; pending["own_plot_id"] = ""; pending["targets"] = get_estate_card_targets("SWAP_HOUSE")
	_state["pending_card_action"] = pending
	return true

func get_estate_events_after(last_seen_id: int) -> Array:
	return Array(_state.get("estate_state",{}).get("events",[])).filter(func(e): return int(e["id"]) > last_seen_id).duplicate(true)

func choose_estate_card_target(choice_id: String, expected_command_id := "") -> bool:
	if _state.is_empty(): return _reject("尚未开始对局")
	var action := get_pending_card_action(); var actor := int(_state["current_player_index"])
	var command := expected_command_id if not expected_command_id.is_empty() else str(action.get("command_id",""))
	if _state["estate_state"]["receipts"].has(command):
		var previous: Array = _state["estate_state"]["receipts"][command]["payload"]
		return previous[0] == actor and previous[2] == choice_id
	if action.get("type") != "ESTATE_TARGET" or action.get("command_id") != command or action.get("stage") != "TARGET": return _reject("地产牌确认已过期")
	var card := str(action["card_id"]); var preview := preview_estate_card(card,choice_id)
	if not preview.get("legal",false): return _reject(str(preview.get("reason","目标无效")))
	var frozen := {}
	for row in action["targets"]:
		if row["choice_id"] == choice_id: frozen = row
	if frozen.get("version") != preview.get("version"): return _reject("产权、报价或建筑情况已变化，请重新选择")
	var before_event := int(_state["divine_schedule"]["event_seq"])
	var fizzled := _active_card_fizzles(card)
	if not fizzled:
		EstateCards.apply(_state,preview,card,command)
		_consume_current_card(card); _state["pending_card_action"] = {}
	var outcome := "FIZZLED" if fizzled else "COMMITTED"
	_state["estate_state"]["receipts"][command] = {"payload":[actor,card,choice_id],"version":preview["version"],"outcome":outcome}
	var divine_ids: Array = []
	for event in _state["divine_events"]:
		if int(event["id"]) > before_event: divine_ids.append(int(event["id"]))
	EstateCards.emit(_state,preview,card,command,outcome,divine_ids)
	_last_error = ""
	return true

func get_player_mental_status(seat: int) -> Dictionary:
	return Mental.status(_state,seat)

func _mental_denies(key: String) -> bool:
	return not _state.is_empty() and bool(Mental.status(_state,int(_state["current_player_index"])).get(key,false))

func _finish_paid_rent() -> bool:
	if not _state["mental_state"]["active_gate"].is_empty(): _state["mental_state"]["active_gate"]["debt_paid"] = true
	return resolve_final_landing_without_effect()

func _mental_landing_feedback() -> void:
	if not _mental_denies("auto_bypass_services"): return
	var gate: Dictionary = _state["mental_state"]["active_gate"]
	if gate.is_empty() or gate["bypassed"]: return
	var landing := get_pending_landing(); var function_type := str(landing.get("function",{}).get("type",""))
	if function_type in ["BANK","CARD_SHOP","MAGIC_HOUSE"] or (landing.get("kind") == "PROPERTY" and get_pending_standard_property_offer().get("outcome") != "RENT_DUE"):
		gate["bypassed"] = true
		Mental.emit(_state,"SERVICE_BYPASSED",int(_state["current_player_index"]),str(gate["kind"]),"当前处于%s，本次自愿服务或购建已跳过；租金和被动效果仍会结算。" % Mental.NAMES[gate["kind"]])
