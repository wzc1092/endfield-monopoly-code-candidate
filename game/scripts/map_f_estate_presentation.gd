extends RefCounted
const DivineNotice = preload("res://scripts/map_f_divine_notice.gd")
const LABELS := {"PURCHASE":"购地卡", "SWAP_HOUSE":"换屋卡", "CONVERT_LARGE":"改建卡"}
const BUILDINGS := {"COMMERCIAL_CENTER":"商业中心", "ENERGY_CENTER":"能源中心", "RESEARCH_INSTITUTE":"研究所", "PARK":"公园", "":"空地"}

## Receipts and choices use only the public, versioned Match projection.
static func building_name(value: String) -> String:
	return str(BUILDINGS.get(value, "普通住宅"))

static func owner_name(seat: int, players: Array) -> String:
	if seat < 0: return "无主"
	return str(players[seat].get("player_id", "角色")) if seat < players.size() else "角色"

static func public_description(projection: Dictionary) -> String:
	# Localized names are attached by Playable to a copied public projection.
	# IDs remain unchanged in Match commands and evidence, never in prose.
	var replacements := {}
	var plot := str(projection.get("target_plot_id",projection.get("own_plot_id","")))
	var name := str(projection.get("property_name",""))
	if not plot.is_empty() and not name.is_empty(): replacements[plot] = name
	for change in projection.get("property_changes",[]):
		var id := str(change.get("plot_id",""))
		var public_name := str(change.get("property_name",""))
		if not id.is_empty() and not public_name.is_empty(): replacements[id] = public_name
	var ids: Array = replacements.keys()
	# LP3 IDs contain a P3 substring; replace longest first.
	ids.sort_custom(func(a,b): return str(a).length() > str(b).length())
	var description := str(projection.get("description",""))
	for id in ids: description = description.replace(str(id),str(replacements[id]))
	return description

static func change_text(changes: Array, players: Array) -> String:
	var lines: Array[String] = []
	for change in changes:
		var line := str(change.get("property_name", change.get("plot_id", "地产")))
		var before := int(change.get("owner_before", -1))
		var after := int(change.get("owner_after", -1))
		if before != after: line += " · %s → %s" % [owner_name(before, players), owner_name(after, players)]
		var old_type := str(change.get("type_before", ""))
		var new_type := str(change.get("type_after", ""))
		if old_type != new_type: line += "\n%s → %s" % [building_name(old_type), building_name(new_type)]
		var old_level := int(change.get("level_before", 0))
		var new_level := int(change.get("level_after", 0))
		line += "\n等级 %d → %d" % [old_level, new_level]
		lines.append(line)
	return "\n".join(lines)

static func cash_text(changes: Array, players: Array) -> String:
	var lines: Array[String] = []
	for change in changes:
		var name := str(change.get("player_id", owner_name(int(change.get("seat", -1)), players)))
		lines.append("%s现金 %d → %d" % [name, int(change.get("before", 0)), int(change.get("after", 0))])
	return "\n".join(lines)

static func target_item(card: String, preview: Dictionary, players: Array, source_stage := false) -> Dictionary:
	var legal := bool(preview.get("ok", preview.get("legal", false)))
	var plot := str(preview.get("target_plot_id", preview.get("own_plot_id", "")))
	var title := str(preview.get("property_name", plot))
	var summary := public_description(preview) if legal else str(preview.get("reason", "当前不可选"))
	var confirm := "确认使用" + str(LABELS.get(card, "卡牌"))
	var badge := "道路距离 %d / 范围 %d" % [int(preview.get("distance", -1)), int(preview.get("effective_edges", 5))]
	if not legal:
		return {"id":str(preview.get("choice_id", plot)), "title":title, "summary":summary, "badge":badge, "disabled":true, "confirm_label":confirm}
	if source_stage:
		title = "我的住宅 · " + title
		summary += "\n先选择这座住宅，下一步选择对方住宅；此时不耗卡。"
		confirm = "下一步 · 选择对方住宅"
	else:
		if card == "PURCHASE":
			summary += "\n购入费用 %d · 仅使用现金，存款不会自动取出。" % int(preview.get("price", 0))
			confirm = "确认支付 %d 并购入" % int(preview.get("price", 0))
		elif card == "SWAP_HOUSE":
			summary += "\n只交换建筑；两处土地的主人保持不变，不支付现金。"
			confirm = "确认交换这两座住宅"
		elif card == "CONVERT_LARGE":
			title += " · 改为" + building_name(str(preview.get("target_type", preview.get("type_after", ""))))
			summary += "\n保留等级与地权；改建研究所会重新计算研究进度。"
			confirm = "确认改建"
		var details := change_text(Array(preview.get("property_changes", [])), players)
		if not details.is_empty(): summary += "\n" + details
		var cash := cash_text(Array(preview.get("cash_changes", [])), players)
		if not cash.is_empty(): summary += "\n" + cash
		if int(preview.get("research_cancelled_count", 0)) > 0:
			summary += "\n将取消旧研究所未领取成果 %d 项。" % int(preview.research_cancelled_count)
	return {"id":str(preview.get("choice_id", plot)), "title":title, "summary":summary, "badge":badge, "disabled":not legal, "confirm_label":confirm}

static func linked_divine_ids(events: Array) -> Array[int]:
	var ids: Array[int] = []
	for event in events:
		for id in event.get("divine_event_ids", []):
			if int(id) not in ids: ids.append(int(id))
	return ids

static func collect(events: Array, players: Array, match_id: int, divine_events: Array) -> Array[Dictionary]:
	var notices: Array[Dictionary] = []
	for event in events:
		var card := str(event.get("card_id", ""))
		var actor := int(event.get("actor_seat", -1))
		var failed := str(event.get("outcome", "")) == "FIZZLED"
		var title := str(LABELS.get(card, "地产卡")) + (" · 未生效" if failed else " · 已生效")
		var description := public_description(event)
		var changes := change_text(Array(event.get("property_changes", [])), players)
		if not changes.is_empty(): description += "\n" + changes
		var cash := cash_text(Array(event.get("cash_changes", [])), players)
		if not cash.is_empty(): description += "\n" + cash
		var ids: Array = event.get("divine_event_ids", [])
		var linked: Array = divine_events.filter(func(e): return int(e.get("id", 0)) in ids)
		for detail in DivineNotice.collect(linked, players, match_id): description += "\n\n%s\n%s" % [str(detail.title), str(detail.description)]
		notices.append({"key":"%d:estate:%d" % [match_id, int(event.get("id", 0))], "profile":"", "kicker":"地产变更", "title":title, "description":description, "ai":bool(players[actor].get("is_ai", true)) if actor >= 0 and actor < players.size() else true})
	return notices
