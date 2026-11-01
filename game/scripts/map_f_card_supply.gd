extends RefCounted

## Finite, persisted card instances. Hands remain a type-ID projection for old UI.
## All mutations use stable causal tokens; previews never draw or reserve.
const IDS := ["REMOTE_DIE","SUPER_DIE","MACHINE_WORKER","FREE","PRICE_HIKE","PORTAL","TURTLE","REVERSE","STAY","PURCHASE","SWAP_HOUSE","CONVERT_LARGE","INVITE_GOD","DISMISS_GOD","DIVINE_FAVOR","HIBERNATE","SLEEPWALK","RECOVERY"]
const PREVIOUS_ENABLED := ["REMOTE_DIE","SUPER_DIE","MACHINE_WORKER","FREE","PRICE_HIKE","PORTAL"]
const CONTROLS_ENABLED := ["REMOTE_DIE","SUPER_DIE","MACHINE_WORKER","FREE","PRICE_HIKE","PORTAL","TURTLE","REVERSE","STAY"]
const UTILITY_ENABLED := ["REMOTE_DIE","SUPER_DIE","MACHINE_WORKER","FREE","PRICE_HIKE","PORTAL","TURTLE","REVERSE","STAY","INVITE_GOD","DISMISS_GOD","RECOVERY"]
const ESTATE_ENABLED := ["REMOTE_DIE","SUPER_DIE","MACHINE_WORKER","FREE","PRICE_HIKE","PORTAL","TURTLE","REVERSE","STAY","INVITE_GOD","DISMISS_GOD","RECOVERY","PURCHASE","SWAP_HOUSE","CONVERT_LARGE"]
const ENABLED := ["REMOTE_DIE","SUPER_DIE","MACHINE_WORKER","FREE","PRICE_HIKE","PORTAL","TURTLE","REVERSE","STAY","INVITE_GOD","DISMISS_GOD","RECOVERY","PURCHASE","SWAP_HOUSE","CONVERT_LARGE","DIVINE_FAVOR","HIBERNATE","SLEEPWALK"]
const STARTER := ["REMOTE_DIE","MACHINE_WORKER","FREE"]
const SCHEMA := "map-f-card-supply/1"

static func initialize(state: Dictionary, legacy := false) -> bool:
	for player in state["players"]:
		if not player.get("hand") is Array or player["hand"].size() > 6: return false
		for card in player["hand"]:
			if card not in ENABLED: return false
	var supply := {"schema":SCHEMA,"enabled":ENABLED.duplicate(),"instances":{},"draw_order":[],"pending":[],"receipts":{},"recycle_index":0,"legacy_count":0,"consume_seq":0,"last_consume_root":""}
	for card in IDS:
		for source in ["NORMAL","SHOP"]:
			for number in (8 if source == "NORMAL" else 4):
				var id := "%s:%s:%d" % [source,card,number]
				supply["instances"][id] = {"card_id":card,"source":source,"zone":("DRAW" if source == "NORMAL" else "SHOP") if card in ENABLED else "RESERVED","seat":-1,"discard_root":""}
				if source == "NORMAL" and card in ENABLED: supply["draw_order"].append(id)
	_shuffle(supply["draw_order"],int(state["seed"]))
	state["card_supply"] = supply
	for seat in state["players"].size():
		var player: Dictionary = state["players"][seat]
		player["hand_instance_ids"] = []
		if legacy:
			for index in player["hand"].size():
				var id := "LEGACY:%d:%d" % [seat,index]
				supply["instances"][id] = {"card_id":player["hand"][index],"source":"LEGACY","zone":"HAND","seat":seat,"discard_root":""}
				player["hand_instance_ids"].append(id); supply["legacy_count"] += 1
		else:
			player["hand"] = []
			for card in STARTER:
				grant(state,seat,"STARTER",1,[card],"starter:%d:%s" % [seat,card])
				resolve(state,seat,"","starter-resolve:%d:%s" % [seat,card])
	return true

static func grant(state: Dictionary, seat: int, source: String, count: int, eligible: Array, token: String, root := "", only_if_room := false) -> Dictionary:
	if token.is_empty() or seat < 0 or seat >= state["players"].size() or count < 1 or count > 6: return {"ok":false}
	var supply: Dictionary = state["card_supply"]
	var signature := JSON.stringify([seat,source,count,eligible,root,only_if_room])
	if supply["receipts"].has(token):
		var old: Dictionary = supply["receipts"][token]
		return old.duplicate(true) if old.get("signature") == signature else {"ok":false}
	if root.is_empty(): root = token
	var ids: Array = []
	if not state["players"][seat]["bankrupt"] and (not only_if_room or state["players"][seat]["hand"].size() < 6):
		for _index in count:
			var id := _take(state,eligible,source == "SHOP",root)
			if id.is_empty(): break
			supply["instances"][id]["zone"] = "PENDING"; supply["instances"][id]["seat"] = seat; ids.append(id)
	if not ids.is_empty(): supply["pending"].append({"grant_id":token,"seat":seat,"source":source,"root":root,"instance_ids":ids.duplicate()})
	var receipt := {"ok":true,"signature":signature,"requested":count,"queued":ids.size(),"shortfall":count-ids.size(),"instance_ids":ids.duplicate()}
	supply["receipts"][token] = receipt
	supply["last_result"] = {"id":token,"recipient_seat":seat,"source":source,"requested":count,"queued":ids.size(),"shortfall":count-ids.size()}
	return receipt.duplicate(true)

## Public delivery counts only. Receipt signatures contain private eligibility and
## instance IDs, so neither signatures nor complete receipts may reach the UI.
static func public_results(state: Dictionary, excluded_ids: Dictionary = {}) -> Array:
	var results: Array = []
	var receipts: Dictionary = state.get("card_supply",{}).get("receipts",{})
	for token in receipts:
		if excluded_ids.has(token): continue
		var receipt: Dictionary = receipts[token]
		if not receipt.has("requested") or not receipt.has("shortfall") or not receipt.get("ok",false): continue
		var signature: Variant = JSON.parse_string(str(receipt.get("signature","")))
		if not signature is Array or signature.size() != 6: continue
		var seat := int(signature[0])
		if seat < 0 or seat >= state.get("players",[]).size(): continue
		var causal_root := str(signature[4])
		results.append({"id":str(token),"root":str(token) if causal_root.is_empty() else causal_root,"recipient_seat":seat,"source":str(signature[1]),"requested":int(receipt["requested"]),"queued":int(receipt.get("queued",0)),"shortfall":int(receipt["shortfall"])})
	return results

static func pending(state: Dictionary, seat: int) -> Dictionary:
	for batch in state.get("card_supply",{}).get("pending",[]):
		if int(batch["seat"]) != seat: continue
		var player: Dictionary = state["players"][seat]
		var id: String = batch["instance_ids"][0]
		var discardable: Array = player["hand_instance_ids"].duplicate()
		var reserved := _reserved(state,seat)
		discardable.erase(reserved)
		return {"grant_id":str(batch["grant_id"])+":"+id,"batch_id":batch["grant_id"],"recipient_seat":seat,"source":batch["source"],"card_id":state["card_supply"]["instances"][id]["card_id"],"instance_id":id,"batch_remaining":batch["instance_ids"].size(),"hand":player["hand"].duplicate(),"hand_instance_ids":player["hand_instance_ids"].duplicate(),"hand_limit":6,"discardable_instance_ids":discardable}
	return {}

static func resolve(state: Dictionary, seat: int, choice: String, token: String) -> Dictionary:
	var supply: Dictionary = state["card_supply"]
	var signature := JSON.stringify([seat,choice])
	if supply["receipts"].has(token):
		var old: Dictionary = supply["receipts"][token]
		return old.duplicate(true) if old.get("signature") == signature else {"ok":false}
	var offer := pending(state,seat)
	if offer.is_empty() or token.is_empty(): return {"ok":false}
	var player: Dictionary = state["players"][seat]
	var discard_id := ""
	if choice != "FORGO" and player["hand"].size() >= 6:
		for id in offer["discardable_instance_ids"]:
			if choice == id or choice == supply["instances"][id]["card_id"]: discard_id = id; break
		if discard_id.is_empty(): return {"ok":false,"error":"DISCARD_REQUIRED"}
	elif not choice.is_empty() and choice != "FORGO": return {"ok":false,"error":"CHOICE_NOT_NEEDED"}
	for index in supply["pending"].size():
		var batch: Dictionary = supply["pending"][index]
		if batch["grant_id"] != offer["batch_id"]: continue
		var id: String = batch["instance_ids"].pop_front()
		if not discard_id.is_empty(): discard(state,seat,discard_id,str(batch["root"]))
		if choice == "FORGO": _discard_instance(supply,id,str(batch["root"]))
		else:
			supply["instances"][id]["zone"] = "HAND"; supply["instances"][id]["seat"] = seat
			player["hand_instance_ids"].append(id); player["hand"].append(supply["instances"][id]["card_id"])
		if batch["instance_ids"].is_empty(): supply["pending"].remove_at(index)
		break
	var receipt := {"ok":true,"signature":signature,"outcome":"FORGONE" if choice == "FORGO" else "RECEIVED","instance_id":offer["instance_id"]}
	supply["receipts"][token] = receipt
	return receipt.duplicate(true)

static func discard(state: Dictionary, seat: int, instance_id: String, root: String) -> bool:
	var player: Dictionary = state["players"][seat]
	var index: int = player["hand_instance_ids"].find(instance_id)
	if index < 0: return false
	player["hand_instance_ids"].remove_at(index); player["hand"].remove_at(index)
	_discard_instance(state["card_supply"],instance_id,root)
	return true

static func discard_player(state: Dictionary, seat: int, root: String) -> void:
	for id in state["players"][seat]["hand_instance_ids"].duplicate(): discard(state,seat,id,root)
	var batches: Array = state["card_supply"]["pending"]
	for index in range(batches.size()-1,-1,-1):
		if int(batches[index]["seat"]) != seat: continue
		for id in batches[index]["instance_ids"]: _discard_instance(state["card_supply"],id,root)
		batches.remove_at(index)

static func stock(state: Dictionary, card: String) -> int:
	var count := 0
	for item in state["card_supply"]["instances"].values():
		if item["zone"] == "SHOP" and item["card_id"] == card: count += 1
	return count

static func offers(day: int) -> Array:
	var result: Array = ["REMOTE_DIE","MACHINE_WORKER","PORTAL"]
	var rotating := IDS.duplicate()
	for card in result: rotating.erase(card)
	for offset in 3:
		var card: String = rotating[posmod((day-1)*3+offset,rotating.size())]
		if card in ENABLED: result.append(card)
	return result

static func _take(state: Dictionary, eligible: Array, shop: bool, root: String) -> String:
	var supply: Dictionary = state["card_supply"]
	if shop:
		for id in supply["instances"]:
			var item: Dictionary = supply["instances"][id]
			if item["zone"] == "SHOP" and item["card_id"] in eligible: return id
		return ""
	for attempt in 2:
		for index in supply["draw_order"].size():
			var id: String = supply["draw_order"][index]
			if supply["instances"][id]["card_id"] in eligible:
				supply["draw_order"].remove_at(index); return id
		if attempt == 1: break
		var recycled: Array = []
		for id in supply["instances"]:
			var item: Dictionary = supply["instances"][id]
			if item["source"] == "NORMAL" and item["zone"] == "DISCARD" and item["card_id"] in eligible and item["discard_root"] != root:
				item["zone"] = "DRAW"; recycled.append(id)
		if recycled.is_empty(): break
		supply["recycle_index"] += 1
		_shuffle(recycled,int(state["seed"])+int(supply["recycle_index"])*7919)
		supply["draw_order"].append_array(recycled)
		supply["receipts"]["recycle:%d" % int(supply["recycle_index"])] = {"kind":"FILTERED_RECYCLE","root":root,"count":recycled.size()}
	return ""

static func _discard_instance(supply: Dictionary, id: String, root: String) -> void:
	supply["instances"][id]["zone"] = "DISCARD"; supply["instances"][id]["seat"] = -1; supply["instances"][id]["discard_root"] = root

static func _reserved(state: Dictionary, seat: int) -> String:
	if seat != int(state["current_player_index"]): return ""
	var card := str(state.get("pending_card_action",{}).get("card_id",""))
	var player: Dictionary = state["players"][seat]
	var index: int = player["hand"].find(card)
	return str(player["hand_instance_ids"][index]) if index >= 0 else ""

static func _shuffle(items: Array, seed: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	for index in range(items.size()-1,0,-1):
		var other := rng.randi_range(0,index); var item: Variant = items[index]; items[index] = items[other]; items[other] = item

static func validate(state: Dictionary, enabled: Array=ENABLED) -> bool:
	var s: Variant = state.get("card_supply")
	if not s is Dictionary or s.get("schema") != SCHEMA: return false
	if s.get("enabled") != enabled: return false
	for key in ["instances","receipts"]:
		if not s.get(key) is Dictionary: return false
	for key in ["draw_order","pending"]:
		if not s.get(key) is Array: return false
	for key in ["legacy_count","recycle_index","consume_seq"]:
		if not s.get(key) is int or s[key] < 0: return false
	if not s.get("last_consume_root") is String or s["legacy_count"] > 24: return false
	for token in s["receipts"]:
		if not token is String or token.is_empty() or not s["receipts"][token] is Dictionary: return false
	if s["instances"].size() != 216 + s["legacy_count"]: return false
	var located := {}; var expected := {}; var legacy := 0
	for card in IDS:
		for source in ["NORMAL","SHOP"]:
			for n in (8 if source == "NORMAL" else 4): expected["%s:%s:%d" % [source,card,n]] = [card,source]
	for id in s["instances"]:
		var item: Variant = s["instances"][id]
		if not id is String or not item is Dictionary or item.get("card_id") not in IDS or not item.get("seat") is int or not item.get("discard_root") is String: return false
		if expected.has(id):
			if [item.get("card_id"),item.get("source")] != expected[id]: return false
		elif item.get("source") == "LEGACY" and str(id).begins_with("LEGACY:") and item["card_id"] in enabled:
			var parts: PackedStringArray = str(id).split(":")
			if parts.size() != 3 or not parts[1].is_valid_int() or not parts[2].is_valid_int() or int(parts[1]) < 0 or int(parts[1]) > 3 or int(parts[2]) < 0 or int(parts[2]) > 5: return false
			legacy += 1
		else: return false
		if item.get("zone") not in ["DRAW","SHOP","RESERVED","HAND","PENDING","DISCARD"]: return false
		if item["card_id"] not in enabled and item["zone"] != "RESERVED": return false
		if item["card_id"] in enabled and item["zone"] == "RESERVED": return false
		if item["zone"] == "DRAW" and item["source"] != "NORMAL": return false
		if item["zone"] == "SHOP" and item["source"] != "SHOP": return false
		if item["zone"] in ["HAND","PENDING"]:
			if item["seat"] < 0 or item["seat"] >= 4 or state["players"][item["seat"]]["bankrupt"]: return false
		elif item["seat"] != -1: return false
	if legacy != s["legacy_count"]: return false
	for id in s["draw_order"]:
		if not _locate(s,located,id,"DRAW",-1): return false
	for seat in state["players"].size():
		var p: Dictionary = state["players"][seat]
		if not p.get("hand") is Array or not p.get("hand_instance_ids") is Array or p["hand"].size() > 6 or p["hand"].size() != p["hand_instance_ids"].size(): return false
		for index in p["hand"].size():
			var id: Variant = p["hand_instance_ids"][index]
			if not _locate(s,located,id,"HAND",seat) or s["instances"][id]["card_id"] != p["hand"][index]: return false
	var batches := {}
	for batch in s["pending"]:
		if not batch is Dictionary or not batch.get("grant_id") is String or batch["grant_id"].is_empty() or batches.has(batch["grant_id"]) or not batch.get("seat") is int or not batch.get("root") is String or not batch.get("source") is String or not batch.get("instance_ids") is Array or batch["instance_ids"].is_empty(): return false
		if not s["receipts"].has(batch["grant_id"]) or not s["receipts"][batch["grant_id"]].get("instance_ids") is Array: return false
		batches[batch["grant_id"]] = true
		for id in batch["instance_ids"]:
			if id not in s["receipts"][batch["grant_id"]]["instance_ids"]: return false
			if not _locate(s,located,id,"PENDING",batch["seat"]): return false
	for id in s["instances"]:
		if s["instances"][id]["zone"] in ["DRAW","HAND","PENDING"] and not located.has(id): return false
	return true

static func _locate(s: Dictionary, located: Dictionary, id: Variant, zone: String, seat: int) -> bool:
	if not id is String or not s["instances"].has(id) or located.has(id): return false
	if s["instances"][id]["zone"] != zone or s["instances"][id]["seat"] != seat: return false
	located[id] = true
	return true

static func migrate_enabled(state: Dictionary) -> bool:
	var supply: Variant = state.get("card_supply")
	if not supply is Dictionary: return false
	if supply.get("enabled") == ENABLED: return true
	if supply.get("enabled") == PREVIOUS_ENABLED:
		if not validate(state,PREVIOUS_ENABLED): return false
		_enable_batch(state,["TURTLE","REVERSE","STAY"],CONTROLS_ENABLED,30925,"enable-controls-v1")
	if supply.get("enabled") == CONTROLS_ENABLED:
		if not validate(state,CONTROLS_ENABLED): return false
		_enable_batch(state,["INVITE_GOD","DISMISS_GOD","RECOVERY"],UTILITY_ENABLED,40925,"enable-utility-v1")
	if supply.get("enabled") == UTILITY_ENABLED:
		if not validate(state,UTILITY_ENABLED): return false
		_enable_batch(state,["PURCHASE","SWAP_HOUSE","CONVERT_LARGE"],ESTATE_ENABLED,50925,"enable-estate-v1")
	if supply.get("enabled") != ESTATE_ENABLED or not validate(state,ESTATE_ENABLED): return false
	_enable_batch(state,["DIVINE_FAVOR","HIBERNATE","SLEEPWALK"],ENABLED,60925,"enable-final-v1")
	return true

static func _enable_batch(state: Dictionary, cards: Array, enabled: Array, seed_offset: int, token: String) -> void:
	var supply: Dictionary = state["card_supply"]; var appended: Array = []
	for id in supply["instances"]:
		var item: Dictionary = supply["instances"][id]
		if item["card_id"] not in cards: continue
		item["zone"] = "DRAW" if item["source"] == "NORMAL" else "SHOP"
		if item["source"] == "NORMAL": appended.append(id)
	_shuffle(appended,int(state["seed"])+seed_offset)
	supply["draw_order"].append_array(appended); supply["enabled"] = enabled.duplicate()
	supply["receipts"][token] = {"kind":"ENABLED_MIGRATION","normal_added":24,"shop_added":12}

static func research_eligible(level: int) -> Array:
	var allowed: Array = IDS.duplicate()
	if level <= 1: allowed = PREVIOUS_ENABLED + ["REVERSE","STAY","RECOVERY"]
	elif level == 2:
		for card in ["PURCHASE","DIVINE_FAVOR","HIBERNATE"]: allowed.erase(card)
	return allowed.filter(func(card): return card in ENABLED)

## Cancel only still-pending output from the retired research source. Issued
## hand cards remain owned; discarded instances retain this transaction root.
static func cancel_source_grants(state: Dictionary, source: String, token: String) -> int:
	var supply: Dictionary = state["card_supply"]; var receipt_id := "cancel-source:"+token+":"+source
	if supply["receipts"].has(receipt_id): return int(supply["receipts"][receipt_id]["count"])
	var count := 0; var batches: Array = supply["pending"]
	for index in range(batches.size()-1,-1,-1):
		if batches[index]["source"] != source: continue
		for id in batches[index]["instance_ids"]: _discard_instance(supply,id,token); count += 1
		batches.remove_at(index)
	supply["receipts"][receipt_id] = {"kind":"SOURCE_CANCELLED","source":source,"count":count}
	return count
