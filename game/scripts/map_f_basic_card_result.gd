extends RefCounted
const NAMES := {"PRICE_HIKE":"涨价卡","REMOTE_DIE":"遥控骰子","SUPER_DIE":"超级骰子","MACHINE_WORKER":"机器工人","PORTAL":"随意门"}

## Publicly played cards only. No inventory order, opponent hand or random
## sampling enters the display. Failed effects use the existing divine notice.
static func from_transition(before: Dictionary, after: Dictionary, card := "", choice := "", target_name := "") -> Dictionary:
	var seat := int(before.get("current_player_index",-1))
	if seat < 0 or seat != int(after.get("current_player_index",-2)): return {}
	var old: Dictionary = before.players[seat]; var player: Dictionary = after.players[seat]
	if card.is_empty():
		for id in NAMES:
			if Array(old.hand).count(id) > Array(player.hand).count(id): card = id; break
	if not NAMES.has(card) or Array(old.hand).count(card) <= Array(player.hand).count(card): return {}
	var lines: Array[String] = ["%s使用了「%s」。" % [str(player.player_id),str(NAMES[card])]]
	var public_metrics: Array = []
	match card:
		"PRICE_HIKE":
			var bonus := int(after.card_effect_state.next_standard_rent_bonus_by_player.get(str(seat),0))
			if bonus <= int(before.card_effect_state.next_standard_rent_bonus_by_player.get(str(seat),0)): return {}
			lines.append("下一笔成功收取的普通地产租金增加%d%%；本次没有立即收款。" % bonus)
			public_metrics.append({"text":"下笔普通租金 +%d%%" % bonus})
		"REMOTE_DIE","SUPER_DIE":
			var points := int(after.card_effect_state.get("forced_die",0))
			if points <= 0 or after.get("phase") != "ROLL_DIE": return {}
			lines.append("本次骰子已设为%d点。确认此提示后按GO掷骰，随后沿实际道路移动。" % points)
			public_metrics.append({"text":"本次骰子 %d 点" % points})
		"MACHINE_WORKER":
			if choice.is_empty():
				for id in after.properties:
					if after.properties[id] != before.properties.get(id,{}): choice = str(id); break
			if not before.properties.has(choice) or not after.properties.has(choice): return {}
			var old_level := int(before.properties[choice].building_state.get("level",0)); var level := int(after.properties[choice].building_state.get("level",0))
			if level <= old_level: return {}
			lines.append("%s：%d级 → %d级，免费提升。" % [target_name if not target_name.is_empty() else choice,old_level,level])
			public_metrics.append({"text":"建筑 %d级 → %d级" % [old_level,level]})
			public_metrics.append({"text":"本次建造费用 0"})
		"PORTAL":
			var landing: Dictionary = after.get("pending_landing",{})
			if not landing.get("portal_arrival",false): return {}
			var destination := target_name if not target_name.is_empty() else str(landing.get("function",{}).get("function_id",player.current_cell_id))
			lines.append("已抵达%s。" % destination)
			lines.append("目的地服务尚需继续处理；传送不会自动存取款或购买商品。")
	lines.append("本次已消耗1张卡和一次主动用牌机会；继续仅关闭说明，不会再耗牌。")
	return {"key":"basic-card:%d:%d:%s" % [int(after.card_supply.get("consume_seq",0)),seat,card],"kind":"BASIC_CARD_RESULT","profile":"","kicker":"卡牌 · 结果","title":str(NAMES[card])+"已生效","description":"\n".join(lines),"public_metrics":public_metrics,"ai":bool(player.is_ai)}
