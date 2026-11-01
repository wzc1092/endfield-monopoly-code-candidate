extends Control
## Presentation-only, non-interactive turn notice. Parent supplies all text.

const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const Layout = preload("res://scripts/map_f_ui_layout.gd")
const BANNER_RECT: Rect2 = Rect2(680.0, Layout.SAFE_MARGIN + 128.0 + Layout.GAP, 560.0, 120.0)

# Reuse the design frame's fit behaviour with a transparent overlay canvas.
# Its full-screen backdrop is suppressed; this notice leaves the board visible.
class BannerFrame:
	extends "res://scripts/map_f_design_frame.gd"

	func _ready() -> void:
		super()
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		pass

var _frame: Control
var _panel: Panel
var _border: Panel
var _title: Label
var _subtitle: Label
var _top_rule: ColorRect
var _left_rule: ColorRect
var _ornament: ColorRect
var _tween: Tween
var _presentation_version: int = 0

func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	hide()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_ensure_ui()

func present(title: String, subtitle: String, tint: Color = Color("#f5db28")) -> void:
	_ensure_ui()
	_kill_tween()
	_presentation_version += 1
	var current_version: int = _presentation_version
	_title.text = title
	_subtitle.text = subtitle
	_top_rule.color = tint
	_left_rule.color = tint.darkened(0.12)
	_ornament.color = tint
	var border_style: StyleBoxFlat = UiTheme.panel(Color.TRANSPARENT, tint, 18, 0)
	border_style.set_border_width_all(2)
	border_style.shadow_color = Color.TRANSPARENT
	border_style.shadow_size = 0
	border_style.shadow_offset = Vector2.ZERO
	_border.add_theme_stylebox_override("panel", border_style)
	_panel.modulate.a = 0.0
	show()
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(1.15)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_finish_presentation.bind(current_version))

func hide_banner() -> void:
	_presentation_version += 1
	_kill_tween()
	if is_instance_valid(_panel):
		_panel.modulate.a = 0.0
	hide()

func _finish_presentation(version: int) -> void:
	if version != _presentation_version:
		return
	_tween = null
	if is_instance_valid(_panel):
		_panel.modulate.a = 0.0
	hide()

func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null

func _exit_tree() -> void:
	_presentation_version += 1
	_kill_tween()

func _ignore(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.focus_mode = Control.FOCUS_NONE

func _colour_rect(label: String, rect: Rect2, colour: Color, parent: Control) -> ColorRect:
	var decoration: ColorRect = ColorRect.new()
	decoration.name = label
	decoration.color = colour
	_ignore(decoration)
	parent.add_child(decoration)
	UiTheme.place(decoration, rect)
	return decoration

func _ensure_ui() -> void:
	if is_instance_valid(_panel):
		return
	theme = UiTheme.build()
	_frame = BannerFrame.new()
	_frame.name = "TurnBannerDesignFrame"
	_ignore(_frame)
	add_child(_frame)
	_ignore(_frame)
	_panel = Panel.new()
	_panel.name = "TurnBannerPaperPanel"
	_ignore(_panel)
	_frame.add_child(_panel)
	UiTheme.place(_panel, BANNER_RECT)
	_panel.modulate.a = 0.0
	_panel.add_theme_stylebox_override("panel", UiTheme.panel(Color("232b30f5"),UiTheme.EDGE,0,0))
	_border = Panel.new()
	_border.name = "CopperPerimeter"
	_ignore(_border)
	_panel.add_child(_border)
	UiTheme.place(_border, Rect2(Vector2.ZERO, BANNER_RECT.size))
	_top_rule = _colour_rect("TopCopperRule", Rect2(0.0, 0.0, 560.0, 3.0), Color("f5db28"), _panel)
	_left_rule = _colour_rect("LeftCopperInset", Rect2(0.0, 3.0, 80.0, 117.0), Color("f5db28"), _panel)
	_colour_rect("FineInkRule", Rect2(96.0, 60.0, 448.0, 1.0), Color(0.8,0.85,0.87,0.25), _panel)
	_ornament = _colour_rect("CopperDiamond", Rect2(54.0, 84.0, 10.0, 10.0), Color("f5db28"), _panel)
	var indicator := Label.new()
	indicator.text = "▷"
	indicator.add_theme_font_size_override("font_size", 52)
	indicator.add_theme_color_override("font_color", UiTheme.INK)
	indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	indicator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ignore(indicator)
	_panel.add_child(indicator)
	UiTheme.place(indicator, Rect2(0, 16, 80, 88))
	_ornament.pivot_offset = Vector2(4.5, 4.5)
	_ornament.rotation = 0.0
	_title = Label.new()
	_title.name = "TurnTitle"
	_ignore(_title)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color("eef2f3"))
	_title.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 0)
	_panel.add_child(_title)
	UiTheme.place(_title, Rect2(96.0, Layout.COMPACT_PADDING, 448.0, 36.0))
	_subtitle = Label.new()
	_subtitle.name = "TurnSubtitle"
	_ignore(_subtitle)
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_subtitle.add_theme_font_size_override("font_size", 20)
	_subtitle.add_theme_color_override("font_color", Color("c9d0d4"))
	_panel.add_child(_subtitle)
	UiTheme.place(_subtitle, Rect2(96.0, 68.0, 448.0, 36.0))

