class_name MapFServicePanel
extends PanelContainer

# REBUILD02_A_COMPONENTS
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")
const BuildingPreview = preload("res://scripts/map_f_building_preview.gd")
const BUILDING_CHOICE_HEIGHT := 272.0
const BUILDING_IMAGE_SIZE := Vector2(176, 176)
const CardTile = preload("res://scripts/map_f_card_tile.gd")
const UIIcons = preload("res://scripts/map_f_ui_icons.gd")
const ProtocolButton = preload("res://scripts/map_f_protocol_button.gd")

## A compact, reusable presentation sheet for existing Map F transactions.
## It owns no match state: the playable controller supplies choices and keeps
## every model mutation behind the existing public Match callbacks.

signal item_selected(item_id: String)
signal confirmed(item_id: String)
signal cancelled()

var _selected_id := ""
var _confirm: Button
var _confirm_label := "确认操作"
var _choice_grid: GridContainer
var _feedback: Label
var _stack: VBoxContainer
var _choice_scroll: ScrollContainer
var _choice_scroll_hint: Label
var _amount_input: SpinBox
var _amount_min := 1
var _amount_max := 0
var _amount_confirm_disabled := false
var _choice_items: Dictionary = {}
var _balance_preview: Dictionary = {}
var _balance_preview_label: Label
var _completion_only := false
var _fit_scheduled := false
var _selection_summary: PanelContainer
var _selection_summary_title: Label
var _selection_summary_body: Label
var _selection_summary_badge: Label
var _selection_summary_state: Label
var _summary_public_service := false
var _summary_cancelled := false
var _body_row: HBoxContainer
var _content_stack: VBoxContainer
var _operation_stack: VBoxContainer
var _description_scroll: ScrollContainer
var _side_scroll: ScrollContainer
var _has_portrait := false
var _building_choices := false
var _building_grid := false

func _ready() -> void:
	name = "ServiceInteractionPanel"
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	custom_minimum_size = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.build()
	var shell := UiTheme.panel(Color("232b30"), UiTheme.EDGE, 0, Layout.PANEL_PADDING)
	shell.border_width_top = 3
	shell.border_color = UiTheme.ACCENT
	add_theme_stylebox_override("panel", shell)
	get_viewport().size_changed.connect(_fit_to_viewport)

func present(data: Dictionary) -> void:
	# The panel is reused for every service. Clear optional state before the
	# previous controls are queued so an ordinary panel can never inherit the
	# bank amount widget or its limits.
	_amount_input = null
	_amount_min = 1
	_amount_max = 0
	_balance_preview = {}
	_balance_preview_label = null
	_selection_summary = null
	_selection_summary_title = null
	_selection_summary_body = null
	_selection_summary_badge = null
	_selection_summary_state = null
	_summary_cancelled = false
	# Only these existing services supply public choices. Hand use, replacement
	# and card-grant sheets retain their original private presentation.
	_summary_public_service = str(data.get("kicker", "")) in ["地产服务", "大型地产", "银行服务", "卡牌商店", "魔法屋", "随机事件"]
	_amount_confirm_disabled = bool(data.get("confirm_disabled", false))
	_choice_items.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_selected_id = str(data.get("selected_id", ""))
	# The sole property action is already explained by the sheet. Selecting it
	# here only prepares the button; a player must still explicitly confirm.
	var offered_items: Array = Array(data.get("items", []))
	_building_choices = not offered_items.is_empty()
	for offered_value in offered_items:
		if not Dictionary(offered_value).get("building_preview", null) is Dictionary: _building_choices = false
	_building_grid = _building_choices and offered_items.size() == 4
	# An already-completed service may expose one explicit exit action. Never
	# collapse amount entry, disabled actions or a real multi-choice transaction.
	var completion_id := str(data.get("completion_action_id", ""))
	_completion_only = not completion_id.is_empty() and offered_items.size() == 1 and not data.has("amount_input")
	if _completion_only:
		var completion_item: Dictionary = Dictionary(offered_items[0])
		_completion_only = str(completion_item.get("id", "")) == completion_id and not bool(completion_item.get("disabled", false))
	if _completion_only:
		_selected_id = completion_id
	if bool(data.get("auto_select_single", false)) and _selected_id.is_empty() and offered_items.size() == 1:
		var sole_item: Dictionary = Dictionary(offered_items[0])
		if not bool(sole_item.get("disabled", false)):
			_selected_id = str(sole_item.get("id", ""))
	_confirm = null
	_has_portrait = data.get("portrait", null) is Texture2D
	_stack = VBoxContainer.new()
	_stack.add_theme_constant_override("separation", Layout.GAP)
	add_child(_stack)
	_stack.minimum_size_changed.connect(_queue_fit)
	var header := HBoxContainer.new()
	header.name = "ServiceHeader"
	header.add_theme_constant_override("separation", Layout.GAP)
	header.custom_minimum_size = Vector2(0, 76)
	_stack.add_child(header)
	var title_icon_id := str(data.get("icon_id", ""))
	if UIIcons.has_icon(title_icon_id):
		var icon_plate := PanelContainer.new()
		icon_plate.custom_minimum_size = Vector2(64, 64)
		icon_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_plate.add_theme_stylebox_override("panel", UiTheme.panel(UiTheme.ACCENT, UiTheme.ACCENT, 0, Layout.COMPACT_PADDING))
		header.add_child(icon_plate)
		var glyph := TextureRect.new()
		glyph.name = "ServiceTitleIcon"
		glyph.texture = UIIcons.get_icon(title_icon_id)
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.custom_minimum_size = Vector2(40, 40)
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_plate.add_child(glyph)
	var heading_stack := VBoxContainer.new()
	heading_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_stack.add_theme_constant_override("separation", Layout.SMALL_GAP)
	header.add_child(heading_stack)
	var kicker := Label.new()
	kicker.text = str(data.get("kicker", "服务交互")) + "  /  OPERATIONS"
	kicker.add_theme_font_size_override("font_size", 17)
	kicker.add_theme_color_override("font_color", UiTheme.ACCENT)
	heading_stack.add_child(kicker)
	var title := Label.new()
	title.name = "ServiceTitle"
	title.text = str(data.get("title", "选择操作"))
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("edf1f0"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading_stack.add_child(title)
	_body_row = HBoxContainer.new()
	_body_row.name = "ServiceWorkspace"
	_body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_row.add_theme_constant_override("separation", Layout.GAP)
	_stack.add_child(_body_row)
	_content_stack = VBoxContainer.new()
	_content_stack.name = "ServiceContentColumn"
	_content_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_stack.add_theme_constant_override("separation", Layout.GAP)
	_body_row.add_child(_content_stack)
	var description_plate := PanelContainer.new()
	description_plate.name = "ServiceInformation"
	description_plate.size_flags_vertical = Control.SIZE_EXPAND_FILL if _completion_only else Control.SIZE_FILL
	description_plate.add_theme_stylebox_override("panel", UiTheme.panel(Color("d5dfe2"), Color("87969e"), 0, Layout.COMPACT_PADDING))
	_content_stack.add_child(description_plate)
	var description_row := HBoxContainer.new()
	description_row.name = "ServiceVisitorBody" if _has_portrait else "ServiceInformationBody"
	description_row.add_theme_constant_override("separation", Layout.GAP)
	description_plate.add_child(description_row)
	if _has_portrait:
		var visitor_face := TextureRect.new()
		visitor_face.name = "ServiceVisitorPortrait"
		visitor_face.texture = data.get("portrait") as Texture2D
		visitor_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		visitor_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		visitor_face.custom_minimum_size = Vector2(176, 216)
		visitor_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		description_row.add_child(visitor_face)
	_description_scroll = ScrollContainer.new()
	_description_scroll.name = "ServiceDescriptionScroll"
	_description_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_description_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_description_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_description_scroll.custom_minimum_size = Vector2(0, 192 if _has_portrait else 160 if _building_choices and not _building_grid else 72)
	description_row.add_child(_description_scroll)
	var text_host := VBoxContainer.new()
	text_host.name = "ServiceVisitorText" if _has_portrait else "ServiceInformationText"
	text_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_host.add_theme_constant_override("separation", Layout.GAP)
	_description_scroll.add_child(text_host)
	var description := Label.new()
	description.name = "ServiceDescription"
	description.text = str(data.get("description", ""))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 24)
	description.add_theme_color_override("font_color", UiTheme.INK)
	description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _building_choices and not _building_grid:
		description.minimum_size_changed.connect(_queue_fit)
	text_host.add_child(description)
	var metrics: Array = Array(data.get("metrics", []))
	if not metrics.is_empty():
		var metric_row := HFlowContainer.new()
		metric_row.name = "ServiceMetrics"
		metric_row.add_theme_constant_override("h_separation", Layout.GAP)
		metric_row.add_theme_constant_override("v_separation", Layout.SMALL_GAP)
		_content_stack.add_child(metric_row)
		for metric_value in metrics:
			var metric: Dictionary = Dictionary(metric_value)
			var chip := Label.new()
			chip.text = str(metric.get("text", ""))
			chip.add_theme_font_size_override("font_size", 21)
			chip.add_theme_color_override("font_color", UiTheme.INK)
			chip.add_theme_stylebox_override("normal", UiTheme.panel(Color("c4d0d5"), Color("87969e"), 0, Layout.COMPACT_PADDING))
			metric_row.add_child(chip)
	_choice_grid = GridContainer.new()
	_choice_grid.name = "ServiceChoiceGrid"
	var product_grid := false
	for offered_value in offered_items:
		if bool(Dictionary(offered_value).get("card_glyph", false)): product_grid = true
	_choice_grid.columns = 2 if product_grid or _building_grid else clampi(int(data.get("columns", 3)), 1, 3)
	_choice_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choice_grid.add_theme_constant_override("h_separation", Layout.GAP)
	_choice_grid.add_theme_constant_override("v_separation", Layout.GAP)
	_choice_scroll = ScrollContainer.new()
	_choice_scroll.name = "ServiceChoiceScroll"
	_choice_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_choice_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	# Four initial buildings reserve both full rows. The action rail remains
	# outside this area, and no building text is hidden behind a clipped row.
	_choice_scroll.custom_minimum_size = Vector2(0, BUILDING_CHOICE_HEIGHT * 2 + Layout.GAP if _building_grid else BUILDING_CHOICE_HEIGHT if _building_choices else 148)
	if _building_grid: _choice_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_choice_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_choice_scroll.follow_focus = true
	_content_stack.add_child(_choice_scroll)
	_choice_scroll.add_child(_choice_grid)
	for item_value in offered_items: _add_choice(Dictionary(item_value), str(data.get("selection_kind", "CARD")))
	_choice_scroll.visible = not _completion_only
	_choice_scroll_hint = Label.new()
	_choice_scroll_hint.name = "ServiceChoiceScrollHint"
	_choice_scroll_hint.text = "滚轮查看更多项目  ·  方向键选择，A / Enter 确认"
	_choice_scroll_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_choice_scroll_hint.add_theme_font_size_override("font_size", 17)
	_choice_scroll_hint.add_theme_color_override("font_color", Color("bcc9cf"))
	_choice_scroll_hint.visible = false
	_content_stack.add_child(_choice_scroll_hint)
	# The container decides overflow after layout; item count cannot prove it.
	_choice_scroll.get_v_scroll_bar().changed.connect(_refresh_choice_scroll_hint)
	_choice_scroll.resized.connect(_refresh_choice_scroll_hint)
	call_deferred("_refresh_choice_scroll_hint")
	_operation_stack = VBoxContainer.new()
	_operation_stack.name = "ServiceOperationColumn"
	_operation_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_operation_stack.add_theme_constant_override("separation", Layout.GAP)
	_side_scroll = ScrollContainer.new()
	_side_scroll.name = "ServiceOperationScroll"
	_side_scroll.custom_minimum_size = Vector2(360, 0)
	_side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side_scroll.follow_focus = true
	_side_scroll.visible = _summary_public_service and not _completion_only
	_body_row.add_child(_side_scroll)
	_side_scroll.add_child(_operation_stack)
	var operation_heading := Label.new()
	operation_heading.text = "操作摘要  /  CONFIRM"
	operation_heading.add_theme_font_size_override("font_size", 19)
	operation_heading.add_theme_color_override("font_color", UiTheme.ACCENT)
	_operation_stack.add_child(operation_heading)
	var raw_amount_input: Variant = data.get("amount_input", null)
	if raw_amount_input is Dictionary:
		# Amount entry is still the original SpinBox and all original callbacks.
		_side_scroll.show()
		_add_amount_input(Dictionary(raw_amount_input))
	_add_selection_summary()
	_feedback = Label.new()
	_feedback.name = "ServiceFeedback"
	_feedback.text = str(data.get("feedback", ""))
	_feedback.visible = not _feedback.text.is_empty()
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_font_size_override("font_size", 21)
	_feedback.add_theme_color_override("font_color", Color("edf1f0"))
	var feedback_scroll := ScrollContainer.new()
	feedback_scroll.name = "ServiceFeedbackScroll"
	feedback_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	feedback_scroll.custom_minimum_size = Vector2(0, 60)
	feedback_scroll.visible = _feedback.visible
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stack.add_child(feedback_scroll)
	feedback_scroll.add_child(_feedback)
	var buttons := HBoxContainer.new()
	buttons.name = "ServiceActions"
	buttons.add_theme_constant_override("separation", Layout.GAP)
	_stack.add_child(buttons)
	var commit_hint := Label.new()
	commit_hint.text = "确认后提交当前操作" if not _completion_only else "查看结果后继续"
	commit_hint.visible = not _completion_only or _summary_public_service
	commit_hint.add_theme_font_size_override("font_size", 18)
	commit_hint.add_theme_color_override("font_color", Color("bdc9ce"))
	commit_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	commit_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	buttons.add_child(commit_hint)
	var cancel := ProtocolButton.new()
	cancel.name = "ServiceCancel"
	cancel.visible = not _completion_only
	cancel.configure(str(data.get("cancel_label", "取消")), "return", "", false, false, 23)
	cancel.custom_minimum_size = Vector2(232, Layout.PRIMARY_HEIGHT)
	cancel.pressed.connect(_cancel_selection)
	buttons.add_child(cancel)
	_confirm_label = str(data.get("confirm_label", "确认购买" if str(data.get("kicker", "")) == "卡牌商店" else "确认操作"))
	var confirm := ProtocolButton.new()
	confirm.name = "ServiceConfirm"
	confirm.configure(_confirm_label, "", "", true, false, 25)
	confirm.add_theme_constant_override("icon_max_width", 22)
	confirm.custom_minimum_size = Vector2(320, Layout.PRIMARY_HEIGHT)
	confirm.pressed.connect(_emit_confirm)
	_confirm = confirm
	buttons.add_child(confirm)
	_refresh_amount_limit()
	_refresh_confirm_state()
	_refresh_selection_summary()
	call_deferred("_fit_to_viewport")
	show()

func _add_selection_summary() -> void:
	if not _summary_public_service or _completion_only: return
	_selection_summary = PanelContainer.new()
	_selection_summary.name = "ServiceSelectionSummary"
	_selection_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selection_summary.focus_mode = Control.FOCUS_NONE
	_selection_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var summary_style := UiTheme.panel(Color("e2e8e9"),UiTheme.ACCENT,0,Layout.COMPACT_PADDING)
	summary_style.set_border_width_all(0)
	summary_style.border_width_top = 4
	_selection_summary.add_theme_stylebox_override("panel",summary_style)
	_operation_stack.add_child(_selection_summary)
	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", Layout.SMALL_GAP)
	_selection_summary.add_child(body)
	_selection_summary_title = _summary_label("ServiceSelectedTitle", 26, UiTheme.INK)
	body.add_child(_selection_summary_title)
	_selection_summary_body = _summary_label("ServiceSelectedDescription", 22, UiTheme.MUTED)
	body.add_child(_selection_summary_body)
	_selection_summary_badge = _summary_label("ServiceSelectedTerms", 22, Color("14191c"))
	body.add_child(_selection_summary_badge)
	_selection_summary_state = _summary_label("ServiceSelectedAvailability", 22, UiTheme.INK)
	body.add_child(_selection_summary_state)
	# Move the original bank preview into the summary, retaining its reference
	# and calculation callbacks. Never compute a second balance projection.
	if _balance_preview_label != null:
		_balance_preview_label.reparent(body)
		_balance_preview_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_balance_preview_label.focus_mode = Control.FOCUS_NONE

func _summary_label(node_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _refresh_selection_summary() -> void:
	if _selection_summary == null or _summary_cancelled: return
	var item: Dictionary = Dictionary(_choice_items.get(_selected_id, {}))
	var has_selection := not _selected_id.is_empty() and not item.is_empty()
	_selection_summary_title.text = "已选项目 · %s" % str(item.get("title", "")) if has_selection else "选择摘要 · 请先选择一项"
	_selection_summary_body.text = str(item.get("summary", "")) if has_selection else ""
	_selection_summary_body.visible = not _selection_summary_body.text.is_empty()
	# badge already includes supplied price/stock/terms where available. Do not
	# parse this prose or infer a price from any match or financial data.
	_selection_summary_badge.text = str(item.get("badge", "")) if has_selection else ""
	_selection_summary_badge.visible = not _selection_summary_badge.text.is_empty()
	var unavailable := has_selection and bool(item.get("disabled", false))
	_selection_summary_state.text = str(item.get("disabled_reason", "当前项目不可选择。")) if unavailable else "当前暂不能确认。" if has_selection and _amount_confirm_disabled else ""
	_selection_summary_state.visible = not _selection_summary_state.text.is_empty()
	_selection_summary_state.add_theme_color_override("font_color", Color("59636a") if unavailable else UiTheme.INK)
	_selection_summary.show()
	_queue_fit()

func _cancel_selection() -> void:
	_summary_cancelled = true
	if _selection_summary != null:
		_selection_summary_title.text = ""
		_selection_summary_body.text = ""
		_selection_summary_badge.text = ""
		_selection_summary_state.text = ""
		if _balance_preview_label != null: _balance_preview_label.text = ""
		_selection_summary.hide()
	cancelled.emit()

func _add_amount_input(config: Dictionary) -> void:
	_amount_min = maxi(1, int(config.get("min", 1)))
	_amount_max = int(config.get("max", 0))
	var raw_balance_preview = config.get("balance_preview", null)
	if raw_balance_preview is Dictionary:
		var preview: Dictionary = Dictionary(raw_balance_preview)
		if preview.has("cash") and preview.has("deposit"):
			_balance_preview = {"cash": maxi(0, int(preview["cash"])), "deposit": maxi(0, int(preview["deposit"]))}
	var row := VBoxContainer.new()
	row.name = "ServiceAmountInputRow"
	row.add_theme_constant_override("separation", Layout.GAP)
	var label := Label.new()
	label.name = "ServiceAmountLabel"
	label.text = str(config.get("label", "金额"))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color("edf1f0"))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_amount_input = SpinBox.new()
	_amount_input.name = "ServiceAmountInput"
	_amount_input.step = 1.0
	_amount_input.rounded = true
	_amount_input.min_value = 1.0
	_amount_input.max_value = maxf(1.0, float(_amount_max))
	_amount_input.custom_minimum_size = Vector2(0, 60)
	_amount_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_amount_input.tooltip_text = "请输入正整数金额"
	_amount_input.value_changed.connect(func(_value: float): _refresh_amount_state())
	_amount_input.get_line_edit().text_changed.connect(func(_text: String): _refresh_amount_state())
	row.add_child(_amount_input)
	_operation_stack.add_child(row)
	if _has_balance_preview():
		_balance_preview_label = Label.new()
		_balance_preview_label.name = "ServiceBalancePreview"
		_balance_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_balance_preview_label.add_theme_font_size_override("font_size", 22)
		_balance_preview_label.add_theme_color_override("font_color", Color("59636a"))
		_balance_preview_label.custom_minimum_size = Vector2(0, 36)
		_operation_stack.add_child(_balance_preview_label)
	var initial := int(config.get("initial", 500))
	if _amount_max >= _amount_min:
		initial = clampi(initial, _amount_min, _amount_max)
	else:
		initial = maxi(1, _amount_min)
	_amount_input.value = float(initial)

func _refresh_amount_state() -> void:
	_refresh_confirm_state()
	_refresh_balance_preview()
	_refresh_selection_summary()
	call_deferred("_fit_to_viewport")

func _has_balance_preview() -> bool:
	return _balance_preview.has("cash") and _balance_preview.has("deposit")

func _refresh_choice_scroll_hint() -> void:
	if not is_instance_valid(_choice_scroll) or not is_instance_valid(_choice_scroll_hint): return
	var scroll_bar := _choice_scroll.get_v_scroll_bar()
	_choice_scroll_hint.visible = not _completion_only and not _building_choices and scroll_bar.max_value > scroll_bar.page + 1.0

func _queue_fit() -> void:
	if _fit_scheduled: return
	_fit_scheduled = true
	call_deferred("_finish_fit")

func _finish_fit() -> void:
	_fit_scheduled = false
	_fit_to_viewport()

func _fit_to_viewport() -> void:
	if _stack == null or _choice_scroll == null or _choice_grid == null: return
	var viewport_size: Vector2 = (get_parent() as Control).size if get_parent() is Control else get_viewport_rect().size
	if viewport_size.x <= 0 or viewport_size.y <= 0: return
	var has_side: bool = _side_scroll != null and _side_scroll.visible
	var preferred_width := 1280.0 if has_side else 1104.0
	var visible_rows: int = mini(2, ceili(float(_choice_grid.get_child_count()) / maxf(float(_choice_grid.columns), 1.0)))
	var preferred_height := 688.0 + float(maxi(0, visible_rows - 1)) * 144.0
	if _has_portrait: preferred_height = maxf(preferred_height, 752.0)
	if _building_choices:
		preferred_width = 1680.0 if _building_grid else 1568.0
		preferred_height = 1008.0 if _building_grid else 816.0
		if not _building_grid and _description_scroll.get_child_count() > 0:
			var description_height := clampf((_description_scroll.get_child(0) as Control).get_combined_minimum_size().y, 72.0, 280.0)
			_description_scroll.custom_minimum_size.y = description_height
			preferred_height += maxf(0.0, description_height - 160.0)
	if _completion_only:
		preferred_width = 1056.0
		preferred_height = 624.0 if _has_portrait else 480.0
	var width := minf(preferred_width, viewport_size.x - Layout.SAFE_MARGIN * 2.0)
	var height := minf(preferred_height, viewport_size.y - Layout.SAFE_MARGIN * 2.0)
	# All variable-length regions scroll inside this shell; the action row is
	# outside those regions, so amounts and confirmations keep a stable place.
	position = (viewport_size - Vector2(width, height)) * 0.5
	size = Vector2(width, height)
	for item in _choice_grid.get_children():
		if not item is Button: continue
		var building := item.get_node_or_null("BuildingChoiceLayout") as HBoxContainer
		if building != null:
			(item as Button).custom_minimum_size.y = maxf(BUILDING_CHOICE_HEIGHT, building.get_combined_minimum_size().y + Layout.COMPACT_PADDING * 2.0)
			continue
		var product := item.get_node_or_null("ProductChoiceLayout") as HBoxContainer
		var disabled_layout := item.get_node_or_null("DisabledChoiceLayout") as HBoxContainer
		var layout: Container = product if product != null else disabled_layout
		if layout != null:
			var required := layout.get_combined_minimum_size().y + Layout.COMPACT_PADDING * 2.0
			(item as Button).custom_minimum_size.y = maxf(168.0 if product != null else 120.0, required)

func _add_choice(item: Dictionary, kind: String) -> void:
	var item_id := str(item.get("id", ""))
	if item_id.is_empty(): return
	_choice_items[item_id] = item.duplicate(true)
	var choice := ProtocolButton.new()
	choice.configure("", "", "", false, item_id == _selected_id, 23)
	var has_product_glyph := bool(item.get("card_glyph", false)) and not str(item.get("id", "")).is_empty()
	var has_building_preview := item.get("building_preview", null) is Dictionary
	choice.name = ("ServiceChoice_%s" % item_id).validate_node_name()
	choice.set_meta("choice_id",item_id)
	choice.toggle_mode = true
	choice.button_pressed = item_id == _selected_id
	choice.disabled = bool(item.get("disabled", false))
	var disabled_reason := str(item.get("disabled_reason", "")) if choice.disabled else ""
	if item.get("portrait") is Texture2D:
		choice.icon = item["portrait"]
		choice.expand_icon = true
		choice.add_theme_constant_override("icon_max_width",48)
	choice.tooltip_text = str(item.get("tooltip", item.get("summary", "")))
	if not disabled_reason.is_empty():
		choice.tooltip_text += "\n" + disabled_reason
	var choice_icon := {"ENERGY_CENTER":"energy_center", "RESEARCH_INSTITUTE":"research_institute", "COMMERCIAL_CENTER":"commercial_center", "PARK":"park", "DEPOSIT":"bank_deposit", "WITHDRAW":"bank_withdraw"}
	if choice_icon.has(item_id) and not has_building_preview:
		choice.icon = UIIcons.get_icon(str(choice_icon[item_id]))
		choice.add_theme_constant_override("icon_max_width",28)
	# Product cards retain enough vertical room for the icon, effect and price;
	# long lists still use the single bounded choice scroll region.
	choice.custom_minimum_size = Vector2(0, BUILDING_CHOICE_HEIGHT if has_building_preview else 168 if has_product_glyph else (112 if kind == "CARD" else 80))
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.text = "" if has_product_glyph or has_building_preview else "%s\n%s%s" % [str(item.get("title", "选择")), str(item.get("summary", "")), ("\n" + str(item.get("badge", ""))) if not str(item.get("badge", "")).is_empty() else ""]
	choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	choice.alignment = HORIZONTAL_ALIGNMENT_LEFT if kind == "CARD" else HORIZONTAL_ALIGNMENT_CENTER
	choice.add_theme_font_size_override("font_size", 24)
	_style_choice(choice, choice.button_pressed)
	choice.pressed.connect(func(id = item_id): _select(id))
	if has_building_preview:
		_add_building_choice_content(choice, item)
	elif has_product_glyph:
		_add_product_choice_content(choice, item)
	elif not disabled_reason.is_empty():
		_add_disabled_choice_content(choice, item, disabled_reason)
	_choice_grid.add_child(choice)

func _add_building_choice_content(choice: Button, item: Dictionary) -> void:
	var preview: Dictionary = Dictionary(item.get("building_preview", {}))
	var layout := HBoxContainer.new()
	layout.name = "BuildingChoiceLayout"
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = Layout.COMPACT_PADDING; layout.offset_right = -Layout.COMPACT_PADDING
	layout.offset_top = Layout.COMPACT_PADDING; layout.offset_bottom = -Layout.COMPACT_PADDING
	layout.add_theme_constant_override("separation", Layout.GAP)
	layout.resized.connect(_queue_fit)
	# Wrapped text initially measures against an unset width. Refit once its
	# measured minimum settles, or the first very tall estimate stays latched.
	layout.minimum_size_changed.connect(_queue_fit)
	choice.add_child(layout)
	var mode := str(preview.get("mode", "CURRENT"))
	if mode == "UPGRADE":
		layout.add_child(_building_model_column(preview.get("before", null), "当前", "空地 · 尚未建造" if bool(preview.get("before_empty", false)) else "当前外观资料不可用"))
		var arrow := _summary_label("BuildingUpgradeArrow", 30, UiTheme.MUTED)
		arrow.text = "→"
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		layout.add_child(arrow)
		layout.add_child(_building_model_column(preview.get("after", null), "升级后", "目标外观资料不可用"))
	elif mode == "BUILD":
		layout.add_child(_building_model_column(preview.get("after", null), "建成后", "目标外观资料不可用"))
	else:
		layout.add_child(_building_model_column(preview.get("current", null), str(preview.get("caption", "当前建筑")), str(preview.get("empty_text", "外观资料不可用"))))
	var copy := VBoxContainer.new()
	copy.name = "BuildingChoiceCopy"
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.add_theme_constant_override("separation", Layout.SMALL_GAP)
	layout.add_child(copy)
	var title := _summary_label("BuildingChoiceTitle", 24, UiTheme.INK)
	title.text = str(item.get("title", "建筑"))
	copy.add_child(title)
	for field in ["summary", "badge"]:
		var content := str(item.get(field, ""))
		if content.is_empty(): continue
		var line := _summary_label("BuildingChoiceEffect" if field == "summary" else "BuildingChoiceCost", 22, UiTheme.MUTED if field == "summary" else UiTheme.INK)
		line.text = content
		copy.add_child(line)
	var reason := str(item.get("disabled_reason", "")) if choice.disabled else ""
	if not reason.is_empty():
		var state := _summary_label("ServiceDisabledReason", 20, UiTheme.DANGER)
		state.text = reason
		copy.add_child(state)

func _building_model_column(model: Variant, caption: String, empty_text: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = "BuildingModelPreview"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.custom_minimum_size.x = BUILDING_IMAGE_SIZE.x
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", Layout.SMALL_GAP)
	var texture: Texture2D = BuildingPreview.texture_for(model)
	if texture != null:
		var image := TextureRect.new()
		image.name = "BuildingModelImage"
		image.texture = texture
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = BUILDING_IMAGE_SIZE
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.set_meta("building_preview_path", BuildingPreview.path_for(model))
		column.add_child(image)
	else:
		var missing := _summary_label("BuildingModelUnavailable", 20, UiTheme.MUTED)
		missing.text = empty_text if BuildingPreview.path_for(model).is_empty() else "建筑预览暂不可用"
		missing.custom_minimum_size = BUILDING_IMAGE_SIZE
		missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		missing.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		column.add_child(missing)
	var label := _summary_label("BuildingModelCaption", 18, UiTheme.MUTED)
	label.text = caption + "\n" + BuildingPreview.label_for(model) if not BuildingPreview.path_for(model).is_empty() else caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	return column

func _add_disabled_choice_content(choice: Button, item: Dictionary, reason: String) -> void:
	# This row remains the original disabled Button inside ServiceChoiceScroll.
	# A wrapping child label makes the reason readable without hover or focus.
	var layout := HBoxContainer.new()
	layout.name = "DisabledChoiceLayout"
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = Layout.COMPACT_PADDING; layout.offset_right = -Layout.COMPACT_PADDING; layout.offset_top = Layout.COMPACT_PADDING; layout.offset_bottom = -Layout.COMPACT_PADDING
	layout.add_theme_constant_override("separation", Layout.GAP)
	layout.resized.connect(_queue_fit)
	choice.add_child(layout)
	if choice.icon != null:
		var icon := TextureRect.new()
		icon.texture = choice.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(36, 36)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layout.add_child(icon)
	choice.icon = null
	choice.text = ""
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_theme_constant_override("separation", Layout.SMALL_GAP)
	layout.add_child(copy)
	var description := Label.new()
	description.text = "%s\n%s%s" % [str(item.get("title", "选择")), str(item.get("summary", "")), ("\n" + str(item.get("badge", ""))) if not str(item.get("badge", "")).is_empty() else ""]
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 24)
	description.add_theme_color_override("font_color", UiTheme.MUTED)
	description.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(description)
	var state := Label.new()
	state.name = "ServiceDisabledReason"
	state.text = "不可用：" + reason
	state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	state.add_theme_font_size_override("font_size", 22)
	state.add_theme_color_override("font_color", UiTheme.DANGER)
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(state)

func _add_product_choice_content(choice: Button, item: Dictionary) -> void:
	var layout := HBoxContainer.new()
	layout.name = "ProductChoiceLayout"
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = Layout.COMPACT_PADDING; layout.offset_right = -Layout.COMPACT_PADDING; layout.offset_top = Layout.COMPACT_PADDING; layout.offset_bottom = -Layout.COMPACT_PADDING
	layout.add_theme_constant_override("separation", Layout.GAP)
	layout.resized.connect(_queue_fit)
	choice.add_child(layout)
	var glyph := CardTile.new()
	glyph.name = "ProductCardGlyph"
	glyph.icon_only = true
	glyph.configure(str(item.get("id", "")), "", "", false)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.focus_mode = Control.FOCUS_NONE
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	layout.add_child(glyph)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", Layout.SMALL_GAP)
	layout.add_child(text)
	var title := Label.new()
	title.text = str(item.get("title", "商品卡"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 24)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(title)
	var price := Label.new()
	price.name = "ProductPrice"
	price.text = str(item.get("badge", ""))
	price.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	price.add_theme_font_size_override("font_size", 22)
	price.add_theme_color_override("font_color", Color("14191c"))
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(price)
	var effect := Label.new()
	effect.name = "ProductEffect"
	effect.text = str(item.get("summary", ""))
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.add_theme_font_size_override("font_size", 20)
	effect.add_theme_color_override("font_color", UiTheme.MUTED)
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(effect)
	var disabled_reason := str(item.get("disabled_reason", "")) if choice.disabled else ""
	if not disabled_reason.is_empty():
		var state := Label.new()
		state.name = "ServiceDisabledReason"
		state.text = "不可用：" + disabled_reason
		state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		state.add_theme_font_size_override("font_size", 22)
		state.add_theme_color_override("font_color", UiTheme.DANGER)
		state.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_child(state)

func _style_choice(choice: Button, selected: bool) -> void:
	if choice is ProtocolButton:
		(choice as ProtocolButton).set_emphasis(false, selected, 23)
	else:
		UiTheme.button(choice, false, selected, 23)

func _select(item_id: String) -> void:
	if item_id.is_empty() or not _choice_items.has(item_id): return
	var item: Dictionary = Dictionary(_choice_items.get(item_id, {}))
	if bool(item.get("disabled", false)): return
	_selected_id = item_id
	for node in _choice_grid.get_children():
		if node is Button:
			var selected := str(node.get_meta("choice_id", "")) == item_id
			node.button_pressed = selected
			if selected and _choice_scroll != null:
				_choice_scroll.call_deferred("ensure_control_visible",node)
			_style_choice(node as Button, selected)
	_refresh_amount_limit()
	_refresh_confirm_state()
	_refresh_selection_summary()
	item_selected.emit(item_id)

func _emit_confirm() -> void:
	if _amount_input != null:
		var pending := _pending_amount()
		if not bool(pending.get("valid", false)):
			_refresh_confirm_state()
			return
		_amount_input.apply()
		_refresh_confirm_state()
	if _confirm != null and _confirm.disabled: return
	if not _selected_id.is_empty(): confirmed.emit(_selected_id)

func get_amount() -> int:
	if _amount_input == null: return 0
	var pending := _pending_amount()
	if not bool(pending.get("valid", false)):
		_refresh_confirm_state()
		return 0
	var amount := int(pending.get("amount", 0))
	_amount_input.apply()
	return amount

func _amount_cap_for_selected() -> int:
	var cap := _amount_max
	if _choice_items.has(_selected_id):
		var item: Dictionary = Dictionary(_choice_items.get(_selected_id, {}))
		if item.has("max_amount"): cap = mini(cap, int(item.get("max_amount", 0)))
	return cap

func _refresh_amount_limit() -> void:
	if _amount_input == null: return
	var cap := _amount_cap_for_selected()
	_amount_input.max_value = maxf(1.0, float(cap))
	if cap >= _amount_min:
		_amount_input.value = clampf(_amount_input.value, float(_amount_min), float(cap))
	else:
		_amount_input.value = float(maxi(1, _amount_min))
	_refresh_balance_preview()

func _amount_is_usable() -> bool:
	var pending := _pending_amount()
	return bool(pending.get("valid", false))

func _pending_amount() -> Dictionary:
	if _amount_input == null: return {"valid": false, "amount": 0}
	var item: Dictionary = Dictionary(_choice_items.get(_selected_id, {}))
	if _selected_id.is_empty() or item.is_empty() or bool(item.get("disabled", false)):
		return {"valid": false, "amount": 0}
	var cap := _amount_cap_for_selected()
	if cap < _amount_min: return {"valid": false, "amount": 0}
	var line_edit := _amount_input.get_line_edit()
	if line_edit == null: return {"valid": false, "amount": 0}
	var raw := line_edit.text.strip_edges()
	if raw.is_empty() or not raw.is_valid_int(): return {"valid": false, "amount": 0}
	var amount := int(raw)
	if amount <= 0 or amount < _amount_min or amount > cap:
		return {"valid": false, "amount": 0}
	return {"valid": true, "amount": amount}

func _balance_action_name(action: String) -> String:
	return "存入" if action == "DEPOSIT" else "取出"

func _balance_unavailable_text(action: String) -> String:
	var balance_key := "cash" if action == "DEPOSIT" else "deposit"
	var balance_name := "现金" if action == "DEPOSIT" else "存款"
	if int(_balance_preview.get(balance_key, 0)) < _amount_min:
		return "本次无法%s：%s为 0。" % [_balance_action_name(action), balance_name]
	return "本次%s已完成，不能再次%s。" % [_balance_action_name(action), _balance_action_name(action)]

func _balance_selection_hint() -> String:
	var notes: Array[String] = []
	for action in ["DEPOSIT", "WITHDRAW"]:
		var item: Dictionary = Dictionary(_choice_items.get(action, {}))
		if not item.is_empty() and bool(item.get("disabled", false)):
			notes.append(_balance_unavailable_text(action))
	if notes.is_empty():
		return "请选择存入或取出，随后显示本次上限和余额变化。"
	return "请选择可用操作。" + " ".join(notes)

func _invalid_balance_amount_text(action: String, cap: int) -> String:
	var line_edit := _amount_input.get_line_edit()
	var raw := line_edit.text.strip_edges() if line_edit != null else ""
	var verb := _balance_action_name(action)
	if raw.is_empty() or not raw.is_valid_int():
		return "本次最多可%s %d；请输入 1–%d 的正整数后显示余额变化。" % [verb, cap, cap]
	var amount := int(raw)
	if amount > cap:
		return "输入金额超过本次可%s上限 %d；不显示余额变化。" % [verb, cap]
	return "请输入 1–%d 的正整数；不显示余额变化。" % cap

func _refresh_balance_preview() -> void:
	if _balance_preview_label == null: return
	if not _has_balance_preview():
		_balance_preview_label.hide()
		return
	var action := _selected_id
	if action not in ["DEPOSIT", "WITHDRAW"]:
		_balance_preview_label.text = _balance_selection_hint()
		_balance_preview_label.show()
		return
	var item: Dictionary = Dictionary(_choice_items.get(action, {}))
	if item.is_empty() or bool(item.get("disabled", false)):
		_balance_preview_label.text = _balance_unavailable_text(action)
		_balance_preview_label.show()
		return
	var cap := _amount_cap_for_selected()
	if cap < _amount_min:
		_balance_preview_label.text = _balance_unavailable_text(action)
		_balance_preview_label.show()
		return
	var pending := _pending_amount()
	if not bool(pending.get("valid", false)):
		_balance_preview_label.text = _invalid_balance_amount_text(action, cap)
		_balance_preview_label.show()
		return
	var amount := int(pending.get("amount", 0))
	var cash := int(_balance_preview["cash"])
	var deposit := int(_balance_preview["deposit"])
	var cash_after := cash - amount if action == "DEPOSIT" else cash + amount
	var deposit_after := deposit + amount if action == "DEPOSIT" else deposit - amount
	_balance_preview_label.text = "本次最多可%s %d\n确认后现金 %d → %d\n确认后存款 %d → %d" % [_balance_action_name(action), cap, cash, cash_after, deposit, deposit_after]
	_balance_preview_label.show()

func _refresh_confirm_state() -> void:
	if _confirm == null: return
	var item: Dictionary = Dictionary(_choice_items.get(_selected_id, {}))
	var selection_valid := not _selected_id.is_empty() and not item.is_empty() and not bool(item.get("disabled", false))
	_confirm.text = str(item.get("confirm_label", _confirm_label)) if selection_valid else _confirm_label
	_confirm.icon = UIIcons.get_icon("action_replace" if "换牌" in _confirm.text else "action_confirm")
	_confirm.disabled = _amount_confirm_disabled or not selection_valid
	if _confirm.disabled: return
	if _amount_input != null: _confirm.disabled = not _amount_is_usable()


