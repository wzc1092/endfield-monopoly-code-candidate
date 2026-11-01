class_name MapFMapGuide
extends Control

# REBUILD02_A_AUXILIARY
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")
const BuildingPreview = preload("res://scripts/map_f_building_preview.gd")
const DesignFrame = preload("res://scripts/map_f_design_frame.gd")
const ProtocolButton = preload("res://scripts/map_f_protocol_button.gd")

## Read-only Map F directory. The parent owns match data and the camera; this
## control only presents copies of the public rows supplied through present().

signal closed
signal focus_requested(cell_id: String)

const KIND_ALL := 0
const KIND_STANDARD := 1
const KIND_LARGE := 2
const KIND_FUNCTION := 3

const OWNER_ALL := 0
const OWNER_ACTIVE := 1
const OWNER_OTHER := 2
const OWNER_UNOWNED := 3

var _all_rows: Array[Dictionary] = []
var _visible_rows: Array[Dictionary] = []
var _selected_row: Dictionary = {}
var _active_player_index: int = -1
var _has_presented: bool = false
var _built: bool = false

var _search: LineEdit
var _kind_filter: OptionButton
var _owner_filter: OptionButton
var _region_filter: OptionButton
var _overview: Label
var _list: ItemList
var _count: Label
var _empty: Label
var _title: Label
var _description: Label
var _focus_button: Button
var _close_button: Button
var _file_id: Label
var _region_value: Label
var _kind_value: Label
var _owner_value: Label
var _building_preview: HBoxContainer
var _building_image: TextureRect
var _building_caption: Label


func _init() -> void:
	visible = false


func _ready() -> void:
	_build_ui()
	if not _has_presented:
		hide()


func present(rows: Array[Dictionary], active_player_index: int) -> void:
	_build_ui()
	_all_rows.clear()
	_visible_rows.clear()
	_selected_row.clear()
	_refresh_building_preview({})
	_active_player_index = active_player_index
	_has_presented = true
	for row: Dictionary in rows:
		_all_rows.append(_copy_row(row))
	_search.clear()
	_kind_filter.select(KIND_ALL)
	_owner_filter.select(OWNER_ALL)
	_region_filter.select(0)
	_update_overview()
	refresh_filter()
	show()
	_list.call_deferred("grab_focus")


func hide_guide() -> void:
	hide()
	closed.emit()


func get_selected_row() -> Dictionary:
	return _copy_row(_selected_row)


## Public for controller-independent checks after changing a filter or search.
func refresh_filter() -> void:
	_build_ui()
	_visible_rows.clear()
	_clear_selection()
	var query: String = _search.text.strip_edges().to_lower()
	for row: Dictionary in _all_rows:
		if _matches_filters(row, query):
			_visible_rows.append(_copy_row(row))
	_rebuild_list()


func _build_ui() -> void:
	if _built: return
	_built = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.name = "MapGuideBackdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.025, 0.04, 0.055, 0.76)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	var frame := DesignFrame.new()
	frame.backdrop_enabled = false
	frame.name = "MapGuideDesignFrame"
	add_child(frame)
	var panel := PanelContainer.new()
	panel.name = "MapGuidePanel"
	panel.theme = UiTheme.build()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _panel_style())
	frame.add_child(panel)
	UiTheme.place(panel, Layout.centered_rect(Vector2(1696, 968)))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", Layout.GAP)
	panel.add_child(stack)
	var heading := HBoxContainer.new()
	heading.custom_minimum_size = Vector2(0, 52)
	heading.add_theme_constant_override("separation", Layout.GAP)
	stack.add_child(heading)
	var marker := _caption("REGION ARCHIVE", 18, UiTheme.ACCENT)
	marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_child(marker)
	var heading_label := _caption("地图资料", 32, Color("edf1f0"))
	heading_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(heading_label)
	_count = _caption("", 21, Color("c5d0d5"))
	_count.name = "MapGuideCount"
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_child(_count)
	var toolbar := PanelContainer.new()
	toolbar.name = "MapGuideFilterToolbar"
	toolbar.add_theme_stylebox_override("panel", UiTheme.panel(Color("d5dde0"), Color("91a0a8"), 0, Layout.COMPACT_PADDING))
	stack.add_child(toolbar)
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", Layout.GAP)
	toolbar.add_child(filters)
	var search_group := _filter_group(filters, "关键词", 432)
	search_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search = LineEdit.new()
	_search.name = "MapGuideSearch"
	_search.placeholder_text = "搜索地点、区域、归属或说明"
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(432, 52)
	_search.add_theme_font_size_override("font_size", 22)
	_search.text_changed.connect(_on_search_changed)
	search_group.add_child(_search)
	var kind_group := _filter_group(filters, "地点类型", 224)
	_kind_filter = OptionButton.new()
	_kind_filter.name = "MapGuideKindFilter"
	_kind_filter.custom_minimum_size = Vector2(224, 52)
	_kind_filter.add_theme_font_size_override("font_size", 22)
	for copy in ["全部类型", "普通地产", "大型地产", "功能格"]: _kind_filter.add_item(copy)
	_kind_filter.item_selected.connect(_on_filter_changed)
	kind_group.add_child(_kind_filter)
	var owner_group := _filter_group(filters, "产权归属", 224)
	_owner_filter = OptionButton.new()
	_owner_filter.name = "MapGuideOwnerFilter"
	_owner_filter.custom_minimum_size = Vector2(224, 52)
	_owner_filter.add_theme_font_size_override("font_size", 22)
	for copy in ["全部归属", "当前角色", "其他角色", "无主地产"]: _owner_filter.add_item(copy)
	_owner_filter.item_selected.connect(_on_filter_changed)
	owner_group.add_child(_owner_filter)
	var region_group := _filter_group(filters, "所在区域", 224)
	_region_filter = OptionButton.new()
	_region_filter.name = "MapGuideRegionFilter"
	_region_filter.custom_minimum_size = Vector2(224, 52)
	_region_filter.add_theme_font_size_override("font_size", 22)
	for region_name in ["全部区域", "武陵", "四号谷地", "公共设施"]: _region_filter.add_item(region_name)
	_region_filter.item_selected.connect(_on_filter_changed)
	region_group.add_child(_region_filter)
	var reset := ProtocolButton.new()
	reset.name = "MapGuideResetFilters"
	reset.configure("重置", "", "", false, false, 22)
	reset.custom_minimum_size = Vector2(124, 52)
	reset.size_flags_vertical = Control.SIZE_SHRINK_END
	reset.pressed.connect(_reset_filters)
	filters.add_child(reset)
	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", Layout.GAP)
	stack.add_child(content)
	var list_panel := PanelContainer.new()
	list_panel.name = "MapGuideLocationTable"
	list_panel.custom_minimum_size = Vector2(634, 0)
	list_panel.add_theme_stylebox_override("panel", UiTheme.panel(Color("d8e0e2"), Color("91a0a8"), 0, Layout.COMPACT_PADDING))
	content.add_child(list_panel)
	var list_column := VBoxContainer.new()
	list_column.add_theme_constant_override("separation", Layout.GAP)
	list_panel.add_child(list_column)
	list_column.add_child(_caption("地点表  /  名称 · 当前归属", 20, UiTheme.MUTED))
	_list = ItemList.new()
	_list.name = "MapGuideList"
	_list.custom_minimum_size = Vector2(602, 360)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.max_columns = 1
	_list.allow_reselect = true
	_list.add_theme_font_size_override("font_size", 23)
	_list.add_theme_constant_override("line_separation", 5)
	_list.add_theme_constant_override("v_separation", Layout.GAP)
	_list.item_selected.connect(_on_list_item_selected)
	list_column.add_child(_list)
	_empty = _caption("没有符合条件的地点", 22, UiTheme.MUTED)
	_empty.name = "MapGuideEmpty"
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.visible = false
	list_column.add_child(_empty)
	var document := PanelContainer.new()
	document.name = "MapGuideLocationDossier"
	document.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	document.size_flags_vertical = Control.SIZE_EXPAND_FILL
	document.add_theme_stylebox_override("panel", UiTheme.panel(Color("e8ecec"), Color("c6cfd2"), 0, Layout.PANEL_PADDING))
	content.add_child(document)
	var detail_column := VBoxContainer.new()
	detail_column.add_theme_constant_override("separation", Layout.GAP)
	document.add_child(detail_column)
	_file_id = _caption("LOCATION FILE  /  地点档案", 18, UiTheme.MUTED)
	_file_id.name = "MapGuideFileId"
	detail_column.add_child(_file_id)
	_title = _caption("请选择地点", 36, UiTheme.INK)
	_title.name = "MapGuideTitle"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_column.add_child(_title)
	var facts := HBoxContainer.new()
	facts.add_theme_constant_override("separation", Layout.GAP)
	detail_column.add_child(facts)
	_region_value = _fact_cell(facts, "区域")
	_kind_value = _fact_cell(facts, "类型")
	_owner_value = _fact_cell(facts, "归属")
	var separator := ColorRect.new()
	separator.color = UiTheme.INK
	separator.custom_minimum_size = Vector2(0, 2)
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_column.add_child(separator)
	_building_preview = HBoxContainer.new()
	_building_preview.name = "MapGuideBuildingPreview"
	_building_preview.add_theme_constant_override("separation", Layout.GAP)
	_building_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_building_preview.visible = false
	detail_column.add_child(_building_preview)
	_building_image = TextureRect.new()
	_building_image.name = "MapGuideBuildingImage"
	_building_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_building_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_building_image.custom_minimum_size = Vector2(224, 224)
	_building_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_building_preview.add_child(_building_image)
	_building_caption = _caption("", 24, UiTheme.INK)
	_building_caption.name = "MapGuideBuildingCaption"
	_building_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_building_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_building_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_building_preview.add_child(_building_caption)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.name = "MapGuideDetailScroll"
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_column.add_child(detail_scroll)
	_description = _caption("从左侧选择地点，即可查看其区域、类型和当前归属。", 24, UiTheme.INK)
	_description.name = "MapGuideDescription"
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_description.add_theme_constant_override("line_spacing", 6)
	detail_scroll.add_child(_description)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", Layout.GAP)
	stack.add_child(actions)
	_overview = _caption("", 18, Color("c5d0d5"))
	_overview.name = "MapGuidePublicOverview"
	_overview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overview.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	actions.add_child(_overview)
	var close := ProtocolButton.new()
	close.name = "MapGuideCloseButton"
	close.configure("关闭", "return", "", false, false, 24)
	close.custom_minimum_size = Vector2(180, Layout.PRIMARY_HEIGHT)
	close.pressed.connect(hide_guide)
	_close_button = close
	actions.add_child(close)
	var focus := ProtocolButton.new()
	focus.name = "MapGuideFocusButton"
	focus.configure("定位到地图", "follow", "", true, false, 24)
	focus.custom_minimum_size = Vector2(268, Layout.PRIMARY_HEIGHT)
	focus.disabled = true
	focus.pressed.connect(_request_focus)
	_focus_button = focus
	actions.add_child(focus)

func _caption(copy: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = copy
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _filter_group(host: HBoxContainer, title: String, width: float) -> VBoxContainer:
	var group := VBoxContainer.new()
	group.custom_minimum_size = Vector2(width, 0)
	group.add_theme_constant_override("separation", Layout.SMALL_GAP)
	host.add_child(group)
	group.add_child(_caption(title, 17, UiTheme.MUTED))
	return group

func _fact_cell(host: HBoxContainer, title: String) -> Label:
	var plate := PanelContainer.new()
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.add_theme_stylebox_override("panel", UiTheme.panel(Color("d1dade"), Color("9fadb4"), 0, Layout.COMPACT_PADDING))
	host.add_child(plate)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", Layout.SMALL_GAP)
	plate.add_child(stack)
	stack.add_child(_caption(title, 17, UiTheme.MUTED))
	var value := _caption("—", 22, UiTheme.INK)
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(value)
	return value

func _panel_style() -> StyleBoxFlat:
	return UiTheme.panel(Color("232b30"), UiTheme.EDGE, 0, Layout.PANEL_PADDING)

func _matches_filters(row: Dictionary, query: String) -> bool:
	var kind: String = str(row.get("kind", ""))
	match _region_filter.selected:
		1:
			if str(row.get("region", "")) != "武陵": return false
		2:
			if str(row.get("region", "")) != "四号谷地": return false
		3:
			if kind != "FUNCTION": return false
	match _kind_filter.selected:
		KIND_STANDARD:
			if kind != "STANDARD":
				return false
		KIND_LARGE:
			if kind != "LARGE":
				return false
		KIND_FUNCTION:
			if kind != "FUNCTION":
				return false
	var owner_index: int = int(row.get("owner_index", -1))
	match _owner_filter.selected:
		OWNER_ACTIVE:
			if kind == "FUNCTION" or _active_player_index < 0 or owner_index != _active_player_index:
				return false
		OWNER_OTHER:
			if kind == "FUNCTION" or owner_index < 0 or owner_index == _active_player_index:
				return false
		OWNER_UNOWNED:
			if kind == "FUNCTION" or owner_index != -1:
				return false
	if query.is_empty():
		return true
	var search_text: String = "%s\n%s\n%s\n%s\n%s" % [
		str(row.get("title", "")),
		str(row.get("region", "")),
		str(row.get("owner_name", "")),
		str(row.get("description", "")),
		str(row.get("id", ""))
	]
	return search_text.to_lower().contains(query)


func _rebuild_list() -> void:
	_list.clear()
	for index in range(_visible_rows.size()):
		var row: Dictionary = _visible_rows[index]
		var title: String = str(row.get("title", "未命名地点"))
		var region: String = str(row.get("region", "未标注区域"))
		# Keep the one-line index scannable; region/type remain in the dossier.
		_list.add_item("%02d  %s · %s" % [index + 1, title, _owner_label(row)])
		_list.set_item_tooltip(_list.item_count - 1, "%s\n区域：%s\n类型：%s\n归属：%s" % [title, region, _kind_label(str(row.get("kind", ""))), _owner_label(row)])
	_count.text = "显示 %d / %d 个地点" % [_visible_rows.size(), _all_rows.size()]
	_empty.visible = _visible_rows.is_empty()

func _clear_selection() -> void:
	_selected_row.clear()
	_refresh_building_preview({})
	if _file_id != null: _file_id.text = "LOCATION FILE  /  地点档案"
	for value in [_region_value, _kind_value, _owner_value]:
		if value != null: (value as Label).text = "—"
	if _list != null:
		_list.deselect_all()
	if _title != null:
		_title.text = "请选择地点"
	if _description != null:
		_description.text = "从左侧选择地点，即可查看其区域、类型和当前归属。"
	if _focus_button != null:
		_focus_button.disabled = true


func _copy_row(row: Dictionary) -> Dictionary:
	return row.duplicate(true)


func _kind_label(kind: String) -> String:
	match kind:
		"STANDARD":
			return "普通地产"
		"LARGE":
			return "大型地产"
		"FUNCTION":
			return "功能格"
		_:
			return "未分类"


func _owner_label(row: Dictionary) -> String:
	if str(row.get("kind", "")) == "FUNCTION":
		return "公共功能"
	if int(row.get("owner_index", -1)) < 0:
		return "无主"
	var owner_name: String = str(row.get("owner_name", ""))
	return owner_name if not owner_name.is_empty() else "已归属"


func _on_search_changed(_text: String) -> void:
	refresh_filter()


func _on_filter_changed(_selected: int) -> void:
	refresh_filter()


func _reset_filters() -> void:
	_search.clear()
	_kind_filter.select(KIND_ALL)
	_owner_filter.select(OWNER_ALL)
	_region_filter.select(0)
	refresh_filter()
	_list.grab_focus()


func _update_overview() -> void:
	var standard: int = 0
	var large: int = 0
	var functions: int = 0
	var owned: int = 0
	var unowned: int = 0
	for row: Dictionary in _all_rows:
		match str(row.get("kind", "")):
			"STANDARD": standard += 1
			"LARGE": large += 1
			"FUNCTION": functions += 1
		if str(row.get("kind", "")) != "FUNCTION":
			if int(row.get("owner_index", -1)) < 0: unowned += 1
			else: owned += 1
	_overview.text = "普通地产 %d · 大型地产 %d · 公共设施 %d  |  已归属 %d · 无主 %d\n资料取自当前公开状态；定位只移动视角，角色仍沿道路行动。" % [standard,large,functions,owned,unowned]


func _on_list_item_selected(index: int) -> void:
	if index < 0 or index >= _visible_rows.size():
		_clear_selection()
		return
	_selected_row = _copy_row(_visible_rows[index])
	var title: String = str(_selected_row.get("title", "未命名地点"))
	_title.text = title
	_refresh_building_preview(_selected_row)
	_file_id.text = "LOCATION FILE  /  " + str(_selected_row.get("id", "地点档案"))
	_region_value.text = str(_selected_row.get("region", "未标注区域"))
	_kind_value.text = _kind_label(str(_selected_row.get("kind", "")))
	_owner_value.text = _owner_label(_selected_row)
	_description.text = "区域：%s\n类型：%s\n归属：%s\n\n%s" % [
		str(_selected_row.get("region", "未标注区域")),
		_kind_label(str(_selected_row.get("kind", ""))),
		_owner_label(_selected_row),
		str(_selected_row.get("description", "暂无说明。"))
	]
	_focus_button.disabled = false


func _refresh_building_preview(row: Dictionary) -> void:
	if _building_preview == null: return
	_building_image.texture = null
	_building_caption.text = ""
	_building_preview.hide()
	var raw_preview: Variant = row.get("building_preview", null)
	if not raw_preview is Dictionary: return
	var preview: Dictionary = raw_preview
	var model: Variant = preview.get("current", null)
	var texture: Texture2D = BuildingPreview.texture_for(model)
	_building_image.texture = texture
	_building_image.visible = texture != null
	_building_image.set_meta("building_preview_path", BuildingPreview.path_for(model))
	if BuildingPreview.path_for(model).is_empty():
		_building_caption.text = str(preview.get("empty_text", "当前建筑外观资料不可用"))
	else:
		_building_caption.text = BuildingPreview.label_for(model) + "\n当前实际建筑"
		if texture == null: _building_caption.text += "\n建筑预览暂不可用"
	_building_preview.show()

func _request_focus() -> void:
	if _selected_row.is_empty():
		return
	focus_requested.emit(str(_selected_row.get("cell_id", "")))

