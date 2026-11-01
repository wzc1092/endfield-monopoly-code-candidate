class_name MapFCardInventory
extends RefCounted

## Explicit six-card inventory transaction. It leaves card effects, shop price,
## deck order and UI outside; a full hand must choose a discarded old card or
## explicitly forgo the incoming card.

var _rules: Dictionary = {}
var _used_request_ids: Dictionary = {}
var _last_error := ""
func _init(rules) -> void:
	if rules != null and rules.is_valid(): _rules = rules.get_rules()
func get_last_error() -> String: return _last_error

func preview_receive(hand: Array, incoming_card_id: String) -> Dictionary:
	if not _valid_hand(hand) or not _valid_card(incoming_card_id): return _reject("MAP_F_CARD_RECEIVE_INPUT_INVALID")
	var limit := int(Dictionary(_rules["starter_cards"])["hand_limit"])
	if hand.size() < limit: return {"outcome":"RECEIVE_READY", "incoming_card_id":incoming_card_id}
	return {"outcome":"DISCARD_OR_FORGO_REQUIRED", "incoming_card_id":incoming_card_id, "discardable_card_ids":hand.duplicate()}

func receive(request_id: String, hand: Array, incoming_card_id: String, choice := "") -> Dictionary:
	if request_id.is_empty() or _used_request_ids.has(request_id): return _reject("MAP_F_CARD_REQUEST_REUSED_OR_EMPTY")
	var offer := preview_receive(hand, incoming_card_id)
	if str(offer.get("outcome", "")) == "REJECTED": return offer
	var next: Array = hand.duplicate()
	if str(offer["outcome"]) == "RECEIVE_READY": next.append(incoming_card_id)
	elif choice == "FORGO": pass
	elif choice in hand:
		next.erase(choice); next.append(incoming_card_id)
	else: return _reject("MAP_F_CARD_DISCARD_CHOICE_INVALID")
	_used_request_ids[request_id] = true; _last_error = ""
	return {"outcome":"FORGONE" if choice == "FORGO" else "RECEIVED", "hand":next}

func _valid_hand(hand: Array) -> bool:
	if _rules.is_empty() or hand.size() > int(Dictionary(_rules["starter_cards"])["hand_limit"]): return false
	for card_id in hand:
		if not card_id is String or not _valid_card(str(card_id)): return false
	return true
func _valid_card(card_id: String) -> bool: return not _rules.is_empty() and card_id in Array(Dictionary(_rules["starter_cards"])["card_ids"])
func _reject(error: String) -> Dictionary: _last_error = error; return {"outcome":"REJECTED", "error":error}
