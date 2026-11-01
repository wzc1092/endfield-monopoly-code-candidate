class_name MapFCardShop
extends RefCounted
const Inventory = preload("res://scripts/map_f_card_inventory.gd")
var _rules: Dictionary = {}
var _used: Dictionary = {}
var _inventory
func _init(rules) -> void:
	if rules != null and rules.is_valid():
		_rules = rules.get_rules(); _inventory = Inventory.new(rules)
func offers() -> Array: return Array(Dictionary(_rules.get("starter_cards", {})).get("card_shop_offer_ids", [])).duplicate()
func buy(request_id: String, player: Dictionary, visit: Dictionary, card_id: String, discard_choice := "", price_percent := 100) -> Dictionary:
	if request_id.is_empty() or _used.has(request_id) or not visit.get("bought", null) is bool or bool(visit["bought"]) or card_id not in offers() or not player.get("cash", null) is int or not player.get("hand", null) is Array or price_percent < 1 or price_percent > 100: return {"outcome":"REJECTED"}
	var base_price := int(Dictionary(Dictionary(_rules["starter_cards"])["card_shop_prices"]).get(card_id, 0))
	var price := int(base_price * price_percent / 100)
	if int(player["cash"]) < price: return {"outcome":"REJECTED"}
	if _inventory == null: return {"outcome":"REJECTED"}
	var hand: Array = Array(player["hand"])
	var preview: Dictionary = _inventory.preview_receive(hand, card_id)
	if str(preview.get("outcome", "")) == "DISCARD_OR_FORGO_REQUIRED" and discard_choice.is_empty(): return {"outcome":"DISCARD_REQUIRED"}
	var received: Dictionary = _inventory.receive(request_id, hand, card_id, discard_choice)
	if str(received.get("outcome", "")) == "REJECTED": return {"outcome":"REJECTED", "error":str(received.get("error", ""))}
	var next := player.duplicate(true); next["hand"] = Array(received["hand"]).duplicate()
	var next_visit := visit.duplicate(true); next_visit["bought"] = true; _used[request_id] = true
	if str(received["outcome"]) == "FORGONE": return {"outcome":"FORGONE","player":next,"visit":next_visit}
	next["cash"] = int(next["cash"]) - price
	return {"outcome":"COMMITTED","player":next,"visit":next_visit,"price":price,"base_price":base_price,"price_percent":price_percent}
