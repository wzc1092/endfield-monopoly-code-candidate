extends RefCounted

const PublicRoad = preload("res://scripts/map_f_utility_cards.gd")
const Investment = preload("res://scripts/map_f_divine_property_effects.gd")
const Supply = preload("res://scripts/map_f_card_supply.gd")
const CARDS := ["PURCHASE","SWAP_HOUSE","CONVERT_LARGE"]
const NAMES := {"PURCHASE":"购地","SWAP_HOUSE":"换屋","CONVERT_LARGE":"改建"}
const TYPE_NAMES := {"":"空地","STANDARD_OUTPOST":"普通住宅","COMMERCIAL_CENTER":"商业中心","ENERGY_CENTER":"能源中心","RESEARCH_INSTITUTE":"研究所","PARK":"公园"}
const SCHEMA := "map-f-estate-cards/1"
const EVENT_KEYS := ["choice_id","target_plot_id","target_cell_id","property_name","own_plot_id","own_cell_id","from_owner","to_owner","from_name","to_name","from_level","to_level","from_type","to_type","target_type","relation","price","payee","payee_name","distance","own_distance","base_edges","effective_edges","bonus_edges","legal","ok","reason","description","property_changes","cash_changes","research_cancelled_count","research_progress_before","research_progress_after","actor_seat","id","kind","card_id","card_name","command_id","outcome","divine_event_ids"]

static func initialize(state: Dictionary) -> void:
	state["estate_state"] = {"schema":SCHEMA,"command_seq":0,"receipts":{},"event_seq":0,"events":[],"building_instances":{}}

static func relation(state: Dictionary, owner: int) -> String:
	var actor := int(state["current_player_index"])
	if owner < 0: return "BANK"
	if owner == actor: return "SELF"
	return "TEAM" if state["match_mode"] == "TEAM_2V2" and state["team_ids"][actor] == state["team_ids"][owner] else "ENEMY"

static func building_type(property: Dictionary) -> String:
	return str(property["building_state"].get("type",property["building_state"].get("kind","")))

static func market_price(property: Dictionary, catalog: Dictionary, rules: Dictionary, resolver) -> int:
	var level := int(property["building_state"].get("level",0))
	var table: Dictionary = rules["large_property"] if catalog["size"] == "LARGE_TWO_TILE" else rules["standard_property"]["tiers"][resolver.tier_for_property_id(catalog["property_id"])]
	var amount := int(table["purchase"])
	if catalog["size"] == "LARGE_TWO_TILE" and level > 0: amount += int(table["build"])
	for i in range(maxi(0,level-1)): amount += int(table["upgrade"][i])
	return amount

static func _change(id: String, before: Dictionary, after: Dictionary) -> Dictionary:
	return {"plot_id":id,"owner_before":before["owner_id"],"owner_after":after["owner_id"],"level_before":int(before["building_state"].get("level",0)),"level_after":int(after["building_state"].get("level",0)),"type_before":building_type(before),"type_after":building_type(after)}

static func _cash(state: Dictionary, seat: int, delta: int) -> Dictionary:
	return {"seat":seat,"player_id":state["players"][seat]["player_id"],"before":state["players"][seat]["cash"],"after":int(state["players"][seat]["cash"])+delta}

static func _pending_research(state: Dictionary, id: String) -> int:
	var count := 0
	for batch in state["card_supply"]["pending"]:
		if batch["source"] == "RESEARCH:"+id: count += batch["instance_ids"].size()
	for grant in state["pending_research_card_grants"]:
		if grant.get("source_property_id") == id: count += 1
	return count

static func _row(state: Dictionary, graph, id: String, distance: Dictionary, bonus: int) -> Dictionary:
	var property: Dictionary = state["properties"][id]; var catalog: Dictionary = graph.get_property(id)
	var cell := ""; var edges := 1000000
	for landing in catalog["landing_cell_ids"]:
		if distance.has(landing) and int(distance[landing]) < edges: cell = landing; edges = int(distance[landing])
	var owner := int(property["owner_id"]); var actor := int(state["current_player_index"])
	var name := "银行" if owner < 0 else str(state["players"][owner]["player_id"])
	return {"choice_id":"","target_plot_id":id,"target_cell_id":cell,"property_name":id,"own_plot_id":"","own_cell_id":"","from_owner":owner,"to_owner":owner,"from_name":name,"to_name":name,"from_level":int(property["building_state"].get("level",0)),"to_level":int(property["building_state"].get("level",0)),"from_type":building_type(property),"to_type":building_type(property),"target_type":"","relation":relation(state,owner),"price":0,"payee":-1,"payee_name":"","distance":edges,"own_distance":0,"base_edges":5,"effective_edges":5+bonus,"bonus_edges":bonus,"legal":edges<=5+bonus,"ok":edges<=5+bonus,"reason":"" if edges<=5+bonus else "超出可选道路范围","description":"","property_changes":[],"cash_changes":[],"research_cancelled_count":0,"research_progress_before":int(state["large_effect_state"]["research_turns_by_property"].get(id,0)),"research_progress_after":int(state["large_effect_state"]["research_turns_by_property"].get(id,0)),"actor_seat":actor}

static func deny(row: Dictionary, reason: String) -> void:
	row["legal"] = false; row["ok"] = false; row["reason"] = reason

static func targets(state: Dictionary, graph, rules: Dictionary, resolver, bonus: int, card: String, own_id := "") -> Array:
	var actor := int(state["current_player_index"])
	var distances := PublicRoad.distances(graph,str(state["players"][actor]["current_cell_id"]))
	var result: Array = []
	for id in graph.get_property_ids():
		var p: Dictionary = state["properties"][id]; var catalog: Dictionary = graph.get_property(id)
		var row := _row(state,graph,id,distances,bonus); var owner := int(p["owner_id"]); var level := int(row["from_level"])
		# Bound UI size to actual nearby properties, without a Cartesian product.
		if int(row["distance"]) > 5+bonus: continue
		if card == "PURCHASE":
			row["choice_id"] = "purchase:"+id; row["to_owner"] = actor; row["to_name"] = state["players"][actor]["player_id"]
			row["price"] = market_price(p,catalog,rules,resolver); row["payee"] = owner; row["payee_name"] = row["from_name"]
			var after := p.duplicate(true); after["owner_id"] = actor
			row["property_changes"] = [_change(id,p,after)]; row["cash_changes"] = [_cash(state,actor,-int(row["price"]))]
			if owner >= 0: row["cash_changes"].append(_cash(state,owner,int(row["price"])))
			if row["from_type"] == "RESEARCH_INSTITUTE": row["research_cancelled_count"] = _pending_research(state,id); row["research_progress_after"] = 0
			row["description"] = "向%s支付%d购买%s，保留现有%d级建筑与原投入记录；不触发落地。" % [row["payee_name"],row["price"],id,level]
			if row["relation"] in ["SELF","TEAM"]: deny(row,"不能购买自己或队友的地产")
			elif owner >= 0 and state["players"][owner]["bankrupt"]: deny(row,"原地主已破产，产权状态需先完成结算")
			elif int(state["players"][actor]["cash"]) < int(row["price"]): deny(row,"现金不足，存款不会自动支取")
			result.append(row)
		elif card == "SWAP_HOUSE":
			if catalog["size"] != "STANDARD" or level < 1: continue
			if own_id.is_empty():
				if owner != actor: continue
				row["choice_id"] = "source:"+id; row["own_plot_id"] = id; row["own_cell_id"] = row["target_cell_id"]
				row["description"] = "选择自己的%d级住宅%s，再选择对方住宅；此步不消耗卡牌。" % [level,id]
				result.append(row); continue
			if not state["properties"].has(own_id) or owner < 0 or row["relation"] != "ENEMY" or state["players"][owner]["bankrupt"]: continue
			var own: Dictionary = state["properties"][own_id]; var own_catalog: Dictionary = graph.get_property(own_id)
			var own_row := _row(state,graph,own_id,distances,bonus)
			if own["owner_id"] != actor or own_catalog["size"] != "STANDARD" or int(own_row["from_level"]) < 1: continue
			row["choice_id"] = "swap:%s:%s" % [own_id,id]; row["own_plot_id"] = own_id; row["own_cell_id"] = own_row["target_cell_id"]; row["own_distance"] = own_row["distance"]
			var own_after := own.duplicate(true); var after := p.duplicate(true)
			own_after["building_state"]["level"] = level; after["building_state"]["level"] = own_row["from_level"]
			row["to_level"] = own_row["from_level"]; row["property_changes"] = [_change(own_id,own,own_after),_change(id,p,after)]
			row["description"] = "交换%s的%d级与%s的%d级住宅及楼层投入；双方土地、地权和地块效果不变。" % [own_id,own_row["from_level"],id,level]
			if not own_row["legal"]: deny(row,"自己的住宅超出可选道路范围")
			elif int(own_row["from_level"]) == level and Investment.basis_of(own)["layers"] == Investment.basis_of(p)["layers"]: deny(row,"两栋住宅的等级与楼层投入相同，没有可交换的变化")
			result.append(row)
		elif card == "CONVERT_LARGE":
			if catalog["size"] != "LARGE_TWO_TILE" or level < 1 or owner < 0 or state["players"][owner]["bankrupt"]: continue
			for type in rules["large_property"]["available_types"]:
				if type == row["from_type"]: continue
				var choice := row.duplicate(true); choice["target_type"] = type; choice["to_type"] = type; choice["choice_id"] = "convert:%s:%s" % [id,type]
				var after := p.duplicate(true); after["building_state"]["type"] = type
				choice["property_changes"] = [_change(id,p,after)]
				choice["research_cancelled_count"] = _pending_research(state,id) if row["from_type"] == "RESEARCH_INSTITUTE" else 0
				choice["research_progress_after"] = 0
				choice["description"] = "将%s的%d级%s改为%s，保留地权和投入；旧研究进度及未领成果取消，新研究从0开始。" % [id,level,TYPE_NAMES[row["from_type"]],TYPE_NAMES[type]]
				result.append(choice)
	return result

static func version(state: Dictionary, row: Dictionary, card: String, rules: Dictionary) -> String:
	var props: Array = [state["properties"][row["target_plot_id"]]]
	if not row["own_plot_id"].is_empty(): props.append(state["properties"][row["own_plot_id"]])
	var players: Array = []
	for p in state["players"]: players.append([p["current_cell_id"],p["cash"],p["bankrupt"]])
	# Pending research count is public; never serialize the hidden card IDs/order.
	return JSON.stringify([state["day"],state["current_player_index"],card,row,props,players,state["match_mode"],state["team_ids"],rules["standard_property"],rules["large_property"]])

static func apply(state: Dictionary, row: Dictionary, card: String, command: String) -> void:
	var id: String = row["target_plot_id"]; var p: Dictionary = state["properties"][id]
	if card == "PURCHASE":
		for cash in row["cash_changes"]: state["players"][cash["seat"]]["cash"] = cash["after"]
		if int(p["owner_id"]) == -1 and p["building_state"].is_empty() and not p.has("investment_basis"):
			p["investment_basis"] = {"land":row["price"],"layers":[],"history":"KNOWN_BANK_PURCHASE"}
		p["owner_id"] = row["to_owner"]
	elif card == "SWAP_HOUSE":
		var own_id: String = row["own_plot_id"]; var own: Dictionary = state["properties"][own_id]
		var own_basis := Investment.basis_of(own); var target_basis := Investment.basis_of(p); var levels: Array = [own["building_state"]["level"],p["building_state"]["level"]]
		var own_layers: Array = own_basis["layers"].duplicate(); own_basis["layers"] = target_basis["layers"].duplicate(); target_basis["layers"] = own_layers
		own["building_state"]["level"] = levels[1]; p["building_state"]["level"] = levels[0]
		own["investment_basis"] = own_basis; p["investment_basis"] = target_basis
		state["estate_state"]["building_instances"][own_id] = command+":"+own_id
		state["estate_state"]["building_instances"][id] = command+":"+id
	else:
		p["building_state"]["type"] = row["target_type"]
		state["estate_state"]["building_instances"][id] = command+":"+id
	if card != "SWAP_HOUSE" and (row["from_type"] == "RESEARCH_INSTITUTE" or row["to_type"] == "RESEARCH_INSTITUTE"):
		state["large_effect_state"]["research_turns_by_property"].erase(id)
		Supply.cancel_source_grants(state,"RESEARCH:"+id,command)
		state["pending_research_card_grants"] = state["pending_research_card_grants"].filter(func(grant): return grant.get("source_property_id") != id)

static func emit(state: Dictionary, row: Dictionary, card: String, command: String, outcome: String, divine_ids: Array) -> void:
	var s: Dictionary = state["estate_state"]; s["event_seq"] += 1
	var event := row.duplicate(true); event.erase("version")
	event.merge({"id":s["event_seq"],"kind":"ESTATE_CARD_RESULT","card_id":card,"card_name":NAMES[card],"command_id":command,"outcome":outcome,"divine_event_ids":divine_ids},true)
	if outcome == "FIZZLED":
		event["property_changes"] = []; event["cash_changes"] = []; event["research_cancelled_count"] = 0
		event["description"] = "本次用牌失败，已消耗卡牌与一次用牌机会；地产、现金和研究成果未改变。"
	s["events"].append(event)
	while s["events"].size() > 64: s["events"].pop_front()

static func validate(state: Dictionary, graph, rules: Dictionary = {}) -> bool:
	var s: Variant = state.get("estate_state")
	if not s is Dictionary or s.get("schema") != SCHEMA or not s.get("receipts") is Dictionary or not s.get("events") is Array or not s.get("building_instances") is Dictionary: return false
	for key in ["command_seq","event_seq"]:
		if not s.get(key) is int or s[key] < 0 or s[key] > 1000000: return false
	if s["event_seq"] != s["receipts"].size() or s["events"].size() != mini(64,s["event_seq"]): return false
	for command in s["receipts"]:
		if not command is String or not command.begins_with("estate:"): return false
		var number: String = command.trim_prefix("estate:")
		if not number.is_valid_int() or int(number) < 1 or int(number) > s["command_seq"]: return false
		var r: Variant = s["receipts"][command]
		if not r is Dictionary or not r.get("payload") is Array or r["payload"].size() != 3 or not r.get("version") is String or r.get("outcome") not in ["COMMITTED","FIZZLED"]: return false
		if not r["payload"][0] is int or r["payload"][0] < 0 or r["payload"][0] > 3 or r["payload"][1] not in CARDS or not r["payload"][2] is String: return false
	var previous: int = s["event_seq"]-s["events"].size()
	for event in s["events"]:
		if not event is Dictionary or event.get("id") != previous+1 or event.get("kind") != "ESTATE_CARD_RESULT" or not s["receipts"].has(event.get("command_id","")): return false
		if event.size() != EVENT_KEYS.size(): return false
		for key in event:
			if key not in EVENT_KEYS: return false
		for key in ["choice_id","target_plot_id","target_cell_id","property_name","own_plot_id","own_cell_id","from_name","to_name","from_type","to_type","target_type","relation","payee_name","reason","description","card_name"]:
			if not event.get(key) is String: return false
		if graph.get_property(event["target_plot_id"]).is_empty() or graph.get_cell(event["target_cell_id"]).is_empty(): return false
		if not event["own_plot_id"].is_empty() and (graph.get_property(event["own_plot_id"]).is_empty() or graph.get_cell(event["own_cell_id"]).is_empty()): return false
		for key in ["price","distance","own_distance","base_edges","effective_edges","bonus_edges","research_cancelled_count","research_progress_before","research_progress_after"]:
			if not event.get(key) is int or event[key] < 0: return false
		if not event.get("legal") is bool or not event.get("ok") is bool: return false
		var r: Dictionary = s["receipts"][event["command_id"]]
		if r["payload"] != [event.get("actor_seat"),event.get("card_id"),event.get("choice_id")] or r["outcome"] != event.get("outcome"): return false
		if not event.get("property_changes") is Array or not event.get("cash_changes") is Array or not event.get("divine_event_ids") is Array: return false
		for change in event["property_changes"]:
			if not change is Dictionary or graph.get_property(str(change.get("plot_id",""))).is_empty(): return false
			if change.size() != 7 or not change.get("type_before") is String or not change.get("type_after") is String: return false
			for k in ["owner_before","owner_after","level_before","level_after"]:
				if not change.get(k) is int: return false
			var large: bool = graph.get_property(change["plot_id"])["size"] != "STANDARD"
			var cap: int = int(rules.get("large_property" if large else "standard_property",{}).get("max_level",5 if large else 3))
			if change["owner_before"] < -1 or change["owner_before"] > 3 or change["owner_after"] < -1 or change["owner_after"] > 3 or change["level_before"] < 0 or change["level_before"] > cap or change["level_after"] < 0 or change["level_after"] > cap: return false
		for change in event["cash_changes"]:
			if not change is Dictionary or not change.get("seat") is int or change["seat"] < 0 or change["seat"] > 3: return false
			if change.size() != 4 or change.get("player_id") != state["players"][change["seat"]]["player_id"]: return false
			for k in ["before","after"]:
				if not change.get(k) is int or change[k] < 0: return false
		for id in event["divine_event_ids"]:
			if not id is int or id < 1 or id > state["divine_schedule"]["event_seq"]: return false
		previous = event["id"]
	var instances := {}
	for id in s["building_instances"]:
		var instance: Variant = s["building_instances"][id]
		if graph.get_property(str(id)).is_empty() or not instance is String or instances.has(instance): return false
		var split: PackedStringArray = instance.split(":")
		if split.size() != 3 or split[2] != id or not s["receipts"].has(split[0]+":"+split[1]): return false
		var receipt: Dictionary = s["receipts"][split[0]+":"+split[1]]
		if receipt["outcome"] != "COMMITTED" or receipt["payload"][1] not in ["SWAP_HOUSE","CONVERT_LARGE"] or id not in str(receipt["payload"][2]).split(":"): return false
		instances[instance] = true
	return true
