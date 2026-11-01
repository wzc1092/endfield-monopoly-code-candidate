extends RefCounted

## Only caller-supplied public fields are rendered; no hands or rule mutations.
static func pages(rows: Array[Dictionary], day: int, mode: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row in rows:
		var lines: Array[String] = []
		lines.append("第 %d 日 · %s" % [day, mode])
		lines.append("席位 %d · %s%s" % [int(row.get("seat",0))+1,str(row.get("name",""))," · 当前行动" if bool(row.get("active",false)) else ""])
		if not str(row.get("team","")).is_empty(): lines.append("队伍：" + str(row.team) + "（队友免租，资金与地产各自持有）")
		lines.append("现金 %d · 存款 %d" % [int(row.get("cash",0)),int(row.get("deposit",0))])
		lines.append("状态：" + ("已破产" if bool(row.get("bankrupt",false)) else "仍在对局"))
		if not str(row.get("status","")).is_empty(): lines.append(str(row.status))
		lines.append("")
		var holdings: Array = Array(row.get("holdings",[]))
		lines.append("名下地产：%d 处" % holdings.size())
		for item in holdings: lines.append("• " + str(item))
		if holdings.is_empty(): lines.append("暂无名下地产")
		lines.append("\n以上为打开详情时的公开资料；手牌不在此展示。")
		result.append({"title":str(row.get("name","")) + " · 公开资产", "body":"\n".join(lines)})
	return result
