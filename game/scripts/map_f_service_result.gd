extends RefCounted

## Describe only an explicit, successful bank/property operation. Results never
## execute services and never infer a paid purchase from unrelated divine changes.
const BUILDINGS := {"COMMERCIAL_CENTER":"商业中心","ENERGY_CENTER":"能源中心","RESEARCH_INSTITUTE":"研究所","PARK":"公园"}

static func from_transition(before: Dictionary, after: Dictionary, context: Dictionary) -> Dictionary:
	if before == after: return {}
	var seat := int(before.get("current_player_index",-1))
	if seat < 0 or seat != int(after.get("current_player_index",-2)) or seat >= before.get("players",[]).size() or seat >= after.get("players",[]).size(): return {}
	var old: Dictionary = before.players[seat]; var player: Dictionary = after.players[seat]
	var kind := str(context.get("kind","")); var action := str(context.get("action",""))
	var cash_delta := int(player.cash)-int(old.cash)
	var deposit_delta := int(player.deposit)-int(old.deposit)
	var lines: Array[String] = [str(player.get("player_id",""))]
	var title := ""; var kicker := ""; var property_id := str(context.get("property_id",""))
	var payment_line := ""
	if kind == "BANK":
		if action not in ["DEPOSIT","WITHDRAW"] or cash_delta+deposit_delta != 0 or cash_delta == 0: return {}
		if (action == "DEPOSIT" and deposit_delta <= 0) or (action == "WITHDRAW" and cash_delta <= 0): return {}
		var label := "存入" if action == "DEPOSIT" else "取出"
		title = "银行%s完成" % label; kicker = "银行 · 结果"
		payment_line = "本次%s %d。" % [label,absi(cash_delta)]
		lines.append(payment_line)
		lines.append("只是现金与存款互转，总资金不变。")
	elif kind in ["STANDARD_PROPERTY","LARGE_PROPERTY"]:
		if action not in ["BUY_CONFIRM","BUY_AND_BUILD_CONFIRM","UPGRADE_CONFIRM","RECLAIM_CONFIRM"]: return {}
		var old_plot: Dictionary = before.get("properties",{}).get(property_id,{})
		var plot: Dictionary = after.get("properties",{}).get(property_id,{})
		if old_plot.is_empty() or plot.is_empty() or cash_delta >= 0: return {}
		var old_building: Dictionary = old_plot.get("building_state",{})
		var building: Dictionary = plot.get("building_state",{})
		var old_level := int(old_building.get("level",0)); var level := int(building.get("level",0))
		var property_name := str(context.get("property_name",property_id))
		var building_name := str(BUILDINGS.get(str(building.get("type","")),"普通住宅")) if level > 0 else "未建空地"
		var names := {"BUY_CONFIRM":"购买建房","BUY_AND_BUILD_CONFIRM":"购买建房","UPGRADE_CONFIRM":"建造升级","RECLAIM_CONFIRM":"接管地产"}
		title = "%s已结算" % names[action]; kicker = "大型地产 · 结果" if kind == "LARGE_PROPERTY" else "普通地产 · 结果"
		lines.append("地块：%s" % property_name)
		payment_line = "本次实际支付 %d。" % -cash_delta
		lines.append(payment_line)
		lines.append("建筑最终状态：%s · %d级 → %d级。" % [building_name,old_level,level])
		var owner := int(plot.get("owner_id",-1))
		var owner_name := "无主" if owner < 0 else str(after.players[owner].get("player_id",""))
		lines.append("当前归属：%s。" % owner_name)
		if action == "RECLAIM_CONFIRM": lines.append("仅支付接管地价，原建筑类型与等级保留。")
		if str(building.get("type","")) == "RESEARCH_INSTITUTE" and old_level >= 3 and action == "UPGRADE_CONFIRM": lines.append("本次升级不增加产卡速度或种类，也没有立即赠牌。")
	else: return {}
	var cash_line := "现金：%d → %d" % [int(old.cash),int(player.cash)]
	var deposit_line := "存款：%d → %d" % [int(old.deposit),int(player.deposit)]
	lines.append("%s；%s。" % [cash_line,deposit_line])
	var public_metrics: Array = [{"text":cash_line.replace("：", "\n")},{"text":deposit_line.replace("：", "\n")},{"text":payment_line}]
	return {"key":JSON.stringify([kind,before.get("day"),seat,action,property_id,old.cash,player.cash,old.deposit,player.deposit]),"kind":kind+"_RESULT","title":title,"kicker":kicker,"description":"\n".join(lines),"ai":bool(old.get("is_ai",false)),"public_metrics":public_metrics}
