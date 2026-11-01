extends RefCounted

## One frozen final-landing post slot, after payment/voluntary action and before gate end.
static func apply(state: Dictionary, context: Dictionary, rules: Dictionary) -> Dictionary:
	var profile := str(context.get("profile_id","")); var id := str(context.get("property_id","")); var seat := int(state["current_player_index"])
	if profile not in ["FORTUNE","ANGEL","DEMON","LAND"] or id.is_empty() or state["players"][seat]["bankrupt"]: return {"changed":false}
	var runtime: Dictionary = state["properties"][id]
	var before := runtime.duplicate(true); var building: Dictionary = runtime["building_state"].duplicate(true)
	var owner := int(runtime["owner_id"]); var owner_at_landing := int(context["owner_at_landing"])
	var size := str(context["size"]); var level := int(building.get("level",0))
	var friendly: bool = owner == seat or (owner >= 0 and state.get("match_mode","FFA")=="TEAM_2V2" and state["team_ids"][owner]==state["team_ids"][seat] and not state["players"][owner]["bankrupt"])
	var was_friendly: bool = owner_at_landing == seat or (owner_at_landing >= 0 and state.get("match_mode","FFA")=="TEAM_2V2" and state["team_ids"][owner_at_landing]==state["team_ids"][seat] and not state["players"][owner_at_landing]["bankrupt"])
	var basis := basis_of(runtime)
	if profile in ["FORTUNE","ANGEL"]:
		if owner_at_landing < 0 or owner != owner_at_landing or owner < 0 or (profile=="FORTUNE" and (not friendly or not was_friendly)): return {"changed":false}
		var max_level := int(rules["standard_property" if size=="STANDARD" else "large_property"]["max_level"])
		if level >= max_level or (size!="STANDARD" and (level==0 or str(building.get("type","")) not in rules["large_property"]["available_types"])): return {"changed":false}
		if size=="STANDARD" and level==0: building={"kind":"STANDARD_OUTPOST","tier":context["tier"],"level":0}
		building["level"] = level+1; basis["layers"].append(0)
	elif profile=="DEMON":
		if level<=0: return {"changed":false}
		if size=="STANDARD" and str(building.get("kind",""))!="STANDARD_OUTPOST": return {"changed":false}
		if size!="STANDARD" and str(building.get("type","")) not in rules["large_property"]["available_types"]: return {"changed":false}
		building["level"]=level-1
		if level==1: building={}
		if not basis["layers"].is_empty(): basis["layers"].pop_back()
	elif profile=="LAND":
		if friendly: return {"changed":false}
		runtime["owner_id"]=seat
		if owner<0: basis={"land":0,"layers":[],"history":"KNOWN_FROM_NEUTRAL_CLAIM"}; for_zero_layers(basis,level)
	runtime["building_state"]=building; runtime["investment_basis"]=basis
	state["properties"][id]=runtime
	# Research progress remains on a surviving unchanged owner/type; cleared on demolition/transfer.
	var old_type := str(before["building_state"].get("type",""))
	var new_type := str(building.get("type",""))
	if old_type=="RESEARCH_INSTITUTE" and (int(runtime["owner_id"])!=owner or new_type!=old_type):
		state["large_effect_state"]["research_turns_by_property"].erase(id)
	return {"changed":true,"property_changes":[{"property_id":id,"owner_before":owner,"owner_after":runtime["owner_id"],"level_before":level,"level_after":int(building.get("level",0)),"type_before":old_type,"type_after":new_type}],"new_park_level":int(building.get("level",0)) if new_type=="PARK" and profile in ["FORTUNE","ANGEL"] else 0}

static func for_zero_layers(basis: Dictionary, level: int) -> void:
	for _index in level: basis["layers"].append(0)

static func basis_of(runtime: Dictionary) -> Dictionary:
	if runtime.get("investment_basis") is Dictionary: return runtime["investment_basis"].duplicate(true)
	var layers: Array=[]
	for _index in int(runtime.get("building_state",{}).get("level",0)): layers.append(null)
	return {"land":null,"layers":layers,"history":"LEGACY_UNKNOWN"}

static func record_paid(before: Dictionary, after: Dictionary, cost: int, size: String, action: String, rules: Dictionary) -> Dictionary:
	var basis := basis_of(before); var old_level := int(before.get("building_state",{}).get("level",0)); var new_level := int(after.get("building_state",{}).get("level",0))
	if int(before["owner_id"])==-1:
		if action=="BUY_CONFIRM": basis={"land":cost,"layers":[0],"history":"KNOWN_PURCHASE"}
		elif action=="BUY_AND_BUILD_CONFIRM": basis={"land":int(rules["large_property"]["purchase"]),"layers":[int(rules["large_property"]["build"])],"history":"KNOWN_PURCHASE"}
		else: basis["land"]=cost
	elif new_level>old_level: basis["layers"].append(cost)
	return basis

static func valid_basis(runtime: Dictionary) -> bool:
	if not runtime.has("investment_basis"): return true
	var basis: Variant=runtime["investment_basis"]
	if not basis is Dictionary or not basis.get("layers") is Array or not basis.get("history") is String: return false
	if basis.get("land")!=null and (not basis["land"] is int or basis["land"]<0): return false
	if basis["layers"].size()!=int(runtime.get("building_state",{}).get("level",0)): return false
	for amount in basis["layers"]:
		if amount!=null and (not amount is int or amount<0): return false
	return true
