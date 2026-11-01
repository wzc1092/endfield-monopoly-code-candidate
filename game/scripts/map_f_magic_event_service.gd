class_name MapFMagicEventService
extends RefCounted

## Resolves only frozen Map F road effects. Random-event selection is stable
## from saved match fields; target/teleport effects are explicitly deferred.
const Inventory = preload("res://scripts/map_f_card_inventory.gd")
var _rules: Dictionary = {}
var _inventory
var _used: Dictionary = {}

func _init(rules) -> void:
	if rules != null and rules.is_valid():
		_rules = rules.get_rules(); _inventory = Inventory.new(rules)

func magic_house_choices() -> Array:
	if _rules.is_empty(): return []
	return Array(Dictionary(_rules.get("road_effects", {})).get("magic_house_choice_ids", [])).duplicate()

func random_event_choice(seed: int, day: int, player_index: int, function_id: String) -> String:
	var entries: Array = Array(Dictionary(_rules.get("road_effects", {})).get("random_event_effect_ids", []))
	if entries.is_empty() or function_id.is_empty(): return ""
	return str(entries[posmod(seed + day * 31 + player_index * 7 + function_id.hash(), entries.size())])

func effect(effect_id: String) -> Dictionary:
	return Dictionary(Dictionary(Dictionary(_rules.get("road_effects", {})).get("effects", {})).get(effect_id, {})).duplicate(true)

func resolve(request_id: String, player: Dictionary, effect_id: String, discard_choice := "", negate_negative_cash := false) -> Dictionary:
	if request_id.is_empty() or _used.has(request_id) or not player.get("cash", null) is int: return {"outcome":"REJECTED"}
	var selected := effect(effect_id); var kind := str(selected.get("kind", ""))
	if selected.is_empty() or kind not in ["CASH", "CARD"]: return {"outcome":"REJECTED"}
	var next := player.duplicate(true)
	if kind == "CASH":
		if negate_negative_cash and int(selected.get("delta", 0)) < 0:
			selected = selected.duplicate(true); selected["quoted_delta"] = int(selected["delta"]); selected["delta"] = 0; selected["character_talent_negated"] = true
		next["cash"] = max(0, int(next["cash"]) + int(selected.get("delta", 0)))
	elif kind == "CARD":
		if _inventory == null or not player.get("hand", null) is Array: return {"outcome":"REJECTED"}
		var hand: Array = Array(player["hand"])
		var preview: Dictionary = _inventory.preview_receive(hand, str(selected.get("card_id", "")))
		if str(preview.get("outcome", "")) == "DISCARD_OR_FORGO_REQUIRED" and discard_choice.is_empty(): return {"outcome":"DISCARD_REQUIRED"}
		var received: Dictionary = _inventory.receive(request_id, hand, str(selected.get("card_id", "")), discard_choice)
		if str(received.get("outcome", "")) == "REJECTED": return {"outcome":"REJECTED"}
		next["hand"] = Array(received["hand"]).duplicate()
		_used[request_id] = true
		return {"outcome":"FORGONE" if str(received["outcome"]) == "FORGONE" else "COMMITTED", "player":next, "effect":selected}
	_used[request_id] = true
	return {"outcome":"COMMITTED", "player":next, "effect":selected}
