class_name MapFRentBankruptcyTransaction
extends RefCounted

## Isolated application of the user-confirmed unpaid landlord-rent bankruptcy
## direction on Map F property identities. It accepts a fully explicit request and
## derives no rent, price, building level, turn, result, save, or AI behavior.

const OUTCOME := "LANDLORD_RENT_UNPAID_BANKRUPTCY"
const ALLOWED_REQUEST_KEYS := [
	"landing_cell_id",
	"payer",
	"landlord",
	"runtime_properties",
	"rent_due",
]

var _graph
var _snapshot: Dictionary = {}
var _last_error := ""

func _init(graph) -> void:
	_graph = graph

func get_last_error() -> String:
	return _last_error

func snapshot() -> Dictionary:
	return _snapshot.duplicate(true)

## A request must explicitly supply a landlord-owned Map F property landing,
## payer/landlord balances, the payer-owned property payloads, and rent_due.
## No gameplay default is used. On failure, the last successful snapshot remains
## unchanged and the caller-owned request is never modified.
func resolve_unpaid_landlord_rent(raw_request: Variant) -> bool:
	var result: Dictionary = _build_candidate(raw_request)
	if not bool(result.get("valid", false)):
		return _reject(str(result.get("error", "MAP_F_RENT_BANKRUPTCY_INVALID_REQUEST")))
	_snapshot = Dictionary(result.get("snapshot", {})).duplicate(true)
	_last_error = ""
	return true

func _build_candidate(raw_request: Variant) -> Dictionary:
	if _graph == null or not _graph.is_valid():
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_GRAPH_INVALID"}
	if not raw_request is Dictionary:
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_REQUEST_NOT_DICTIONARY"}
	var request: Dictionary = raw_request
	for raw_key in request:
		if not raw_key is String or str(raw_key) not in ALLOWED_REQUEST_KEYS:
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_UNSUPPORTED_FIELD"}
	for key in ALLOWED_REQUEST_KEYS:
		if not request.has(key):
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_FIELD_MISSING " + key}
	var landing_value: Variant = request.get("landing_cell_id")
	var rent_value: Variant = request.get("rent_due")
	if not landing_value is String or str(landing_value).is_empty():
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_LANDING_INVALID"}
	if not rent_value is int or int(rent_value) <= 0:
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_RENT_DUE_INVALID"}
	var payer_result: Dictionary = _validate_player(request.get("payer"), true, "PAYER")
	if not bool(payer_result.get("valid", false)):
		return payer_result
	var landlord_result: Dictionary = _validate_player(request.get("landlord"), false, "LANDLORD")
	if not bool(landlord_result.get("valid", false)):
		return landlord_result
	var payer: Dictionary = Dictionary(payer_result.get("player", {})).duplicate(true)
	var landlord: Dictionary = Dictionary(landlord_result.get("player", {})).duplicate(true)
	var payer_id := int(payer.get("player_id", -1))
	var landlord_id := int(landlord.get("player_id", -1))
	if payer_id == landlord_id:
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PARTIES_IDENTICAL"}
	if int(payer.get("cash", 0)) >= int(rent_value):
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PAYER_NOT_UNPAID"}
	var landing_cell_id := str(landing_value)
	var map_property: Dictionary = _graph.get_property_at_landing(landing_cell_id)
	var landing_property_id := str(map_property.get("property_id", ""))
	if landing_property_id.is_empty():
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_LANDING_NOT_PROPERTY"}
	var properties_value: Variant = request.get("runtime_properties")
	if not properties_value is Dictionary:
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PROPERTIES_NOT_DICTIONARY"}
	var runtime_properties: Dictionary = properties_value
	var properties_result: Dictionary = _validate_runtime_properties(runtime_properties)
	if not bool(properties_result.get("valid", false)):
		return properties_result
	var properties: Dictionary = Dictionary(properties_result.get("properties", {})).duplicate(true)
	if not properties.has(landing_property_id) or int(Dictionary(properties[landing_property_id]).get("owner_id", -1)) != landlord_id:
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_LANDLORD_OWNERSHIP_MISMATCH"}
	var owned_result: Dictionary = _validate_payer_properties(payer, properties)
	if not bool(owned_result.get("valid", false)):
		return owned_result
	var transfer := int(payer.get("cash", 0)) + int(payer.get("bank", 0))
	var payer_properties: Array[String] = Array(owned_result.get("property_ids", []))
	for property_id in payer_properties:
		var property_state: Dictionary = Dictionary(properties[property_id]).duplicate(true)
		property_state["owner_id"] = -1
		properties[property_id] = property_state
	landlord["cash"] = int(landlord.get("cash", 0)) + transfer
	payer["cash"] = 0
	payer["bank"] = 0
	payer["hand"] = []
	payer["property_ids"] = []
	payer["bankrupt"] = true
	return {
		"valid": true,
		"snapshot": {
			"scope": "MAP_F_LANDLORD_RENT_BANKRUPTCY_TRANSACTION_ONLY",
			"outcome": OUTCOME,
			"landing_cell_id": landing_cell_id,
			"landing_property_id": landing_property_id,
			"rent_due": int(rent_value),
			"transferred_amount": transfer,
			"payer": payer,
			"landlord": landlord,
			"runtime_properties": properties,
		},
	}

func _validate_player(raw_player: Variant, require_owned_fields: bool, label: String) -> Dictionary:
	if not raw_player is Dictionary:
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_%s_NOT_DICTIONARY" % label}
	var player: Dictionary = raw_player
	for key in ["player_id", "cash", "bank", "bankrupt"]:
		if not player.has(key):
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_%s_FIELD_MISSING %s" % [label, key]}
	if not player.get("player_id") is int or int(player.get("player_id", -1)) < 0:
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_%s_ID_INVALID" % label}
	if not player.get("cash") is int or not player.get("bank") is int or int(player.get("cash", -1)) < 0 or int(player.get("bank", -1)) < 0:
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_%s_BALANCE_INVALID" % label}
	if not player.get("bankrupt") is bool or bool(player.get("bankrupt", true)):
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_%s_BANKRUPT_INVALID" % label}
	if require_owned_fields:
		if not player.get("hand", null) is Array or not player.get("property_ids", null) is Array:
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PAYER_INVENTORY_INVALID"}
	return {"valid": true, "player": player.duplicate(true)}

func _validate_runtime_properties(raw_properties: Dictionary) -> Dictionary:
	var properties: Dictionary = {}
	for raw_property_id in raw_properties:
		if not raw_property_id is String:
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PROPERTY_ID_INVALID"}
		var property_id := str(raw_property_id)
		var graph_property: Dictionary = _graph.get_property(property_id)
		if graph_property.is_empty():
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PROPERTY_NOT_MAP_F " + property_id}
		var raw_state: Variant = raw_properties[raw_property_id]
		if not raw_state is Dictionary:
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PROPERTY_STATE_INVALID " + property_id}
		var state: Dictionary = raw_state
		if not state.get("owner_id", null) is int or int(state.get("owner_id", -2)) < -1:
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PROPERTY_OWNER_INVALID " + property_id}
		if not state.get("building_state", null) is Dictionary:
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_BUILDING_STATE_INVALID " + property_id}
		properties[property_id] = state.duplicate(true)
	return {"valid": true, "properties": properties}

func _validate_payer_properties(payer: Dictionary, properties: Dictionary) -> Dictionary:
	var raw_ids: Variant = payer.get("property_ids", null)
	if not raw_ids is Array:
		return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PAYER_PROPERTY_IDS_INVALID"}
	var result: Array[String] = []
	var seen: Dictionary = {}
	for raw_property_id in raw_ids:
		if not raw_property_id is String:
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PAYER_PROPERTY_ID_INVALID"}
		var property_id := str(raw_property_id)
		if property_id.is_empty() or seen.has(property_id):
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PAYER_PROPERTY_DUPLICATE_OR_EMPTY"}
		seen[property_id] = true
		if _graph.get_property(property_id).is_empty() or not properties.has(property_id):
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PAYER_PROPERTY_NOT_MAP_F " + property_id}
		if int(Dictionary(properties[property_id]).get("owner_id", -1)) != int(payer.get("player_id", -1)):
			return {"valid": false, "error": "MAP_F_RENT_BANKRUPTCY_PAYER_PROPERTY_OWNERSHIP_MISMATCH " + property_id}
		result.append(property_id)
	return {"valid": true, "property_ids": result}

func _reject(message: String) -> bool:
	_last_error = message
	return false
