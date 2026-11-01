class_name MapFPropertyResolution
extends RefCounted

## Isolated standard-property landing resolver. It reads the first-match rules
## and returns copied offers/results; it does not change a match or UI.

var _rules: Dictionary = {}
var _used_request_ids: Dictionary = {}
var _last_error := ""

func _init(rules) -> void:
	if rules != null and rules.is_valid(): _rules = rules.get_rules()

func get_last_error() -> String: return _last_error

func tier_for_property_id(property_id: String) -> String:
	if _rules.is_empty(): return ""
	var policy: Dictionary = Dictionary(_rules["standard_property"].get("tier_assignment", {}))
	if property_id.contains(str(policy.get("OUTER_PROPERTY_ID_CONTAINS", "-OUT-"))): return str(policy.get("OUTER_TIER", ""))
	if property_id.contains("-IN-B-") or property_id.contains("-IN-T-"): return str(policy.get("INNER_BT_TIER", ""))
	if property_id.contains("-IN-E-") or property_id.contains("-IN-W-"): return str(policy.get("INNER_EW_TIER", ""))
	return ""

func preview(catalog: Dictionary, state: Dictionary, actor_id: int, tier: String) -> Dictionary:
	if not _valid_standard(catalog, state, tier) or actor_id < 0: return _reject_result("MAP_F_PROPERTY_PREVIEW_INVALID")
	var owner := int(state.get("owner_id", -2))
	var table: Dictionary = _rules["standard_property"]["tiers"][tier]
	if owner == -1:
		var neutral_building: Dictionary = Dictionary(state.get("building_state", {}))
		if _valid_retained_building(neutral_building, tier):
			return {"outcome":"RECLAIM_OFFER", "price":int(table["purchase"]), "tier":tier, "retained_level":int(neutral_building["level"]), "base_rent_after":int(Array(table["rent"])[int(neutral_building["level"]) - 1])}
		return {"outcome":"BUY_OFFER", "price":int(table["purchase"]), "tier":tier, "base_rent_after":int(Array(table["rent"])[0])}
	var building: Dictionary = state.get("building_state", {})
	var level := int(building.get("level", 0))
	if owner == actor_id:
		if level >= int(_rules["standard_property"]["max_level"]): return {"outcome":"NO_ACTION", "reason":"MAX_LEVEL"}
		return {"outcome":"UPGRADE_OFFER", "price":int(Array(table["upgrade"])[level - 1]), "tier":tier, "from_level":level, "base_rent_before":int(Array(table["rent"])[level - 1]), "base_rent_after":int(Array(table["rent"])[level])}
	if level < 1 or level > 3: return _reject_result("MAP_F_PROPERTY_RENT_LEVEL_INVALID")
	return {"outcome":"RENT_DUE", "landlord_id":owner, "rent_due":int(Array(table["rent"])[level - 1]), "tier":tier, "level":level}

## Applies only a confirmed BUY or UPGRADE offer once. Cancellation is explicit
## and returns a copy without cost or state change.
func resolve(request_id: String, catalog: Dictionary, state: Dictionary, actor: Dictionary, tier: String, action: String) -> Dictionary:
	if request_id.is_empty() or _used_request_ids.has(request_id): return _reject_result("MAP_F_PROPERTY_REQUEST_REUSED_OR_EMPTY")
	if not actor.has("player_id") or not actor.has("cash") or not actor["player_id"] is int or not actor["cash"] is int: return _reject_result("MAP_F_PROPERTY_ACTOR_INVALID")
	var offer := preview(catalog, state, int(actor["player_id"]), tier)
	if str(offer.get("outcome", "")).ends_with("INVALID"): return offer
	if action == "CANCEL":
		_used_request_ids[request_id] = true
		return {"outcome":"CANCELLED", "state":state.duplicate(true), "actor":actor.duplicate(true)}
	if action == "BUY_CONFIRM" and offer.get("outcome") == "BUY_OFFER":
		return _commit(request_id, state, actor, int(offer["price"]), {"kind":"STANDARD_OUTPOST", "level":1, "tier":tier})
	if action == "RECLAIM_CONFIRM" and offer.get("outcome") == "RECLAIM_OFFER":
		return _commit(request_id, state, actor, int(offer["price"]), Dictionary(state.get("building_state", {})).duplicate(true))
	if action == "UPGRADE_CONFIRM" and offer.get("outcome") == "UPGRADE_OFFER":
		var next_building: Dictionary = Dictionary(state.get("building_state", {})).duplicate(true)
		next_building["level"] = int(next_building["level"]) + 1
		return _commit(request_id, state, actor, int(offer["price"]), next_building)
	return _reject_result("MAP_F_PROPERTY_ACTION_NOT_ALLOWED")

func _commit(request_id: String, state: Dictionary, actor: Dictionary, price: int, building: Dictionary) -> Dictionary:
	if int(actor["cash"]) < price: return _reject_result("MAP_F_PROPERTY_INSUFFICIENT_CASH")
	var next_state := state.duplicate(true); var next_actor := actor.duplicate(true)
	next_state["owner_id"] = int(actor["player_id"]); next_state["building_state"] = building.duplicate(true)
	next_actor["cash"] = int(actor["cash"]) - price
	_used_request_ids[request_id] = true; _last_error = ""
	return {"outcome":"COMMITTED", "state":next_state, "actor":next_actor}

func _valid_standard(catalog: Dictionary, state: Dictionary, tier: String) -> bool:
	return not _rules.is_empty() and str(catalog.get("size", "")) == "STANDARD" and int(state.get("owner_id", -2)) >= -1 and state.get("building_state", null) is Dictionary and tier in ["T1", "T2", "T3"]

func _valid_retained_building(building: Dictionary, tier: String) -> bool:
	return str(building.get("kind", "")) == "STANDARD_OUTPOST" and str(building.get("tier", "")) == tier and int(building.get("level", 0)) >= 1 and int(building.get("level", 0)) <= int(_rules["standard_property"]["max_level"])

func _reject_result(error: String) -> Dictionary:
	_last_error = error; return {"outcome":"REJECTED", "error":error}
