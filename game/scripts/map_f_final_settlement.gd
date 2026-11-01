extends RefCounted

## Read-only rendering of committed Match results; no winner/rank calculation.
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")

class AssetCompositionBar:
	extends Control
	var proportions: Vector3 = Vector3.ZERO

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("cdd3d5"))
		var colors: Array[Color] = [Color("88939a"),Color("333e46"),Color("f5db28")]
		var start: float = 0.0
		for index in range(3):
			var width: float = size.x * proportions[index]
			if width > 0.0:
				draw_rect(Rect2(start,0.0,width,size.y),colors[index])
			start += width

class WarmDecoration:
	extends Control
	var _paper: Texture2D

	func _ready() -> void:
		name = "WarmSettlementDecoration"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.BACKGROUND)
		draw_rect(Rect2(0,0,size.x,232),Color("20272c"))
		draw_rect(Rect2(0,232,size.x,2),UiTheme.ACCENT)
		draw_rect(Rect2(0,906,size.x,maxf(0.0,size.y-906)),Color("20272c"))
		draw_rect(Rect2(0,906,size.x,1),Color("59636a"))
		var fine := Color(0.70,0.75,0.78,0.12)
		for index in range(8):
			var x: float = size.x-340.0+float(index)*28.0
			draw_line(Vector2(x,34),Vector2(x-52.0,86),fine,1.0)
		draw_rect(Rect2(36,36,4,34),UiTheme.ACCENT)
		draw_line(Vector2(36,884),Vector2(size.x-36.0,884),fine,1.0)


static func decorate(target: Control) -> void:
	if target == null or target.get_node_or_null("WarmSettlementDecoration") != null:
		return
	var decoration: WarmDecoration = WarmDecoration.new()
	target.add_child(decoration)

static func winner_heading(state: Dictionary) -> String:
	var summary: Dictionary = Dictionary(state.get("result_summary", {}))
	if bool(summary.get("all_bankrupt", false)):
		return "本局结束 · 无获胜队伍" if str(state.get("match_mode", "FFA")) == "TEAM_2V2" else "本局结束 · 无人获胜"
	if str(state.get("match_mode", "FFA")) == "TEAM_2V2":
		var ids: Array = Array(summary.get("winner_team_ids", []))
		var names: PackedStringArray = []
		for id_value in ids:
			names.append(_team_name(int(id_value)) + "队")
		if names.is_empty(): return "本局队伍结算"
		return "、".join(names) + ("并列获胜" if names.size() > 1 else "获胜")
	var winners: Array = Array(summary.get("winner_player_indices", []))
	var names: PackedStringArray = []
	for result_value in Array(state.get("results", [])):
		var entry: Dictionary = Dictionary(result_value)
		if int(entry.get("player_index", -1)) in winners:
			names.append(str(entry.get("player_id", "")))
	if names.is_empty(): return "本局结算"
	return ("并列胜者 · " if names.size() > 1 else "本局胜者 · ") + "、".join(names)

static func summary_line(state: Dictionary, reason_label: String) -> String:
	var summary: Dictionary = Dictionary(state.get("result_summary", {}))
	var line: String = reason_label
	if bool(summary.get("all_bankrupt", false)): line += " · 全员破产"
	return line + "\n本局资产总览 · 现金、存款与地产。"

static func build(state: Dictionary, portrait_for: Callable, preset_label: String) -> Control:
	var root := Control.new()
	root.name = "FinalSettlementOverview"
	root.custom_minimum_size = Vector2(Layout.PAGE_WIDTH, 624)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.focus_mode = Control.FOCUS_NONE
	root.theme = UiTheme.build()
	var statistics := _panel()
	statistics.name = "FinalMatchStatistics"
	statistics.add_theme_stylebox_override("panel", UiTheme.panel(Color("dce4e6"), UiTheme.EDGE, 0, Layout.COMPACT_PADDING))
	root.add_child(statistics)
	UiTheme.place(statistics, Rect2(0, 0, Layout.PAGE_WIDTH, 64))
	var stat_row := HBoxContainer.new()
	stat_row.add_theme_constant_override("separation", Layout.GAP)
	statistics.add_child(stat_row)
	for copy in ["已完成  /  " + _number(state, "completed_days") + " 日", "设定日限  /  " + _number(state, "day_limit") + " 日", "模式  /  " + ("双队对抗" if str(state.get("match_mode", "FFA")) == "TEAM_2V2" else "个人对战"), "局长  /  " + preset_label]:
		var label := _label(str(copy), 23)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_row.add_child(label)
	var results: Array = Array(state.get("results", []))
	var players: Array = Array(state.get("players", []))
	var summary: Dictionary = Dictionary(state.get("result_summary", {}))
	var winners: Array = Array(summary.get("winner_player_indices", []))
	var all_bankrupt: bool = bool(summary.get("all_bankrupt", false))
	var hero := _winner_dossier(state, portrait_for)
	root.add_child(hero)
	UiTheme.place(hero, Rect2(0, 80, 400, 504))
	var table_header := _panel()
	table_header.name = "FinalRankingHeader"
	table_header.add_theme_stylebox_override("panel", UiTheme.panel(Color("bac8ce"), Color("889ba5"), 0, Layout.COMPACT_PADDING))
	root.add_child(table_header)
	UiTheme.place(table_header, Rect2(416, 80, 1408, 56))
	var headings := HBoxContainer.new()
	headings.add_theme_constant_override("separation", Layout.GAP)
	table_header.add_child(headings)
	for field in [{"copy":"名次", "width":64}, {"copy":"角色 / 席位", "width":268}, {"copy":"现金", "width":174}, {"copy":"存款", "width":174}, {"copy":"地产投入", "width":198}, {"copy":"总资产", "width":216}, {"copy":"状态", "width":130}]:
		var label := _label(str(field.copy), 17)
		label.custom_minimum_size = Vector2(float(field.width), 0)
		if str(field.copy) == "角色 / 席位": label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		elif str(field.copy) != "名次": label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		headings.add_child(label)
	var ranking_scroll := ScrollContainer.new()
	ranking_scroll.name = "FinalRankingScroll"
	ranking_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ranking_scroll.focus_mode = Control.FOCUS_NONE
	root.add_child(ranking_scroll)
	UiTheme.place(ranking_scroll, Rect2(416, 144, 1408, 440))
	var table := VBoxContainer.new()
	table.name = "FinalRankingRows"
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Four 104px rows + three 8px gaps exactly fit the 440px viewport.
	table.add_theme_constant_override("separation", Layout.SMALL_GAP)
	ranking_scroll.add_child(table)
	# Preserve the committed row order, ranks and winners exactly as supplied.
	for result_value in results:
		var entry: Dictionary = Dictionary(result_value)
		var seat: int = int(entry.get("player_index", -1))
		var player: Dictionary = Dictionary(players[seat]) if seat >= 0 and seat < players.size() else {}
		var winner: bool = not all_bankrupt and seat in winners
		var card := _player_card(entry, player, state, portrait_for, winner)
		card.custom_minimum_size = Vector2(0, 104)
		table.add_child(card)
	if results.is_empty():
		var empty := _label("暂无已提交的排名明细", 24)
		empty.add_theme_color_override("font_color", Color("dce5e9"))
		table.add_child(empty)
	var note := _label("地产投入价值＝已结算总资产−现金−存款；仅计仍拥有地产的购建升级投入，已释放地产不计入。", 20)
	note.add_theme_color_override("font_color", Color("c9d5db"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(note)
	UiTheme.place(note, Rect2(0, 600, Layout.PAGE_WIDTH, 24))
	return root

static func _winner_dossier(state: Dictionary, portrait_for: Callable) -> PanelContainer:
	var hero := _panel()
	hero.name = "FinalWinnerDossier"
	var surface := UiTheme.panel(Color("28353d"), UiTheme.ACCENT, 0, Layout.PANEL_PADDING)
	surface.border_width_top = 4
	hero.add_theme_stylebox_override("panel", surface)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", Layout.GAP)
	hero.add_child(stack)
	var marker := _label("MATCH RESULT  /  对局结算", 17)
	marker.add_theme_color_override("font_color", UiTheme.ACCENT)
	stack.add_child(marker)
	var title := _label(winner_heading(state), 29)
	title.name = "FinalWinnerHeading"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_color_override("font_color", Color("f0f4f3"))
	stack.add_child(title)
	var summary: Dictionary = Dictionary(state.get("result_summary", {}))
	var winners: Array = Array(summary.get("winner_player_indices", []))
	var all_bankrupt: bool = bool(summary.get("all_bankrupt", false))
	var players: Array = Array(state.get("players", []))
	var participants: Array[Dictionary] = []
	for result_value in Array(state.get("results", [])):
		var entry: Dictionary = Dictionary(result_value)
		if all_bankrupt or winners.is_empty() or int(entry.get("player_index", -1)) in winners:
			participants.append(entry)
	var portraits := HBoxContainer.new()
	portraits.name = "FinalWinnerPortraits"
	portraits.add_theme_constant_override("separation", Layout.SMALL_GAP)
	stack.add_child(portraits)
	for entry in participants:
		var seat := int(entry.get("player_index", -1))
		var player: Dictionary = Dictionary(players[seat]) if seat >= 0 and seat < players.size() else {}
		var identity := VBoxContainer.new()
		identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		identity.add_theme_constant_override("separation", Layout.SMALL_GAP)
		portraits.add_child(identity)
		var portrait := TextureRect.new()
		portrait.name = "WinnerPortrait_%d" % seat
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size = Vector2(0, 100)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if portrait_for.is_valid(): portrait.texture = portrait_for.call(str(entry.get("player_id", ""))) as Texture2D
		identity.add_child(portrait)
		var stripe := ColorRect.new()
		stripe.color = Color.from_string(str(player.get("seat_color", "")), UiTheme.EDGE)
		stripe.custom_minimum_size = Vector2(0, 4)
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		identity.add_child(stripe)
		var name_label := _label(str(entry.get("player_id", "")), 17)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_color_override("font_color", Color("edf3f5"))
		identity.add_child(name_label)
	var legend_title := _label("资产构成条", 18)
	legend_title.add_theme_color_override("font_color", Color("dce6eb"))
	stack.add_child(legend_title)
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", Layout.GAP)
	stack.add_child(legend)
	for field in [{"copy":"现金", "color":Color("88939a")}, {"copy":"存款", "color":Color("333e46")}, {"copy":"地产投入", "color":Color("f5db28")}]:
		var sample := ColorRect.new()
		sample.color = field.color
		sample.custom_minimum_size = Vector2(14, 14)
		sample.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
		legend.add_child(sample)
		var caption := _label(str(field.copy), 17)
		caption.add_theme_color_override("font_color", Color("dce6eb"))
		legend.add_child(caption)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.name = "FinalWinnerDetails"
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(detail_scroll)
	var copy := _label(_team_overview(state), 20)
	copy.add_theme_color_override("font_color", Color("b8cbd5"))
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(copy)
	return hero

static func _player_card(entry: Dictionary, player: Dictionary, state: Dictionary, portrait_for: Callable, winner: bool) -> PanelContainer:
	var card := _panel()
	var seat := int(entry.get("player_index", -1))
	card.name = "FinalPlayerCard_%d" % seat
	var surface := UiTheme.panel(Color("f0edce") if winner else Color("e1e8eb"), UiTheme.ACCENT if winner else Color("8b9ba4"), 0, Layout.COMPACT_PADDING)
	surface.content_margin_top = Layout.SMALL_GAP
	surface.content_margin_bottom = Layout.SMALL_GAP
	card.add_theme_stylebox_override("panel", surface)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", Layout.SMALL_GAP)
	card.add_child(stack)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Layout.GAP)
	stack.add_child(row)
	var rank := _label("%02d" % int(entry.get("rank", 0)) if entry.has("rank") else "—", 32)
	rank.name = "FinalCommittedRank"
	rank.custom_minimum_size = Vector2(64, 52)
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rank.tooltip_text = "第 " + _number(entry, "rank") + " 名"
	if winner: rank.add_theme_stylebox_override("normal", UiTheme.panel(UiTheme.ACCENT, UiTheme.ACCENT, 0, Layout.SMALL_GAP))
	row.add_child(rank)
	var identity := HBoxContainer.new()
	identity.custom_minimum_size = Vector2(268, 52)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation", Layout.GAP)
	row.add_child(identity)
	var stripe := ColorRect.new()
	stripe.name = "SettlementSeatColor"
	stripe.color = Color.from_string(str(player.get("seat_color", "")), UiTheme.EDGE)
	stripe.custom_minimum_size = Vector2(4, 0)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(stripe)
	var stage_host := Control.new()
	stage_host.name = "SettlementCharacterStage"
	stage_host.custom_minimum_size = Vector2(52, 52)
	stage_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(stage_host)
	var portrait := TextureRect.new()
	portrait.name = "CharacterPortrait"
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if portrait_for.is_valid(): portrait.texture = portrait_for.call(str(entry.get("player_id", ""))) as Texture2D
	stage_host.add_child(portrait)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", Layout.SMALL_GAP)
	identity.add_child(names)
	var name_label := _label(str(entry.get("player_id", "角色名未提供")), 25)
	name_label.clip_text = true
	name_label.tooltip_text = name_label.text
	names.add_child(name_label)
	var seat_copy := "%d 号席" % (seat + 1) if seat >= 0 else "席位未提供"
	if str(state.get("match_mode", "FFA")) == "TEAM_2V2":
		var ids: Array = Array(state.get("team_ids", []))
		if seat >= 0 and seat < ids.size(): seat_copy += " · " + _team_name(int(ids[seat])) + "队"
	names.add_child(_label(seat_copy, 17))
	_row_amount(row, _number(player, "cash"), 174, false)
	_row_amount(row, _number(player, "deposit"), 174, false)
	var property_value := "未提供"
	if entry.has("score") and player.has("cash") and player.has("deposit"):
		property_value = _format_amount(int(entry.score) - int(player.cash) - int(player.deposit))
	_row_amount(row, property_value, 198, false)
	_row_amount(row, _number(entry, "score"), 216, true)
	var status_stack := VBoxContainer.new()
	status_stack.custom_minimum_size = Vector2(130, 0)
	status_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(status_stack)
	var status := _label("已破产" if bool(entry.get("bankrupt", false)) else "未破产", 20)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.add_theme_color_override("font_color", Color("923f47") if bool(entry.get("bankrupt", false)) else UiTheme.MUTED)
	status_stack.add_child(status)
	if winner:
		var result_summary: Dictionary = Dictionary(state.get("result_summary", {}))
		var badge_text := "获胜队成员" if str(state.get("match_mode", "FFA")) == "TEAM_2V2" else "并列胜者" if Array(result_summary.get("winner_player_indices", [])).size() > 1 else "本局胜者"
		if str(state.get("match_mode", "FFA")) == "TEAM_2V2" and Array(result_summary.get("winner_team_ids", [])).size() > 1: badge_text = "并列获胜队"
		var badge := _label(badge_text, 17)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		status_stack.add_child(badge)
	var bar := _asset_composition(entry, player)
	if bar != null:
		bar.custom_minimum_size.y = 10
		stack.add_child(bar)
	return card

static func _row_amount(host: HBoxContainer, copy: String, width: float, primary: bool) -> void:
	var value := _label(copy, 28 if primary else 24)
	value.custom_minimum_size = Vector2(width, 52)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.clip_text = false
	value.tooltip_text = copy
	host.add_child(value)

static func _team_overview(state: Dictionary) -> String:
	if str(state.get("match_mode", "FFA")) != "TEAM_2V2":
		return "公开资产明细 · 以下顺序与名次均来自本局结算"
	var teams: Array = Array(Dictionary(state.get("result_summary", {})).get("team_results", []))
	var lines: PackedStringArray = []
	for team_value in teams:
		var team: Dictionary = Dictionary(team_value)
		lines.append("%s队 · 总资产 %s%s" % [_team_name(int(team.get("team_id", -1))), _number(team, "score"), " · 全队破产" if bool(team.get("bankrupt", false)) else ""])
	if lines.is_empty(): return "队伍资产明细未提供"
	return "     /     ".join(lines) + "     ·     队伍总资产沿用成员合计结算"

static func _metric(host: GridContainer, caption: String, amount: String, primary: bool = false) -> void:
	var label: Label = _label(caption, 22)
	if caption == "现金": label.add_theme_color_override("font_color",UiTheme.MUTED)
	elif caption == "存款": label.add_theme_color_override("font_color",UiTheme.INK)
	elif caption == "地产投入价值": label.add_theme_color_override("font_color",Color("14191c"))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.add_child(label)
	var value: Label = _label(amount, 27 if primary else 24)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if primary: value.add_theme_color_override("font_color", UiTheme.INK)
	host.add_child(value)

static func _panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme = UiTheme.build()
	panel.add_theme_stylebox_override("panel",UiTheme.panel(UiTheme.PANEL,UiTheme.EDGE,18,16))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.focus_mode = Control.FOCUS_NONE
	return panel

static func _label(copy: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = copy
	label.add_theme_color_override("font_color", UiTheme.INK)
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	return label

static func _number(fields: Dictionary, key: String) -> String:
	return _format_amount(int(fields[key])) if fields.has(key) else "未提供"

static func _format_amount(value: int) -> String:
	var digits: String = str(value)
	var negative: bool = digits.begins_with("-")
	if negative: digits = digits.substr(1)
	var formatted: String = ""
	for index in range(digits.length()):
		if index > 0 and (digits.length()-index)%3 == 0:
			formatted += ","
		formatted += digits.substr(index,1)
	return ("-" if negative else "") + formatted

static func _asset_composition(entry: Dictionary,player: Dictionary) -> Control:
	if not entry.has("score") or not player.has("cash") or not player.has("deposit"):
		return null
	var total: int = int(entry["score"])
	var cash: int = int(player["cash"])
	var deposit: int = int(player["deposit"])
	# Exact same committed-score decomposition used by the existing metric.
	var property: int = total-cash-deposit
	if total < 0 or cash < 0 or deposit < 0 or property < 0:
		return null
	var bar: AssetCompositionBar = AssetCompositionBar.new()
	bar.name = "CommittedAssetComposition"
	bar.custom_minimum_size = Vector2(0,16)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.focus_mode = Control.FOCUS_NONE
	if total > 0:
		bar.proportions = Vector3(float(cash)/float(total),float(deposit)/float(total),float(property)/float(total))
	bar.tooltip_text = "资产构成：现金 %s ／ 存款 %s ／ 地产投入 %s" % [_format_amount(cash),_format_amount(deposit),_format_amount(property)]
	return bar

static func _team_name(team_id: int) -> String:
	return "A" if team_id == 0 else "B" if team_id == 1 else "未提供"


