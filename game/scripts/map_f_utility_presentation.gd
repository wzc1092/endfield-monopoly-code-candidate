extends RefCounted
const Portraits = preload("res://scripts/map_f_divine_portraits.gd")
const DivineNotice = preload("res://scripts/map_f_divine_notice.gd")
const LABELS := {"INVITE_GOD":"请神卡", "DISMISS_GOD":"送神卡", "RECOVERY":"恢复卡", "DIVINE_FAVOR":"神眷卡"}
const EFFECT_LABELS := {"STAY":"停留", "TURTLE":"乌龟缓行", "HIBERNATE":"冬眠", "SLEEPWALK":"梦游"}

## Presentation only: use the exact public target/version supplied by Match.
static func target_item(card: String, preview: Dictionary, players: Array = []) -> Dictionary:
	var legal := bool(preview.get("ok",preview.get("legal",false)))
	var profile := str(preview.get("profile_id", ""))
	var name := str(preview.get("player_id", "角色"))
	var relation := str({"SELF":"自己","TEAM":"队友","ENEMY":"对手"}.get(str(preview.get("relation", "")),"角色"))
	var title := "%s · %s" % [name,relation]
	var summary := str(preview.get("description", "")) if legal else str(preview.get("reason", "当前不可选"))
	var confirm_label := "确认使用%s" % str(LABELS.get(card, "卡牌"))
	if card in ["INVITE_GOD", "DIVINE_FAVOR"]:
		title = "%s · %s" % [Portraits.display_name(profile),Portraits.role(profile)]
		var replaced := str(preview.get("replaced_profile_id", ""))
		if not replaced.is_empty(): summary += "\n原同行%s将退场。" % Portraits.display_name(replaced)
		confirm_label = "确认邀请%s" % Portraits.display_name(profile)
		if card == "DIVINE_FAVOR":
			var old_host := int(preview.get("old_host", -1))
			var old_name := str(players[old_host].get("player_id", "角色")) if old_host >= 0 and old_host < players.size() else "路上待访"
			summary += "\n原同行对象：%s\n转来后保留剩余%d次，已领取的首次奖励不会重复发放。" % [old_name, int(preview.get("remaining_after", 0))]
			confirm_label = "确认让%s转来同行" % Portraits.display_name(profile)
	elif card == "DISMISS_GOD":
		summary += "\n当前同行：%s · %s" % [Portraits.display_name(profile),Portraits.role(profile)]
		confirm_label = "确认送走%s的%s" % [name,Portraits.display_name(profile)]
	elif card == "RECOVERY":
		var effect_id := str(preview.get("effect_id", ""))
		if effect_id == "MENTAL": effect_id = str(preview.get("mental_kind_before", ""))
		var effect := str(EFFECT_LABELS.get(effect_id,preview.get("display_name", "控制状态")))
		title += " · " + effect
		if legal: summary += "\n%s剩余次数：%d → %d\n其他控制状态和同行干员保留。" % [effect,int(preview.get("remaining_before",0)),int(preview.get("remaining_after",0))]
		confirm_label = "确认解除%s的%s" % [name,effect]
	var distance := int(preview.get("distance",-1))
	var badge := "当前不可到达" if distance < 0 else "道路距离 %d" % distance
	if str(preview.get("range_kind", "")) == "NEAREST_FINITE": badge += " · 最近的现存干员"
	elif str(preview.get("range_kind", "")) == "MAPWIDE": badge = "全图可见干员 · 转移现有实体"
	elif int(preview.get("effective_edges",0)) > 0: badge += " / 范围 %d" % int(preview.effective_edges)
	return {"id":str(preview.get("choice_id", "")), "title":title, "summary":summary, "badge":badge, "disabled":not legal, "confirm_label":confirm_label, "portrait":Portraits.deity_portrait(profile) if not profile.is_empty() else null}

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
		var title := str(LABELS.get(card, "卡牌结果")) + (" · 未生效" if str(event.get("outcome", "")) == "FIZZLED" else " · 已生效")
		var description := str(event.get("description", ""))
		var ids: Array = event.get("divine_event_ids", [])
		var linked: Array = divine_events.filter(func(e): return int(e.get("id",0)) in ids)
		var entrances: Array[Dictionary] = []
		for detail in DivineNotice.collect(linked,players,match_id):
			description += "\n\n%s\n%s" % [str(detail.title),str(detail.description)]
			if str(detail.kind) not in ["FIRST_ATTACHED","ATTACHED","TRANSFERRED","RETIRED"]: continue
			var from_label := "道路"
			if card == "DIVINE_FAVOR":
				var old_host := int(event.get("old_host", -1))
				if old_host >= 0 and old_host < players.size(): from_label = str(players[old_host].get("player_id", "原同行"))
			var destination := str(players[actor].get("player_id", "当前角色")) if actor >= 0 and actor < players.size() else "当前角色"
			var source := ""
			if str(detail.kind) == "RETIRED":
				source = "%s · 旧同行退场" % str(LABELS.get(card, "神明卡")) if card != "DISMISS_GOD" else "%s · %s同行离场" % [str(LABELS[card]),str(players[int(event.get("target_seat",actor))].get("player_id","目标角色"))]
			else:
				source = "%s · %s → %s" % [str(LABELS.get(card, "神明卡")),from_label,destination]
			entrances.append({"profile":str(detail.profile),"kind":str(detail.kind),"reason":str(detail.get("reason","")),"source":source})
		notices.append({"key":"%d:utility:%d" % [match_id,int(event.get("id",0))],"profile":str(event.get("profile_id", "")),"kicker":"卡牌效果","title":title,"description":description,"ai":bool(players[actor].get("is_ai",true)) if actor >= 0 and actor < players.size() else true,"entrances":entrances})
	return notices
