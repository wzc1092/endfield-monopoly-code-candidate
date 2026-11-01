extends RefCounted

## Read-only receipt built from a frozen offer and an already committed turn.
## It never pays rent, inspects card identities, or changes saved game state.
const BUILDINGS := {"COMMERCIAL_CENTER":"商业中心","ENERGY_CENTER":"能源中心","RESEARCH_INSTITUTE":"研究所","PARK":"公园"}

static func from_transition(before: Dictionary, after: Dictionary, offer: Dictionary, choice := "", property_names: Dictionary = {}) -> Dictionary:
	if offer.get("outcome") != "RENT_DUE" or before.get("phase") != "RESOLVE_FINAL_LANDING" or after.get("phase") == "RESOLVE_FINAL_LANDING": return {}
	var seat := int(before.get("current_player_index",-1)); var landlord := int(offer.get("landlord_id",-1))
	var old_players: Array = before.get("players",[]); var players: Array = after.get("players",[])
	if seat < 0 or landlord < 0 or seat >= old_players.size() or landlord >= old_players.size() or players.size() != old_players.size(): return {}
	var old: Dictionary = old_players[seat]; var now: Dictionary = players[seat]
	var old_owner: Dictionary = old_players[landlord]; var owner: Dictionary = players[landlord]
	var bankrupt: bool = not bool(old.get("bankrupt",false)) and bool(now.get("bankrupt",false))
	var cash := maxi(0,int(old.get("cash",0))-int(now.get("cash",0)))
	var deposit := maxi(0,int(old.get("deposit",0))-int(now.get("deposit",0)))
	var actual := int(owner.get("cash",0))+int(owner.get("deposit",0))-int(old_owner.get("cash",0))-int(old_owner.get("deposit",0))
	var due := int(offer.get("rent_due",0)); var title := "租金结算完成"
	var reason := ""
	if offer.get("team_rent_exempt",false): title = "队友地产 · 本次免租"; reason = "队友免租，不消耗免费卡、涨价或公园减免。"
	elif offer.get("divine_rent_exempt",false): title = "财神同行 · 本次免租"; reason = "财神免租，不消耗免费卡、涨价或公园减免。"
	elif offer.get("bare_land_no_rent",false): title = "未建空地 · 无需缴租"; reason = "这块地尚未建房，本次不收租金。"
	elif choice == "FREE" or (actual == 0 and due > 0 and not bankrupt): title = "免费卡 · 本次免租"; reason = "免费卡免除本笔租金，双方钱包未因此变化。"
	if bankrupt: title = "%s已破产" % str(now.get("player_id","角色"))
	var lines: Array[String] = ["到访角色：%s\n本次收款地主：%s" % [str(now.get("player_id","")),str(owner.get("player_id",""))]]
	if not reason.is_empty(): lines.append(reason)
	var payment_line := "本笔应付租金 %d；实际转交 %d。" % [due,actual]
	lines.append(payment_line)
	lines.append("转交明细：现金 %d ＋ 存款 %d。" % [cash,deposit])
	var payer_cash_line := "现金 %d → %d" % [int(old.get("cash",0)),int(now.get("cash",0))]
	var payer_deposit_line := "存款 %d → %d" % [int(old.get("deposit",0)),int(now.get("deposit",0))]
	var owner_cash_line := "现金 %d → %d" % [int(old_owner.get("cash",0)),int(owner.get("cash",0))]
	var owner_deposit_line := "存款 %d → %d" % [int(old_owner.get("deposit",0)),int(owner.get("deposit",0))]
	lines.append("%s：%s；%s。" % [str(now.get("player_id","")),payer_cash_line,payer_deposit_line])
	lines.append("%s：%s；%s。" % [str(owner.get("player_id","")),owner_cash_line,owner_deposit_line])
	var public_metrics: Array = [
		{"text":"%s\n%s\n%s" % [str(now.get("player_id","")),payer_cash_line,payer_deposit_line]},
		{"text":"%s\n%s\n%s" % [str(owner.get("player_id","")),owner_cash_line,owner_deposit_line]},
		{"text":payment_line.replace("；", "\n")},
	]
	var released: Array = []; var groups := {}; var preserved := true
	if bankrupt:
		lines.append("因现金不足，%s已破产；全部现金和存款交给本次地主。" % str(now.get("player_id","")))
		for id in before.get("properties",{}):
			var old_plot: Dictionary = before["properties"][id]; var plot: Dictionary = after.get("properties",{}).get(id,{})
			if old_plot.get("owner_id") != seat or plot.get("owner_id") != -1: continue
			var old_building: Dictionary = old_plot.get("building_state",{}); var building: Dictionary = plot.get("building_state",{})
			preserved = preserved and old_building == building
			var level := int(building.get("level",0)); var type := str(building.get("type",""))
			var label := "%s%d级" % [str(BUILDINGS.get(type,"普通住宅")),level] if level > 0 else "未建空地"
			groups[label] = int(groups.get(label,0))+1
			released.append({"plot_id":id,"property_name":str(property_names.get(id,id)),"type":type,"level":level,"building_preserved":old_building == building})
		lines.append("全部 %d 处地产已变为无主；%s。" % [released.size(),"建筑类型和等级全部保留" if preserved else "建筑状态请见各地块明细"])
		var labels: Array = groups.keys(); labels.sort()
		for label in labels: lines.append("%s × %d" % [label,int(groups[label])])
	# Before settlement the movement transaction may still own the landing;
	# after.pending_landing then holds that same, now committed, actual cell.
	var landing_id := str(before.get("pending_landing",{}).get("cell_id",""))
	if landing_id.is_empty(): landing_id = str(after.get("pending_landing",{}).get("cell_id",""))
	var key := "rent:" + JSON.stringify([before.get("seed",0),before.get("day",0),seat,landlord,landing_id,choice,int(old.get("cash",0)),int(now.get("cash",0)),int(old.get("deposit",0)),int(now.get("deposit",0)),int(old_owner.get("cash",0)),int(owner.get("cash",0)),int(old_owner.get("deposit",0)),int(owner.get("deposit",0))])
	return {"key":key,"kicker":"租金 · 结果","title":title,"description":"\n".join(lines),"ai":bool(old.get("is_ai",false)),"kind":"RENT_RESULT","payer_seat":seat,"landlord_seat":landlord,"due":due,"actual_transferred":actual,"cash_transferred":cash,"deposit_transferred":deposit,"bankrupt":bankrupt,"released_properties":released,"buildings_preserved":preserved,"public_metrics":public_metrics}
