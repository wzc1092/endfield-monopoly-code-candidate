extends RefCounted

## Public control-card previews and receipts. Never mutates match state.
const LABELS := {"TURTLE":"乌龟卡", "REVERSE":"转向卡", "STAY":"停留卡", "SUPER_DIE":"超级骰子", "HIBERNATE":"冬眠卡", "SLEEPWALK":"梦游卡"}
const MENTAL_NAMES := {"HIBERNATE":"冬眠", "SLEEPWALK":"梦游", "":"清醒"}

static func target_item(preview: Dictionary) -> Dictionary:
	var legal := bool(preview.get("ok", preview.get("legal", false)))
	var relation := str({"SELF":"自己", "TEAM":"队友", "ENEMY":"对手"}.get(str(preview.get("relation", "")), "角色"))
	var text := str(preview.get("description", "")) if legal else str(preview.get("reason", "当前不可选"))
	var card := str(preview.get("card_id", ""))
	if legal and card == "TURTLE": text += "\n剩余行走次数：%d → %d" % [int(preview.get("remaining_before", 0)), int(preview.get("remaining_after", 3))]
	if legal and card == "REVERSE": text += "\n下一次先%s" % str(preview.get("next_location_name", "沿反向道路前进"))
	var distance := int(preview.get("distance", -1))
	if legal and card in ["HIBERNATE", "SLEEPWALK"]:
		text += "\n%s → %s · 持续%d次正常行动" % [str(MENTAL_NAMES.get(str(preview.get("mental_kind_before", "")), "清醒")), str(MENTAL_NAMES.get(card, "精神状态")), int(preview.get("remaining_after", 2))]
		text += "\n期间不能用牌、主动买地或办理商店等服务；收租、研究及必须支付的租金照常。"
		if str(preview.get("relation", "")) == "SELF": text += "\n对自己使用后，本次准备阶段不能再用其他牌。"
	var badge := "道路距离 %d / 范围 %d" % [distance, int(preview.get("effective_edges", 5))] if distance >= 0 else "超出可选范围"
	if str(preview.get("range_kind", "")) == "MAPWIDE": badge = "全图范围"
	return {"id":str(preview.get("seat", -1)), "title":"%s · %s" % [str(preview.get("player_id", "角色")), relation], "summary":text, "badge":badge, "disabled":not legal, "confirm_label":"确认对%s使用%s" % [str(preview.get("player_id", "角色")), str(LABELS.get(card, "卡牌"))]}

static func mental_text(status: Dictionary) -> String:
	var active := bool(status.get("gate_active", false))
	var kind := str(status.get("latched_kind", "")) if active else str(status.get("kind", ""))
	if kind.is_empty(): return ""
	var name := str(MENTAL_NAMES.get(kind, "精神状态"))
	var remaining := int(status.get("remaining_move_gates", 0))
	if active and remaining == 0: return "%s · 本次行动结束后清醒" % name
	return "%s · 本次及后续%d次" % [name,remaining] if active else "%s剩%d次行动" % [name,remaining]

static func status_text(status: Dictionary) -> String:
	var parts: Array[String] = []
	if int(status.get("turtle_remaining", 0)) > 0: parts.append("缓行剩%d次" % int(status.turtle_remaining))
	if bool(status.get("stay_pending", false)): parts.append("下次停留")
	if not str(status.get("reverse_next_cell_id", "")).is_empty(): parts.append("下次转向")
	return " · ".join(parts)

static func collect(events: Array, players: Array, match_id: int) -> Array[Dictionary]:
	var notices: Array[Dictionary] = []
	for event in events:
		var actor := int(event.get("actor_seat", -1))
		var target := int(event.get("target_seat", -1))
		var name := str(players[target].get("player_id", "角色")) if target >= 0 and target < players.size() else "角色"
		var title := "%s · %s" % [name, str(LABELS.get(str(event.get("card_id", "")), event.get("display_name", "卡牌效果")))]
		if str(event.get("kind", "")) == "MOVE_SKIPPED": title = "%s · 本回合不移动" % name
		if str(event.get("kind", "")) == "MENTAL_EXPIRED": title = "%s · 已恢复清醒" % name
		if str(event.get("kind", "")) == "SERVICE_BYPASSED": title = "%s · 本次服务未办理" % name
		var description := str(event.get("description", ""))
		if str(event.get("card_id", "")) == "TURTLE" and str(event.get("kind", "")) == "CARD_RESULT":
			description += "\n缓行剩余次数：%d → %d" % [int(event.get("remaining_before",0)),int(event.get("remaining_after",0))]
		notices.append({"key":"%d:control:%d" % [match_id, int(event.get("id", 0))], "profile":"", "kicker":"卡牌效果", "title":title, "description":description, "ai":bool(players[actor].get("is_ai", true)) if actor >= 0 and actor < players.size() else true})
	return notices
