extends RefCounted

const Supply = preload("res://scripts/map_f_card_supply.gd")
const IMPLEMENTED := ["WEALTH", "POVERTY", "DECLINE", "FEROCITY", "ANGEL", "DEMON", "LAND", "CONFUSION", "FORTUNE", "MARTIAL"]
const FIRST_CASH_PER_ENEMY := 2000 # REBUILD01 project adaptation; not an original-game fact.

static func status(profile: String) -> String:
	return "IMPLEMENTED" if profile in IMPLEMENTED else "UNIMPLEMENTED"

static func first_attach(match_state: Dictionary, event: Dictionary) -> Dictionary:
	var seat := int(event["seat"]); var profile := str(event["profile_id"])
	var report := {"cash_changes":[],"card_loss_count":0,"effect_status":status(profile)}
	if seat < 0 or seat >= 4 or match_state["players"][seat]["bankrupt"]: return report
	var enemies: Array[int] = []
	for index in 4:
		if index == seat or match_state["players"][index]["bankrupt"]: continue
		if match_state.get("match_mode", "FFA") == "TEAM_2V2" and match_state["team_ids"][index] == match_state["team_ids"][seat]: continue
		enemies.append(index)
	var before: Array[int] = []
	for player in match_state["players"]: before.append(int(player["cash"]))
	if profile == "WEALTH":
		for enemy in enemies:
			var amount := mini(FIRST_CASH_PER_ENEMY, int(match_state["players"][enemy]["cash"]))
			match_state["players"][enemy]["cash"] -= amount; match_state["players"][seat]["cash"] += amount
	elif profile == "POVERTY" and not enemies.is_empty():
		var total := mini(int(match_state["players"][seat]["cash"]), FIRST_CASH_PER_ENEMY * enemies.size())
		for index in enemies.size():
			var amount := int(total / enemies.size()) + (1 if index < total % enemies.size() else 0)
			match_state["players"][enemies[index]]["cash"] += amount
		match_state["players"][seat]["cash"] -= total
	elif profile == "FORTUNE":
		var receipt := Supply.grant(match_state,seat,"FORTUNE",2,Supply.ENABLED,"fortune:"+str(event["entity_id"]))
		report["card_result"] = {"requested":2,"queued":int(receipt.get("queued",0)),"shortfall":int(receipt.get("shortfall",2))}
	elif profile == "DECLINE":
		var hand: Array = Array(match_state["players"][seat].get("hand", [])).duplicate()
		var reserved := str(Dictionary(match_state.get("pending_card_action", {})).get("card_id", "")) if seat == int(match_state["current_player_index"]) else ""
		var reserved_index := hand.find(reserved) if not reserved.is_empty() else -1
		var eligible: Array[int] = []
		for index in hand.size():
			if index != reserved_index: eligible.append(index)
		var rng := RandomNumberGenerator.new(); rng.seed = int(match_state["seed"]) + str(event["entity_id"]).hash()
		var removed: Array[int] = []
		while removed.size() < 2 and not eligible.is_empty():
			var choice := rng.randi_range(0, eligible.size()-1); removed.append(eligible[choice]); eligible.remove_at(choice)
		removed.sort(); removed.reverse()
		for index in removed:
			Supply.discard(match_state,seat,str(match_state["players"][seat]["hand_instance_ids"][index]),"decline:"+str(event["entity_id"]))
		report["card_loss_count"] = removed.size()
	for index in 4:
		var after := int(match_state["players"][index]["cash"])
		if after != before[index]: report["cash_changes"].append({"seat":index,"before":before[index],"after":after,"delta":after-before[index]})
	return report
