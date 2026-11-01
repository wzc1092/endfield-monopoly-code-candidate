extends RefCounted

## Public explanatory text only. Runtime rules and card descriptions stay authoritative.
static func pages(card_labels: Dictionary, card_descriptions: Dictionary, talents: Dictionary, rules: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		{"title":"操作与暂停", "body":"方向键／WASD选择，Enter／空格确认，Esc返回。手柄用方向键或左摇杆选择，A确认，B返回。\n\n按G或点击GO掷骰。P或手柄Start打开暂停菜单；从暂停菜单可保存、读档、调整设置、查看本手册、返回准备或退出。\n\n地图总览查看整座双城，跟随回到当前角色。地图资料可查看公开地产和设施，并定位到地图；查看不会移动角色或触发格子。\n\n画面与声音可调整全屏、帧率、行走节奏、音量和声音开关。设置中的返回不应用当前修改。"},
		{"title":"一回合怎么走", "body":"回合开始先选择是否用牌，再按GO进入掷骰和行走。遥控骰子、超级骰子按已经确认的点数走。\n\n遇到岔路，先选择或用方向键预选路线，再确认前进；取消预选不会移动。\n\n走到最终落点后处理地产、设施或道路事件。选择目标、预览和确认分开；取消未确认的操作不会提交。\n\n完成落点后结束回合。所有活跃角色各行动一次，才推进一日。"},
		{"title":"买地、建设与租金", "body":"绿色空地可购买；购买普通据点会建成一级住宅。自有住宅可继续升级，建筑临路摆放。大型地产占2×2四格，可选择商业中心、能源中心、研究所或公园。\n\n进入对手的普通据点时缴租，可在租金提交前使用免费缴租卡。涨价和建筑效果会显示在租金结果中。\n\n缴租不会自动取用存款。现金不足会破产，现金与存款交给地主；原地产变为无主，保留已有建筑类型和等级。\n\n地图资料显示各地产的购买、升级、归属和建筑作用。"},
		{"title":"组队、换手与胜负", "body":"自由对战各自竞争；2v2按两队对战，队友互免租金，现金、存款、手牌和地产仍由各席位各自持有。\n\n同机多人轮流操作。换手提示出现后，把键盘或手柄交给下一位玩家，确认接手后才显示自己的手牌。\n\n只剩一位活跃角色或一支活跃队伍时结束。达到所选局长的最后一日后按总资产结算；2v2合计队员资产，相同成绩可并列。\n\n电脑席位由本地电脑推进回合，结束后回到下一席。"},
		{"title":"银行、商店与研究", "body":"银行负责存款与取款；每次到访可存入、取出各一次。金额使用正整数，缴租时不会自动提款。\n\n卡牌商店用现金买牌，每次最多购买两张，受当前库存限制。手牌已满时选择替换旧牌或放弃新牌。\n\n研究所按自身进度产出卡牌；角色优惠、商店购牌和研究领取各自处理。\n\n魔法屋提供到访时显示的效果选择，确认后结算一次；随机事件显示本次抽取的结果，返回不会重新抽取。"},
		{"title":"来访干员与状态", "body":"地图上可遇见具名来访干员。同行时显示身份与剩余移动机会；接触、替换、转移、退场及效果都会给出提示。\n\n请神卡邀请附近尚未同行的干员；神眷卡选择现存干员转来同行。送神卡送走目标当前同行干员。\n\n同行和乌龟、停留、转向、冬眠、梦游属于不同状态。恢复卡解除一项控制状态，其他状态和同行保留。\n\n冬眠会跳过正常移动并限制主动行动；梦游仍掷骰，由系统选择合法路线。必须缴纳的租金照常处理。"},
		{"title":"保存与继续", "body":"在掷骰前或回合结束时保存。正在行走、用牌或处理落点选择时，先完成当前操作再保存。\n\n从标题页继续存档，或从暂停菜单读取进度，会恢复保存的对局；开始新局不会自动覆盖旧存档。\n\n退出时可以保存并退出，或保留原存档、不保存退出。暂不能保存时，可返回完成当前行动。\n\n手柄断开会暂停对局；重新连接后，或改用键盘选择继续，不会自动恢复。"}
	]
	var bank: Dictionary = rules.get("bank_service", {})
	result[4].body += "\n\n存款每完成%d日结息%d%%。" % [int(bank.get("interest_every_completed_days", 5)), int(bank.get("interest_percent", 5))]
	var talent_lines: Array[String] = []
	for character in talents:
		talent_lines.append("%s\n%s" % [str(character), str(talents[character])])
	result.append({"title":"四位可选角色", "body":"\n\n".join(talent_lines)})
	var card_ids: Array = card_labels.keys()
	for first in range(0, card_ids.size(), 4):
		var lines: Array[String] = []
		for index in range(first, mini(first + 4, card_ids.size())):
			var id := str(card_ids[index])
			lines.append("%s\n%s" % [str(card_labels[id]), str(card_descriptions.get(id, ""))])
		result.append({"title":"卡牌说明 · %d" % (first / 4 + 1), "body":"\n\n".join(lines)})
	return result
