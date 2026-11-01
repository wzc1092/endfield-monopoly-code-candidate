class_name MapFFirstMatchRules
extends RefCounted

## Read-only validator and deterministic spawn helper for the first Map F match.
## It does not create a match, roll dice, move players, mutate property state,
## charge money, run UI, or migrate the old greybox GameState.

const EXPECTED_SCHEMA := "map-f-first-match-rules/1"
const EXPECTED_BASELINE := "MAP-F-V3-COMPLETE-BOARD"
const REQUIRED_FLOW := ["TURN_START_CARD_WINDOW", "ROLL_DIE", "AUTO_MOVE", "ROUTE_CHOICE_IF_NEEDED", "RESOLVE_FINAL_LANDING", "END_TURN", "ADVANCE_DAY_AFTER_ALL_ACTIVE_PLAYERS"]
const REQUIRED_LARGE_TYPES := ["COMMERCIAL_CENTER", "ENERGY_CENTER", "RESEARCH_INSTITUTE", "PARK"]

var _rules: Dictionary = {}
var _last_error := ""

func load_from_path(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return _reject("MAP_F_FIRST_RULES_FILE_MISSING")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return _reject("MAP_F_FIRST_RULES_JSON_INVALID")
	return load_from_dictionary(parsed)

func load_from_dictionary(raw: Variant) -> bool:
	if not raw is Dictionary:
		return _reject("MAP_F_FIRST_RULES_NOT_DICTIONARY")
	var candidate: Dictionary = Dictionary(raw).duplicate(true)
	var error := _validate(candidate)
	if not error.is_empty():
		return _reject(error)
	_rules = candidate
	_last_error = ""
	return true

func is_valid() -> bool:
	return not _rules.is_empty()

func get_last_error() -> String:
	return _last_error

func get_rules() -> Dictionary:
	return _rules.duplicate(true)

## Uses a caller-provided seed so “random birth” is reproducible after save/load.
func make_spawn_assignments(player_ids: Array[String], seed: int) -> Array[Dictionary]:
	if not is_valid() or player_ids.size() != 4 or _has_duplicate_or_empty(player_ids):
		return []
	var slots: Array = Array(Dictionary(_rules["spawn"])["slots"]).duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for index in range(slots.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var temporary = slots[index]
		slots[index] = slots[other]
		slots[other] = temporary
	var result: Array[Dictionary] = []
	var spawn: Dictionary = _rules["spawn"]
	for index in player_ids.size():
		var slot := str(slots[index])
		var entry: Dictionary = Dictionary(spawn[slot]).duplicate(true)
		entry["player_id"] = player_ids[index]
		entry["start_side"] = slot
		result.append(entry)
	return result

func _validate(raw: Dictionary) -> String:
	if str(raw.get("schema", "")) != EXPECTED_SCHEMA or str(raw.get("status", "")) != "PROJECT_MAPPING_FROM_PROPOSAL_02":
		return "MAP_F_FIRST_RULES_SCHEMA_INVALID"
	if str(raw.get("map_baseline_id", "")) != EXPECTED_BASELINE or str(raw.get("recommended_preset", "")) != "STANDARD":
		return "MAP_F_FIRST_RULES_BASELINE_OR_PRESET_INVALID"
	var presets: Variant = raw.get("presets", null)
	if not presets is Dictionary or not _valid_presets(presets):
		return "MAP_F_FIRST_RULES_PRESETS_INVALID"
	var spawn: Variant = raw.get("spawn", null)
	if not spawn is Dictionary or not _valid_spawn(spawn):
		return "MAP_F_FIRST_RULES_SPAWN_INVALID"
	if raw.get("turn_flow", []) != REQUIRED_FLOW:
		return "MAP_F_FIRST_RULES_TURN_FLOW_INVALID"
	var movement: Variant = raw.get("movement", null)
	if not movement is Dictionary or bool(movement.get("lost_turn_statuses_enabled", true)) or not bool(movement.get("event_forced_move_resolves_final_landing", false)):
		return "MAP_F_FIRST_RULES_MOVEMENT_INVALID"
	var bank: Variant = raw.get("bank_service", null)
	if not bank is Dictionary or not _valid_bank(bank):
		return "MAP_F_FIRST_RULES_BANK_INVALID"
	var cards: Variant = raw.get("starter_cards", null)
	if not cards is Dictionary or not _valid_cards(cards):
		return "MAP_F_FIRST_RULES_CARDS_INVALID"
	var road_effects: Variant = raw.get("road_effects", null)
	if not road_effects is Dictionary or not _valid_road_effects(road_effects, Dictionary(cards)):
		return "MAP_F_FIRST_RULES_ROAD_EFFECTS_INVALID"
	var standard: Variant = raw.get("standard_property", null)
	if not standard is Dictionary or not _valid_standard(standard):
		return "MAP_F_FIRST_RULES_STANDARD_PROPERTY_INVALID"
	var large: Variant = raw.get("large_property", null)
	if not large is Dictionary or not _valid_large(large):
		return "MAP_F_FIRST_RULES_LARGE_PROPERTY_INVALID"
	return ""

func _valid_presets(raw: Dictionary) -> bool:
	for name in ["QUICK", "STANDARD", "LONG"]:
		var preset: Variant = raw.get(name, null)
		if not preset is Dictionary or int(preset.get("cash", 0)) <= 0 or int(preset.get("deposit", 0)) <= 0 or int(preset.get("day_limit", 0)) <= 0:
			return false
	return int(Dictionary(raw["QUICK"])["day_limit"]) < int(Dictionary(raw["STANDARD"])["day_limit"]) and int(Dictionary(raw["STANDARD"])["day_limit"]) < int(Dictionary(raw["LONG"])["day_limit"])

func _valid_spawn(raw: Dictionary) -> bool:
	if int(raw.get("required_player_count", 0)) != 4 or raw.get("slots", []) != ["LEFT", "LEFT", "RIGHT", "RIGHT"] or int(raw.get("spawn_start_grant", -1)) != 0 or int(raw.get("normal_die_pass_start_grant", 0)) != 3000:
		return false
	for side in ["LEFT", "RIGHT"]:
		var entry: Variant = raw.get(side, null)
		if not entry is Dictionary:
			return false
		for field in ["current_cell_id", "previous_cell_id", "first_cell_id"]:
			if str(entry.get(field, "")).is_empty():
				return false
	return true

func _valid_standard(raw: Dictionary) -> bool:
	if int(raw.get("purchase_build_level", 0)) != 1 or int(raw.get("max_level", 0)) != 3:
		return false
	var tiers: Variant = raw.get("tiers", null)
	if not tiers is Dictionary:
		return false
	for tier_name in ["T1", "T2", "T3"]:
		var tier: Variant = tiers.get(tier_name, null)
		if not tier is Dictionary or int(tier.get("purchase", 0)) <= 0 or not _positive_amounts(tier.get("upgrade", []), 2) or not _positive_amounts(tier.get("rent", []), 3):
			return false
	return true

func _valid_bank(raw: Dictionary) -> bool:
	return int(raw.get("max_deposit_operations_per_landing", 0)) == 1 and int(raw.get("max_withdraw_operations_per_landing", 0)) == 1 and int(raw.get("interest_every_completed_days", 0)) == 5 and int(raw.get("interest_percent", 0)) == 5 and bool(raw.get("no_auto_rent_withdrawal", false)) and bool(raw.get("no_loan", false)) and bool(raw.get("no_stock", false))

func _valid_cards(raw: Dictionary) -> bool:
	var expected := ["REMOTE_DIE", "SUPER_DIE", "MACHINE_WORKER", "FREE", "PRICE_HIKE", "PORTAL"]
	if not (int(raw.get("hand_limit", 0)) == 6 and raw.get("card_ids", []) == expected and raw.get("research_grant_allowed_ids", []) == expected): return false
	var play: Variant = raw.get("play", null)
	if not play is Dictionary or Dictionary(play).size() != expected.size(): return false
	var table: Dictionary = play
	return str(Dictionary(table.get("REMOTE_DIE", {})).get("kind", "")) == "FORCED_DIE" and int(Dictionary(table["REMOTE_DIE"]).get("min", 0)) == 1 and int(Dictionary(table["REMOTE_DIE"]).get("max", 0)) == 6 and str(Dictionary(table.get("SUPER_DIE", {})).get("kind", "")) == "FORCED_DIE" and int(Dictionary(table["SUPER_DIE"]).get("max", 0)) == 12 and str(Dictionary(table.get("MACHINE_WORKER", {})).get("kind", "")) == "FREE_STANDARD_UPGRADE" and str(Dictionary(table.get("FREE", {})).get("timing", "")) == "RENT_DUE" and int(Dictionary(table.get("PRICE_HIKE", {})).get("percent", 0)) == 50 and str(Dictionary(table.get("PORTAL", {})).get("kind", "")) == "FUNCTION_PORTAL"

func _valid_road_effects(raw: Dictionary, cards: Dictionary) -> bool:
	var magic: Variant = raw.get("magic_house_choice_ids", null); var random_events: Variant = raw.get("random_event_effect_ids", null); var effects: Variant = raw.get("effects", null)
	if not magic is Array or not random_events is Array or not effects is Dictionary or magic.size() != 2 or random_events.size() != 3 or raw.get("deferred_effect_kinds", []) != ["TELEPORT", "PLAYER_TARGET", "PROPERTY_TARGET"]: return false
	var known_cards: Array = Array(cards.get("card_ids", []))
	for effect_id in Array(magic) + Array(random_events):
		if not effect_id is String or str(effect_id).is_empty() or not Dictionary(effects).has(effect_id): return false
		var effect: Dictionary = Dictionary(Dictionary(effects)[effect_id]); var kind := str(effect.get("kind", ""))
		if str(effect.get("label", "")).is_empty(): return false
		if kind == "CASH" and int(effect.get("delta", 0)) != 0: continue
		if kind == "CARD" and str(effect.get("card_id", "")) in known_cards: continue
		return false
	return true

func _valid_large(raw: Dictionary) -> bool:
	if not (int(raw.get("purchase", 0)) > 0 and int(raw.get("build", 0)) > 0 and int(raw.get("max_level", 0)) == 5 and _positive_amounts(raw.get("upgrade", []), 4) and raw.get("available_types", []) == REQUIRED_LARGE_TYPES and raw.get("deferred_types", []) == ["GRAND_HOTEL", "ESTATE_COMPANY", "BOOKSTORE"]):
		return false
	var effects: Variant = raw.get("effects", null)
	if not effects is Dictionary:
		return false
	var table: Dictionary = effects
	return _positive_amounts(Dictionary(table.get("COMMERCIAL_CENTER", {})).get("standard_rent_bonus_percent", []), 5) and _positive_amounts(Dictionary(table.get("ENERGY_CENTER", {})).get("own_turn_start_cash", []), 5) and int(Dictionary(table.get("RESEARCH_INSTITUTE", {})).get("own_turns_per_card", 0)) == 3 and str(Dictionary(table.get("RESEARCH_INSTITUTE", {})).get("card_grant", "")) == "RANDOM_STARTER_CARD" and _positive_amounts(Dictionary(table.get("PARK", {})).get("next_rent_discount_percent", []), 5) and Array(table["PARK"]["next_rent_discount_percent"]).all(func(value): return float(value) <= 100.0)

func _positive_amounts(raw: Variant, count: int) -> bool:
	if not raw is Array or raw.size() != count:
		return false
	for value in raw:
		# Godot JSON parses numeric literals as floats.  Require a numeric value
		# with a positive integral amount rather than rejecting valid JSON arrays.
		if not (value is int or value is float) or int(value) <= 0 or float(value) != float(int(value)):
			return false
	return true

func _has_duplicate_or_empty(values: Array[String]) -> bool:
	var seen: Dictionary = {}
	for value in values:
		if value.is_empty() or seen.has(value):
			return true
		seen[value] = true
	return false

func _reject(message: String) -> bool:
	_last_error = message
	return false
