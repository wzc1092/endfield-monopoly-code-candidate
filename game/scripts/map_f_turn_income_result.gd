extends RefCounted

## Formats committed public owner-turn receipts. It does not inspect hands,
## draw cards, advance clocks, or infer that a pending card has been accepted.
static func collect(events: Array, players: Array, match_id: int, property_names: Dictionary = {}) -> Array:
	var notices: Array = []
	for event in events:
		var seat := int(event.get("seat",-1))
		if event.get("kind") != "OWNER_TURN_INCOME" or seat < 0 or seat >= players.size(): continue
		var player: Dictionary = players[seat]; var lines: Array[String] = []
		var names: Dictionary = property_names
		var energies: Array = event.get("energy_sources",[]); var studies: Array = event.get("research_sources",[])
		lines.append("第%d日 · %s的回合开始。" % [int(event.get("day",0)),str(player.get("player_id","角色"))])
		for index in energies.size():
			var source: Dictionary = energies[index]
			var label := str(names.get(str(source["property_id"]),"第%d处能源中心" % (index+1)))
			lines.append("%s · %d级：现金 +%d。" % [label,int(source["level"]),int(source["amount"])])
		if not energies.is_empty() or int(event.get("total_energy",0)) != 0:
			lines.append("能源收入合计 %d；现金 %d → %d。" % [int(event["total_energy"]),int(event["cash_before"]),int(event["cash_after"])])
			if not bool(event.get("energy_sources_verified",false)): lines.append("本次逐地产收入明细暂无法核对；以上合计为实际到账金额。")
		var supply_ids: Array[String] = []
		for index in studies.size():
			var source: Dictionary = studies[index]
			var label := str(names.get(str(source["property_id"]),"第%d处研究所" % (index+1)))
			lines.append("%s · %d级：研究进度 %d/%d → %d/%d。" % [label,int(source["level"]),int(source["progress_before"]),int(source["threshold"]),int(source["progress_after"]),int(source["threshold"])])
			if not bool(source.get("due",false)): continue
			if not bool(source.get("recorded",false)):
				lines.append("本次研究周期已完成，卡牌提供记录暂不可用。")
				continue
			supply_ids.append(str(source.get("grant_id","")))
			lines.append("本次研究周期完成：计划提供%d张，实际提供%d张待领，未提供%d张。" % [int(source["requested"]),int(source["queued"]),int(source["shortfall"])])
			if int(source["queued"]) > 0: lines.append("卡牌需另行确认领取；提供待领不表示已经加入手牌。")
			if int(source["shortfall"]) > 0: lines.append("当前合格卡牌不足；这次缺少的部分不会重新抽取。")
		notices.append({"key":"%d:turn-income:%d" % [match_id,int(event.get("id",0))],"profile":"","kicker":"回合收益","title":"%s · 回合开始明细" % str(player.get("player_id","角色")),"description":"\n".join(lines),"ai":bool(player.get("is_ai",false)),"kind":"OWNER_TURN_INCOME","supply_result_ids":supply_ids})
	return notices
