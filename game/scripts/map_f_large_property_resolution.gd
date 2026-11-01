class_name MapFLargePropertyResolution
extends RefCounted

## Isolated resolver for a Map F unowned large-two-tile lot. All costs and
## open building types come from MAP-RULE-01 / PROPOSAL-02 project mapping;
## they are deliberately not presented as exact Monopoly 11 facts.

var _rules: Dictionary = {}
var _used_request_ids: Dictionary = {}
var _last_error := ""

func _init(rules) -> void:
	if rules != null and rules.is_valid(): _rules = rules.get_rules()

func get_last_error() -> String: return _last_error

func preview(catalog: Dictionary, state: Dictionary, actor_id: int) -> Dictionary:
	if not _valid_large(catalog, state) or actor_id < 0: return _reject_result("MAP_F_LARGE_PROPERTY_PREVIEW_INVALID")
	var owner := int(state.get("owner_id", -2))
	var config: Dictionary = Dictionary(_rules["large_property"])
	if owner == -1:
		var neutral_building: Dictionary = Dictionary(state.get("building_state", {}))
		if _valid_retained_building(neutral_building):
			return {"outcome":"RECLAIM_OFFER", "price":int(config["purchase"]), "building_type":str(neutral_building["type"]), "retained_level":int(neutral_building["level"]), "source":"PROJECT_MAPPING"}
		return {"outcome":"BUY_AND_BUILD_OFFER", "purchase_price":int(config["purchase"]), "build_price":int(config["build"]), "total_price":int(config["purchase"]) + int(config["build"]), "available_types":Array(config["available_types"]).duplicate(), "source":"PROJECT_MAPPING"}
	var building: Dictionary = Dictionary(state.get("building_state", {}))
	var level := int(building.get("level", 0))
	if owner == actor_id:
		if level >= int(config["max_level"]): return {"outcome":"NO_ACTION", "reason":"MAX_LEVEL"}
		var upgrades: Array = Array(config["upgrade"])
		if level < 1 or level > upgrades.size(): return _reject_result("MAP_F_LARGE_PROPERTY_UPGRADE_LEVEL_INVALID")
		return {"outcome":"UPGRADE_OFFER", "price":int(upgrades[level - 1]), "from_level":level, "building_type":str(building.get("type", "")), "source":"PROJECT_MAPPING"}
	# Rent / service effects depend on the selected building and are introduced in
	# their own effects batch. Do not invent a large-property rent table here.
	return {"outcome":"OTHER_OWNER_PENDING_EFFECT", "landlord_id":owner, "building_type":str(building.get("type", "")), "level":level}

## Actions are explicit because selecting a building type is part of the
## purchase confirmation. Cancel consumes the request ID but changes nothing.
func resolve(request_id: String, catalog: Dictionary, state: Dictionary, actor: Dictionary, action: String, selected_type := "") -> Dictionary:
	if request_id.is_empty() or _used_request_ids.has(request_id): return _reject_result("MAP_F_LARGE_PROPERTY_REQUEST_REUSED_OR_EMPTY")
	if not actor.has("player_id") or not actor.has("cash") or not actor["player_id"] is int or not actor["cash"] is int: return _reject_result("MAP_F_LARGE_PROPERTY_ACTOR_INVALID")
	var offer := preview(catalog, state, int(actor["player_id"]))
	if str(offer.get("outcome", "")) == "REJECTED": return offer
	if action == "CANCEL":
		_used_request_ids[request_id] = true
		_last_error = ""
		return {"outcome":"CANCELLED", "state":state.duplicate(true), "actor":actor.duplicate(true)}
	if action == "BUY_AND_BUILD_CONFIRM" and str(offer.get("outcome", "")) == "BUY_AND_BUILD_OFFER":
		if selected_type not in Array(offer["available_types"]): return _reject_result("MAP_F_LARGE_PROPERTY_BUILDING_TYPE_INVALID")
		return _commit(request_id, state, actor, int(offer["total_price"]), {"kind":"LARGE_SITE", "type":selected_type, "level":1})
	if action == "RECLAIM_CONFIRM" and str(offer.get("outcome", "")) == "RECLAIM_OFFER":
		return _commit(request_id, state, actor, int(offer["price"]), Dictionary(state.get("building_state", {})).duplicate(true))
	if action == "UPGRADE_CONFIRM" and str(offer.get("outcome", "")) == "UPGRADE_OFFER":
		var next_building: Dictionary = Dictionary(state.get("building_state", {})).duplicate(true)
		next_building["level"] = int(next_building["level"]) + 1
		return _commit(request_id, state, actor, int(offer["price"]), next_building)
	return _reject_result("MAP_F_LARGE_PROPERTY_ACTION_NOT_ALLOWED")

func _commit(request_id: String, state: Dictionary, actor: Dictionary, price: int, building: Dictionary) -> Dictionary:
	if int(actor["cash"]) < price: return _reject_result("MAP_F_LARGE_PROPERTY_INSUFFICIENT_CASH")
	var next_state := state.duplicate(true)
	var next_actor := actor.duplicate(true)
	next_state["owner_id"] = int(actor["player_id"])
	next_state["building_state"] = building.duplicate(true)
	next_actor["cash"] = int(actor["cash"]) - price
	_used_request_ids[request_id] = true
	_last_error = ""
	return {"outcome":"COMMITTED", "state":next_state, "actor":next_actor}

func _valid_large(catalog: Dictionary, state: Dictionary) -> bool:
	if _rules.is_empty() or str(catalog.get("size", "")) != "LARGE_TWO_TILE": return false
	if not state.get("owner_id") is int or state["owner_id"] < -1 or state["owner_id"] > 3 or not state.get("building_state", null) is Dictionary: return false
	if not state["building_state"].is_empty() and not _valid_retained_building(state["building_state"]): return false
	var config: Dictionary = Dictionary(_rules.get("large_property", {}))
	return int(config.get("purchase", 0)) > 0 and int(config.get("build", 0)) > 0 and config.get("available_types", null) is Array

func _valid_retained_building(building: Dictionary) -> bool:
	return str(building.get("kind", "")) == "LARGE_SITE" and str(building.get("type", "")) in Array(_rules["large_property"]["available_types"]) and building.get("level") is int and building["level"] >= 1 and building["level"] <= int(_rules["large_property"]["max_level"])

func _reject_result(error: String) -> Dictionary:
	_last_error = error
	return {"outcome":"REJECTED", "error":error}
