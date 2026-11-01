class_name MapFLocalAI
extends RefCounted

## Pure policy helpers. Callers provide only the acting player's own values,
## the public landing offer and public map options; this class has no match
## state reference and cannot inspect opponents' hands or hidden randomness.

const CARD_PRIORITY := {
	"MACHINE_WORKER": 60,
	"PRICE_HIKE": 50,
	"SUPER_DIE": 40,
	"REMOTE_DIE": 30,
	"PORTAL": 20,
	"FREE": 10,
	"PURCHASE": 64,
	"SWAP_HOUSE": 63,
	"CONVERT_LARGE": 56,
	"DIVINE_FAVOR": 66,
	"HIBERNATE": 62,
	"SLEEPWALK": 61,
	"RECOVERY": 65,
	"DISMISS_GOD": 58,
	"INVITE_GOD": 57,
	"TURTLE": 55,
	"STAY": 54,
	"REVERSE": 25,
}

func choose_die(seed: int, day: int, player_index: int) -> int:
	return posmod(seed + day * 13 + player_index * 5, 6) + 1

func choose_route(options: Array[String]) -> String:
	var sorted := options.duplicate(); sorted.sort(); return str(sorted[0]) if not sorted.is_empty() else ""

func buy_or_upgrade(cash: int, offer: Dictionary) -> String:
	var outcome := str(offer.get("outcome", "")); var price := int(offer.get("price", offer.get("total_price", 0)))
	if cash < price: return "CANCEL"
	if outcome == "BUY_OFFER": return "BUY_CONFIRM"
	if outcome == "UPGRADE_OFFER": return "UPGRADE_CONFIRM"
	return "CANCEL"

func choose_large_type(available_types: Array) -> String:
	return "ENERGY_CENTER" if "ENERGY_CENTER" in available_types else (str(available_types[0]) if not available_types.is_empty() else "")

func choose_magic_effect(choices: Array) -> String:
	for raw_choice in choices:
		var choice: Dictionary = Dictionary(raw_choice)
		if str(choice.get("kind", "")) == "CASH": return str(choice.get("effect_id", ""))
	return str(Dictionary(choices[0]).get("effect_id", "")) if not choices.is_empty() else ""

func choose_turn_start_card(options: Array) -> String:
	var best_id := ""; var best_priority := -1
	for raw_option in options:
		var card_id := str(Dictionary(raw_option).get("card_id", ""))
		if card_id in ["PURCHASE","SWAP_HOUSE","CONVERT_LARGE"] and choose_estate_target(card_id,Array(raw_option.get("targets",[])),"OWN_PLOT" if card_id == "SWAP_HOUSE" else "TARGET").is_empty(): continue
		if card_id in ["INVITE_GOD","DISMISS_GOD","RECOVERY","DIVINE_FAVOR"] and choose_utility_target(card_id,Array(raw_option.get("targets",[]))).is_empty(): continue
		if card_id in ["TURTLE","STAY","REVERSE","HIBERNATE","SLEEPWALK"] and choose_control_target(Array(raw_option.get("targets",[]))) < 0: continue
		var priority := int(CARD_PRIORITY.get(card_id, -1))
		if priority > best_priority or (priority == best_priority and not card_id.is_empty() and card_id < best_id):
			best_id = card_id; best_priority = priority
	return best_id

func choose_forced_die(card_id: String, seed: int, day: int, player_index: int, minimum: int, maximum: int) -> int:
	if card_id == "SUPER_DIE": return maximum
	if card_id == "REMOTE_DIE": return clampi(choose_die(seed, day, player_index), minimum, maximum)
	return minimum

func choose_machine_worker_target(targets: Array[String]) -> String:
	var sorted := targets.duplicate(); sorted.sort(); return str(sorted[0]) if not sorted.is_empty() else ""

func choose_portal_target(targets: Array[String]) -> String:
	var sorted := targets.duplicate(); sorted.sort()
	for target in sorted:
		if "CARD" in str(target): return str(target)
	return str(sorted[0]) if not sorted.is_empty() else ""

func choose_discard_or_forgo(hand: Array, incoming_card_id: String, hand_limit: int) -> String:
	if hand.size() < hand_limit: return ""
	var lowest_id := ""; var lowest_priority := 999999
	for raw_card_id in hand:
		var card_id := str(raw_card_id); var priority := int(CARD_PRIORITY.get(card_id, 0))
		if priority < lowest_priority or (priority == lowest_priority and (lowest_id.is_empty() or card_id < lowest_id)):
			lowest_id = card_id; lowest_priority = priority
	if incoming_card_id.is_empty() or int(CARD_PRIORITY.get(incoming_card_id, 0)) > lowest_priority: return lowest_id
	return "FORGO"

func choose_card_shop_purchase(cash: int, offers: Array, prices: Dictionary, hand: Array, hand_limit: int) -> Dictionary:
	var ordered := offers.duplicate()
	ordered.sort_custom(func(left, right):
		var left_priority := int(CARD_PRIORITY.get(str(left), -1)); var right_priority := int(CARD_PRIORITY.get(str(right), -1))
		return left_priority > right_priority or (left_priority == right_priority and str(left) < str(right))
	)
	for raw_card_id in ordered:
		var card_id := str(raw_card_id); var price := int(prices.get(card_id, -1))
		if price < 0 or cash < price + 2000: continue
		var discard := choose_discard_or_forgo(hand, card_id, hand_limit)
		if discard == "FORGO": continue
		return {"card_id":card_id, "discard_choice":discard}
	return {}

func choose_control_target(targets: Array) -> int:
	# Conservative policy only affects an enemy; own and team cards remain user choices.
	for target in targets:
		if bool(target.get("legal",false)) and target.get("relation") == "ENEMY": return int(target["seat"])
	return -1

func choose_utility_target(card: String, targets: Array) -> String:
	var helpful := ["WEALTH","FORTUNE","ANGEL","LAND","MARTIAL"]
	var harmful := ["POVERTY","DECLINE","DEMON","CONFUSION","FEROCITY"]
	for row in targets:
		if not row.get("legal",false): continue
		if card == "RECOVERY" and row["relation"] in ["SELF","TEAM"]: return str(row["choice_id"])
		if card in ["INVITE_GOD","DIVINE_FAVOR"] and row["profile_id"] in helpful: return str(row["choice_id"])
		if card == "DISMISS_GOD" and ((row["relation"] in ["SELF","TEAM"] and row["profile_id"] in harmful) or (row["relation"] == "ENEMY" and row["profile_id"] in helpful)): return str(row["choice_id"])
	return ""

func choose_estate_target(card: String, targets: Array, stage: String) -> String:
	for row in targets:
		if not row.get("legal",false): continue
		if card == "PURCHASE" and int(row["cash_changes"][0]["after"]) >= 5000: return str(row["choice_id"])
		if card == "SWAP_HOUSE":
			if stage == "OWN_PLOT" and int(row.get("ai_gain",0)) > 0: return str(row["choice_id"])
			if stage == "TARGET" and int(row["from_level"]) > int(row["to_level"]): return str(row["choice_id"])
		if card == "CONVERT_LARGE" and row["relation"] == "SELF" and row["from_type"] == "COMMERCIAL_CENTER" and row["target_type"] == "ENERGY_CENTER": return str(row["choice_id"])
	return ""
