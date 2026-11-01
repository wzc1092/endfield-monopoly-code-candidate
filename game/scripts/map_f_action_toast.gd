class_name MapFActionToast
extends PanelContainer

## Presentation-only acknowledgement for completed or rejected Map F actions.
## It owns no match state and never intercepts input.

const SUCCESS_COLOR := Color("f5db28")
const FAILURE_COLOR := Color("a84336")
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")

var _label: Label
var _heading: Label
var _tween: Tween

func _ready() -> void:
	name = "ActionFeedbackToast"
	# Below the top-left controls and left of the right-hand service sheet at
	# both supported viewport sizes, so acknowledgement never blocks a choice.
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	offset_left = Layout.SAFE_MARGIN
	offset_right = Layout.SAFE_MARGIN + 448.0
	offset_top = 540.0
	offset_bottom = 666.0
	custom_minimum_size = Vector2(448, 126)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("232b30f5")
	style.border_color = SUCCESS_COLOR
	style.set_border_width_all(0)
	style.border_width_left = 5
	style.set_corner_radius_all(0)
	style.content_margin_left = Layout.COMPACT_PADDING
	style.content_margin_right = Layout.COMPACT_PADDING
	style.content_margin_top = Layout.COMPACT_PADDING
	style.content_margin_bottom = Layout.COMPACT_PADDING
	add_theme_stylebox_override("panel", style)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", Layout.SMALL_GAP)
	add_child(content)
	_heading = Label.new()
	_heading.name = "ActionFeedbackHeading"
	_heading.add_theme_font_size_override("font_size", 18)
	_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_heading)
	_label = Label.new()
	_label.name = "ActionFeedbackText"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 22)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_label)
	hide()

func show_feedback(message: String, success: bool) -> void:
	if message.is_empty():
		return
	var accent := SUCCESS_COLOR if success else FAILURE_COLOR
	_heading.text = "ACTION / 已完成" if success else "ACTION / 未完成"
	_heading.add_theme_color_override("font_color", accent if success else Color("ff9788"))
	_label.text = message
	_label.add_theme_color_override("font_color", Color("eef2f3"))
	var style := get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		style.border_color = accent
	show()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.12)
	_tween.tween_interval(2.35)
	_tween.tween_property(self, "modulate:a", 0.0, 0.18)
	_tween.tween_callback(hide)
