extends RefCounted

## Public statement of already committed interest. Never recalculates interest,
## examines private hands, advances the day, or credits a wallet.
static func collect(events: Array, players: Array, match_id: int) -> Array:
	var notices: Array = []
	var all_ai := true
	for player in players:
		if not bool(player.get("is_ai",false)): all_ai = false
	for event in events:
		if event.get("kind") != "DAY_CLOSE_INTEREST" or int(event.get("total_interest",0)) <= 0: continue
		var day := int(event.get("completed_day",0))
		var lines: Array[String] = ["第%d日已结束，本次利息已存入各人的存款。" % day]
		for source in event.get("sources",[]):
			lines.append("%s · 利息 +%d；存款 %d → %d。" % [str(source.get("player_id","角色")),int(source["interest"]),int(source["deposit_before"]),int(source["deposit_after"])])
		lines.append("本次利息合计 %d；现金不变。" % int(event["total_interest"]))
		lines.append("只结算本次存活角色；确认不会再次入账。")
		notices.append({"key":"%d:day-close:%d" % [match_id,int(event.get("id",0))],"profile":"","kicker":"日结利息","title":"第%d日 · 存款利息已到账" % day,"description":"\n".join(lines),"ai":all_ai,"kind":"DAY_CLOSE_INTEREST"})
	return notices
