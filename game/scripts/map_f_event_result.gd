extends RefCounted

## Presentation only: describe a committed road event, never settle it again.
static func from_transition(before: Dictionary, after: Dictionary, card_names: Dictionary) -> Dictionary:
	var receipt: Dictionary = Dictionary(after.get("last_road_effect", {}))
	if receipt.is_empty() or receipt == Dictionary(before.get("last_road_effect", {})): return {}
	var seat := int(before.get("current_player_index", -1))
	if seat < 0 or seat != int(after.get("current_player_index", -2)): return {}
	var old_player: Dictionary = before.players[seat]
	var player: Dictionary = after.players[seat]
	var effect: Dictionary = Dictionary(receipt.get("effect", {}))
	var effect_id := str(receipt.get("effect_id", ""))
	var kind := str(effect.get("kind", ""))
	var linked_supply_ids: Array[String] = []
	var public_metrics: Array = []
	if kind == "CARD":
		# Link only this event's public supply result, never another gift or hand.
		var supplied: Dictionary = after.get("card_supply",{}).get("last_result",{})
		var expected := "road:%d:%d:%s" % [int(after.get("day",0)),seat,str(receipt.get("function_id",""))]
		if str(supplied.get("id","")) == expected and supplied.get("source") == "ROAD" and int(supplied.get("recipient_seat",-1)) == seat:
			linked_supply_ids.append(expected)
	var title := str(effect.get("label", "事件已完成"))
	var lines: Array[String] = ["%s · %s" % [str(player.get("player_id", "")), "魔法屋" if effect_id.begins_with("MAGIC_") else "随机事件"]]
	if kind == "CASH":
		var delta := int(player.cash) - int(old_player.cash)
		if bool(effect.get("character_talent_negated", false)):
			title = "佩丽卡 · 免除维护费用"
			lines.append("本次负现金事件被角色天赋免除，没有扣款。")
			if effect.has("quoted_delta"): lines.append("原定费用 %d；实际扣款 0。" % absi(int(effect.quoted_delta)))
		else:
			var nominal := int(effect.get("delta",0))
			if nominal < 0:
				title = title.get_slice(" ",0)
				lines.append("原定费用 %d；本次实际支出 %d。" % [absi(nominal),absi(delta)])
				if absi(delta) < absi(nominal): lines.append("现金不足，只扣至0；存款未动用，本次没有按租金破产处理。")
			else: lines.append("本次实际获得 %d" % delta)
		lines.append("现金：%d → %d" % [int(old_player.cash), int(player.cash)])
		lines.append("存款：%d（未动用）" % int(player.deposit))
		public_metrics.append({"text":"现金 %d → %d" % [int(old_player.cash),int(player.cash)]})
		public_metrics.append({"text":"存款 %d · 未动用" % int(player.deposit)})
	elif kind == "CARD":
		var card_id := str(effect.get("card_id", ""))
		var is_ai := bool(player.get("is_ai", false))
		var outcome := str(receipt.get("outcome", ""))
		match outcome:
			"SHORTFALL":
				title = "事件赠牌 · 未能提供"
				lines.append("本次事件已处理，但没有可提供的对应卡牌，未加入手牌。不会重新抽取其他结果。")
			"PENDING":
				title = "事件赠礼 · 待领取"
				lines.append("事件卡已固定，尚未加入手牌；接下来选择领取、替换或放弃。" if is_ai else "「%s」已固定，尚未加入手牌；接下来选择领取、替换或放弃。" % str(card_names.get(card_id,card_id)))
			"FORGONE":
				title = "已放弃事件新牌"
				lines.append("保留原手牌，本次事件已处理。")
			"COMMITTED":
				title = "事件赠礼 · 已领取"
				lines.append("电脑获得一张事件卡，具体手牌保持隐藏。" if is_ai else "获得「%s」" % str(card_names.get(card_id,card_id)))
			_: return {}
		if not is_ai:
			lines.append("手牌：%d → %d 张" % [Array(old_player.get("hand", [])).size(), Array(player.get("hand", [])).size()])
			if outcome == "COMMITTED":
				var remaining: Array = Array(player.get("hand", [])).duplicate()
				for old_card in Array(old_player.get("hand", [])):
					if remaining.has(old_card): remaining.erase(old_card)
					else: lines.append("已替换「%s」" % str(card_names.get(str(old_card), str(old_card))))
	else: return {}
	return {"key":"%s:%s:%s:%s:%s" % [str(after.get("seed", 0)), str(after.get("day", 0)), str(seat), str(receipt.get("function_id", "")), effect_id], "title":title, "description":"\n".join(lines), "kicker":"魔法屋 · 结果" if effect_id.begins_with("MAGIC_") else "随机事件 · 结果", "ai":bool(player.get("is_ai", false)), "receipt":receipt.duplicate(true), "supply_result_ids":linked_supply_ids,"public_metrics":public_metrics}
