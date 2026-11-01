extends RefCounted

## Summarizes public receipts only; never executes or retries an effect.
const Portraits = preload("res://scripts/map_f_divine_portraits.gd")

static func collect(events: Array, players: Array, match_id: int) -> Array[Dictionary]:
	var notices: Array[Dictionary] = []
	var first_attachments := {}
	for event in events:
		if str(event.get("kind", "")) == "FIRST_ATTACHED": first_attachments[str(event.get("entity_id", ""))] = true
	for event in events:
		var kind := str(event.get("kind", ""))
		if kind in ["SPAWNED", "GATE_LATCHED"]: continue # Road markers and persistent countdown show these.
		if kind in ["ATTACHED", "TRANSFERRED"] and first_attachments.has(str(event.get("entity_id", ""))): continue
		var profile := str(event.get("profile_id", ""))
		var seat := int(event.get("seat", -1))
		var player: Dictionary = players[seat] if seat >= 0 and seat < players.size() else {}
		var description := str(event.get("description", ""))
		if not player.is_empty(): description = "同行角色：%s\n%s" % [str(player.get("player_id", "")), description]
		for change in event.get("cash_changes", []):
			var affected := int(change.get("seat", -1))
			if affected >= 0 and affected < players.size():
				description += "\n%s · 现金 %d → %d（%+d）" % [str(players[affected].get("player_id", "")), int(change.get("before", 0)), int(change.get("after", 0)), int(change.get("delta", 0))]
		for change in event.get("property_changes", []):
			var old_owner := int(change.get("owner_before", -1))
			var new_owner := int(change.get("owner_after", -1))
			var old_name := str(players[old_owner].get("player_id", "")) if old_owner >= 0 and old_owner < players.size() else "无主"
			var new_name := str(players[new_owner].get("player_id", "")) if new_owner >= 0 and new_owner < players.size() else "无主"
			description += "\n建筑等级 %d → %d" % [int(change.get("level_before", 0)), int(change.get("level_after", 0))]
			if old_owner != new_owner: description += " · %s → %s" % [old_name, new_name]
		if not Dictionary(event.get("card_result", {})).is_empty():
			description += "\n使用结果：卡牌已消耗，效果未生效。" if str(event.card_result.get("outcome", "")) == "FIZZLED" else ""
		if kind != "RETIRED": description += "\n" + Portraits.countdown(int(event.get("remaining_move_gates", 0)))
		if str(event.get("effect_status", "")) == "UNIMPLEMENTED": description += "\n该效果尚未接入，此提示不代表效果已经执行。"
		var title := "%s · %s" % [Portraits.display_name(profile), Portraits.role(profile)]
		if kind == "RETIRED": title += "离场"
		notices.append({"key":"%d:%d" % [match_id, int(event.get("id", 0))], "profile":profile, "title":title, "description":description, "ai":bool(player.get("is_ai", true)), "kind":kind, "reason":str(event.get("reason", ""))})
	return notices
