extends Control

## Displays supplied public strings only. No files, Match, restore or save logic.
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")

var _heading: Label
var _detail: Label
var _saved_at: Label
var _copy: Dictionary = {"heading":"尚无可继续对局", "detail":"开始游戏可准备全新对局。"}

func _ready() -> void:
	name = "TitlePublicSaveSummary"
	custom_minimum_size = Vector2(0, 104)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	theme = UiTheme.build()
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var style: StyleBoxFlat = UiTheme.panel(Color("20272ce6"), UiTheme.ACCENT, 0, 12)
	style.set_border_width_all(0)
	style.border_width_left = 3
	panel.add_theme_stylebox_override("panel", style)
	var columns := HBoxContainer.new()
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_theme_constant_override("separation", 16)
	panel.add_child(columns)
	var index := Label.new()
	index.text = "SAVE\n01"
	index.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	index.custom_minimum_size = Vector2(52, 0)
	index.add_theme_font_size_override("font_size", 18)
	index.add_theme_color_override("font_color", UiTheme.ACCENT)
	index.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_child(index)
	var stack: VBoxContainer = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 3)
	columns.add_child(stack)
	_heading = Label.new()
	_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_heading.add_theme_font_size_override("font_size", 21)
	_heading.add_theme_color_override("font_color", Color("eef2f3"))
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_heading)
	_detail = Label.new()
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_theme_font_size_override("font_size", 20)
	_detail.add_theme_color_override("font_color", Color("c9d0d4"))
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_detail)
	_saved_at = Label.new()
	_saved_at.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_saved_at.add_theme_font_size_override("font_size", 18)
	_saved_at.add_theme_color_override("font_color", Color("c9d0d4"))
	stack.add_child(_saved_at)
	_apply_copy()

func present(public_copy: Dictionary) -> void:
	# Retain just the two already-public display strings, never a save payload.
	_copy = {"heading":str(public_copy.get("heading", "保存摘要未提供")), "detail":str(public_copy.get("detail", "")), "saved_at":str(public_copy.get("saved_at", ""))}
	_apply_copy()

func show_feedback(message: String) -> void:
	_copy = {"heading":"继续存档", "detail":message}
	_apply_copy()

func _apply_copy() -> void:
	if _heading == null or _detail == null: return
	_heading.text = str(_copy.heading)
	_detail.text = str(_copy.detail)
	_saved_at.text = str(_copy.get("saved_at", ""))
	_saved_at.visible = not _saved_at.text.is_empty()
	tooltip_text = _heading.text + "\n" + _detail.text
