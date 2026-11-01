class_name MapFLargeBuildingEffects
extends RefCounted

## Applies the four MAP-RULE-01 large-building project effects to explicit
## copied inputs. It owns neither UI, random card choice, board movement nor
## match state; callers must commit its returned state atomically.

var _rules: Dictionary = {}
var _last_error := ""

func _init(rules) -> void:
	if rules != null and rules.is_valid(): _rules = rules.get_rules()

func get_last_error() -> String: return _last_error

func empty_state() -> Dictionary:
	return {"research_turns_by_property":{}, "park_next_rent_discount_by_player":{}}

## Call after a confirmed Park build or upgrade. The owner retains the best
## pending next-rent discount rather than stacking multiple future discounts.
func apply_property_commit(property_id: String, property_state: Dictionary, effect_state: Dictionary) -> Dictionary:
	if not _valid_effect_state(effect_state) or not _valid_large_building(property_state): return _reject("MAP_F_LARGE_EFFECT_COMMIT_INVALID")
	var building: Dictionary = Dictionary(property_state["building_state"])
	var next := effect_state.duplicate(true)
	if str(building.get("type", "")) != "PARK": return {"outcome":"NO_EFFECT", "effect_state":next}
	var owner := int(property_state["owner_id"])
	var percentage := _level_amount("PARK", "next_rent_discount_percent", int(building["level"]))
	if percentage <= 0: return _reject("MAP_F_LARGE_EFFECT_PARK_LEVEL_INVALID")
	var pending: Dictionary = Dictionary(next["park_next_rent_discount_by_player"])
	var key := str(owner)
	pending[key] = max(int(pending.get(key, 0)), percentage)
	next["park_next_rent_discount_by_player"] = pending
	_last_error = ""
	return {"outcome":"PARK_NEXT_RENT_READY", "property_id":property_id, "player_id":owner, "discount_percent":percentage, "effect_state":next}

## Bankruptcy releases ownership but leaves the building payload on the neutral
## lot. Research work belongs to the old owner and must not survive that
## release; a pending Park discount also cannot follow a bankrupt player.
func clear_bankruptcy_effects(effect_state: Dictionary, bankrupt_player_id: int, released_property_ids: Array[String]) -> Dictionary:
	if bankrupt_player_id < 0 or not _valid_effect_state(effect_state): return _reject("MAP_F_LARGE_EFFECT_BANKRUPTCY_CLEAR_INVALID")
	var next := effect_state.duplicate(true); var research: Dictionary = Dictionary(next["research_turns_by_property"])
	for property_id in released_property_ids: research.erase(property_id)
	var pending: Dictionary = Dictionary(next["park_next_rent_discount_by_player"]); pending.erase(str(bankrupt_player_id))
	next["research_turns_by_property"] = research; next["park_next_rent_discount_by_player"] = pending
	_last_error = ""
	return {"outcome":"BANKRUPTCY_EFFECTS_CLEARED", "effect_state":next}

## One active player's turn start: energy centers issue cash; each research
## institute advances independently and emits a card-grant request every three
## owner turns. The card resolver chooses the actual card in a later batch.
func apply_turn_start(properties: Dictionary, effect_state: Dictionary, player_id: int, cash: int) -> Dictionary:
	if player_id < 0 or cash < 0 or not _valid_effect_state(effect_state): return _reject("MAP_F_LARGE_EFFECT_TURN_START_INVALID")
	var next := effect_state.duplicate(true)
	var research: Dictionary = Dictionary(next["research_turns_by_property"])
	var energy_grant := 0
	var card_grants: Array[Dictionary] = []
	for raw_property_id in properties:
		var property_id := str(raw_property_id)
		var state: Variant = properties[raw_property_id]
		if not state is Dictionary or not _valid_large_building(state): continue
		var property_state: Dictionary = state
		if int(property_state["owner_id"]) != player_id: continue
		var building: Dictionary = Dictionary(property_state["building_state"])
		var building_type := str(building["type"])
		var level := int(building["level"])
		if building_type == "ENERGY_CENTER": energy_grant += _level_amount("ENERGY_CENTER", "own_turn_start_cash", level)
		elif building_type == "RESEARCH_INSTITUTE":
			var count := int(research.get(property_id, 0)) + 1
			var threshold := int(Dictionary(_effects()["RESEARCH_INSTITUTE"]).get("own_turns_per_card", 0))
			if count >= threshold:
				count = 0
				card_grants.append({"source_property_id":property_id, "grant":str(Dictionary(_effects()["RESEARCH_INSTITUTE"])["card_grant"])})
			research[property_id] = count
	next["research_turns_by_property"] = research
	_last_error = ""
	return {"outcome":"TURN_START_APPLIED", "cash":cash + energy_grant, "energy_grant":energy_grant, "card_grants":card_grants, "effect_state":next}

## Commercial bonus is calculated first, then a player's one pending Park
## reduction is consumed. Percentages and rounding are project mapping.
func adjust_standard_rent(properties: Dictionary, effect_state: Dictionary, landlord_id: int, payer_id: int, base_rent: int) -> Dictionary:
	if landlord_id < 0 or payer_id < 0 or base_rent <= 0 or not _valid_effect_state(effect_state): return _reject("MAP_F_LARGE_EFFECT_RENT_INPUT_INVALID")
	var bonus := 0
	for raw_property_id in properties:
		var state: Variant = properties[raw_property_id]
		if not state is Dictionary or not _valid_large_building(state): continue
		var property_state: Dictionary = state
		if int(property_state["owner_id"]) != landlord_id: continue
		var building: Dictionary = Dictionary(property_state["building_state"])
		if str(building["type"]) == "COMMERCIAL_CENTER": bonus = max(bonus, _level_amount("COMMERCIAL_CENTER", "standard_rent_bonus_percent", int(building["level"])))
	var increased := _ceil_percent(base_rent, 100 + bonus)
	var next := effect_state.duplicate(true)
	var pending: Dictionary = Dictionary(next["park_next_rent_discount_by_player"])
	var payer_key := str(payer_id)
	var discount := int(pending.get(payer_key, 0))
	if discount > 0: pending.erase(payer_key)
	next["park_next_rent_discount_by_player"] = pending
	_last_error = ""
	return {"outcome":"RENT_ADJUSTED", "base_rent":base_rent, "commercial_bonus_percent":bonus, "park_discount_percent":discount, "rent_due":_ceil_percent(increased, 100 - discount), "effect_state":next}

func _effects() -> Dictionary:
	return Dictionary(Dictionary(_rules.get("large_property", {})).get("effects", {}))

func _level_amount(building_type: String, field: String, level: int) -> int:
	var source: Dictionary = Dictionary(_effects().get(building_type, {}))
	var amounts: Array = Array(source.get(field, []))
	return int(amounts[level - 1]) if level >= 1 and level <= amounts.size() else 0

func _ceil_percent(amount: int, percentage: int) -> int:
	return int((amount * percentage + 99) / 100)

func _valid_effect_state(effect_state: Dictionary) -> bool:
	return not _rules.is_empty() and effect_state.get("research_turns_by_property", null) is Dictionary and effect_state.get("park_next_rent_discount_by_player", null) is Dictionary

func _valid_large_building(property_state: Dictionary) -> bool:
	if int(property_state.get("owner_id", -2)) < 0 or not property_state.get("building_state", null) is Dictionary: return false
	var building: Dictionary = Dictionary(property_state["building_state"])
	return str(building.get("kind", "")) == "LARGE_SITE" and str(building.get("type", "")) in ["COMMERCIAL_CENTER", "ENERGY_CENTER", "RESEARCH_INSTITUTE", "PARK"] and int(building.get("level", 0)) >= 1 and int(building.get("level", 0)) <= int(_rules["large_property"]["max_level"])

func _reject(error: String) -> Dictionary:
	_last_error = error
	return {"outcome":"REJECTED", "error":error}
