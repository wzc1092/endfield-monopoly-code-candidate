extends RefCounted

static func source_name(source: String) -> String:
	var label := source.to_upper()
	if "FORTUNE" in label or "DIVINE" in label: return "来访干员赠牌"
	if "RESEARCH" in label: return "研究所产卡"
	if "SHOP" in label: return "卡牌商店"
	if "TALENT" in label or "CHARACTER" in label: return "角色天赋"
	if "MAGIC" in label: return "魔法屋"
	if "ROAD" in label or "RANDOM" in label: return "道路事件"
	if "STARTER" in label: return "开局发牌"
	return "卡牌补给"

## One notice per causal transaction and recipient; successful sibling sources
## are included so totals cannot silently omit part of the same award.
static func collect(results: Array, players: Array, match_id: int) -> Array:
	var groups := {}
	for result in results:
		var seat := int(result.get("recipient_seat",-1))
		if seat < 0 or seat >= players.size(): continue
		var key := JSON.stringify([result.get("root",result.id),seat])
		if not groups.has(key): groups[key] = {"seat":seat,"requested":0,"queued":0,"shortfall":0,"sources":{},"ids":[]}
		var group: Dictionary = groups[key]
		for field in ["requested","queued","shortfall"]: group[field] += int(result.get(field,0))
		group.ids.append(str(result.id))
		var source := source_name(str(result.get("source","")))
		if not group.sources.has(source): group.sources[source] = {"requested":0,"queued":0}
		group.sources[source].requested += int(result.get("requested",0))
		group.sources[source].queued += int(result.get("queued",0))
	var notices: Array = []
	for key in groups:
		var group: Dictionary = groups[key]
		if int(group.shortfall) <= 0: continue
		var player: Dictionary = players[int(group.seat)]
		var lines: PackedStringArray = []
		for source in group.sources:
			var counts: Dictionary = group.sources[source]
			lines.append("%s：应提供%d张，实际提供%d张" % [source,int(counts.requested),int(counts.queued)])
		var description := "%s本次计划获得%d张，实际可领取%d张，缺少%d张。\n%s\n只领取实际提供的卡牌；未提供的部分不会重复抽取。" % [str(player.get("player_id","")),int(group.requested),int(group.queued),int(group.shortfall),"\n".join(lines)]
		notices.append({"key":"%d:supply:%s" % [match_id,JSON.stringify(group.ids)],"profile":"","kicker":"卡牌补给","title":"本次卡牌未能全部提供","description":description,"ai":bool(player.get("is_ai",true))})
	return notices
