class_name MapFUiTheme
extends RefCounted

const Layout = preload("res://scripts/map_f_ui_layout.gd")

## Industrial presentation. Public names and StyleBoxFlat compatibility retained.
const BACKGROUND := Color("171b1e")
const PANEL := Color("e8ecec")
const INK := Color("14191c")
const MUTED := Color("59636a")
const ACCENT := Color("f5db28")
const EDGE := Color("88939a")
const FOCUS := Color("ffe43b")
const SELECTED := Color("f5edb3")
const DANGER := Color("a84336")
const CONTROL_GLYPHS := {
    "down": preload("res://assets/ui/endfield/controls/down.svg"),
    "updown": preload("res://assets/ui/endfield/controls/updown.svg"),
    "right": preload("res://assets/ui/endfield/controls/right.svg"),
    "check": preload("res://assets/ui/endfield/controls/check.svg"),
    "unchecked": preload("res://assets/ui/endfield/controls/unchecked.svg"),
    "radio": preload("res://assets/ui/endfield/controls/radio.svg"),
    "radio_off": preload("res://assets/ui/endfield/controls/radio-off.svg"),
    "close": preload("res://assets/ui/endfield/controls/close.svg"),
    "grip": preload("res://assets/ui/endfield/controls/grip.svg"),
    "empty": preload("res://assets/ui/endfield/controls/empty.svg"),
}

static var _surface_cache: Dictionary = {}

static func panel(fill := PANEL, edge := EDGE, radius := 12, margin := Layout.PANEL_PADDING) -> StyleBoxFlat:
    # radius remains a compatibility argument; industrial panels are square.
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = edge
    style.set_border_width_all(1)
    style.set_corner_radius_all(0)
    style.set_content_margin_all(margin)
    style.border_blend = false
    style.shadow_color = Color.TRANSPARENT
    style.shadow_size = 0
    style.shadow_offset = Vector2.ZERO
    return style

static func build() -> Theme:
    var result := Theme.new()
    result.default_font_size = 24
    for type in ["Label", "RichTextLabel", "Button", "OptionButton", "LineEdit", "PopupMenu", "SpinBox", "ItemList", "CheckBox", "CheckButton", "TabBar", "TabContainer"]:
        result.set_color("font_color", type, INK)
        result.set_color("font_hover_color", type, INK)
        result.set_color("font_pressed_color", type, INK)
        result.set_color("font_focus_color", type, INK)
        result.set_color("font_disabled_color", type, MUTED)
    for type in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
        result.set_stylebox("normal", type, _control_surface(PANEL, EDGE))
        result.set_stylebox("hover", type, _control_surface(Color("f4f6f5"), INK))
        result.set_stylebox("pressed", type, _control_surface(SELECTED, INK, true))
        result.set_stylebox("disabled", type, _control_surface(Color("cdd3d5"), Color("abb4b9")))
        result.set_stylebox("focus", type, _focus_ring(0))
        result.set_color("icon_normal_color", type, INK)
        result.set_color("icon_hover_color", type, INK)
        result.set_color("icon_pressed_color", type, INK)
        result.set_color("icon_disabled_color", type, MUTED)
    result.set_stylebox("normal", "LineEdit", _control_surface(Color("f4f6f5"), EDGE))
    result.set_stylebox("focus", "LineEdit", _focus_ring(0))
    result.set_stylebox("read_only", "LineEdit", _control_surface(Color("d7dddf"), EDGE))
    result.set_color("font_placeholder_color", "LineEdit", MUTED)
    result.set_color("font_uneditable_color", "LineEdit", MUTED)
    result.set_color("selection_color", "LineEdit", SELECTED)
    result.set_color("caret_color", "LineEdit", INK)
    result.set_stylebox("panel", "PopupMenu", _surface(PANEL, EDGE, 0, Layout.COMPACT_PADDING))
    result.set_stylebox("hover", "PopupMenu", _surface(ACCENT, INK, 0, Layout.SMALL_GAP))
    result.set_color("font_separator_color", "PopupMenu", MUTED)
    result.set_color("font_accelerator_color", "PopupMenu", MUTED)
    result.set_stylebox("panel", "PanelContainer", _surface(PANEL, EDGE, 0, Layout.PANEL_PADDING))
    result.set_stylebox("panel", "Panel", _surface(PANEL, EDGE, 0, Layout.PANEL_PADDING))
    result.set_stylebox("panel", "ItemList", _surface(Color("f1f3f3"), EDGE, 0, Layout.SMALL_GAP))
    result.set_stylebox("selected", "ItemList", _surface(SELECTED, INK, 0, Layout.SMALL_GAP))
    result.set_stylebox("selected_focus", "ItemList", _surface(ACCENT, INK, 0, Layout.SMALL_GAP))
    result.set_stylebox("focus", "ItemList", _focus_ring(0))
    result.set_color("font_selected_color", "ItemList", INK)
    result.set_color("font_hovered_color", "ItemList", INK)
    for type in ["HScrollBar", "VScrollBar"]:
        result.set_stylebox("scroll", type, panel(Color("c9d0d3"), Color("c9d0d3"), 0, 0))
        result.set_stylebox("grabber", type, panel(MUTED, MUTED, 0, 0))
        result.set_stylebox("grabber_highlight", type, panel(INK, INK, 0, 0))
        result.set_stylebox("grabber_pressed", type, panel(ACCENT, INK, 0, 0))
    result.set_stylebox("focus", "ScrollContainer", _focus_ring(0))
    result.set_stylebox("tab_unselected", "TabBar", panel(Color("cdd4d6"), EDGE, 0, Layout.COMPACT_PADDING))
    result.set_stylebox("tab_selected", "TabBar", panel(ACCENT, INK, 0, Layout.COMPACT_PADDING))
    result.set_stylebox("tab_hovered", "TabBar", panel(SELECTED, INK, 0, Layout.COMPACT_PADDING))
    result.set_stylebox("tab_disabled", "TabBar", panel(Color("cdd3d5"), Color("abb4b9"), 0, Layout.COMPACT_PADDING))
    result.set_stylebox("tab_focus", "TabBar", _focus_ring(0))
    result.set_stylebox("panel", "TabContainer", panel(PANEL, EDGE, 0, Layout.COMPACT_PADDING))
    var window := _surface(PANEL, EDGE, 0, Layout.PANEL_PADDING)
    window.expand_margin_top = 40
    window.content_margin_top = 40
    result.set_stylebox("embedded_border", "Window", window)
    result.set_stylebox("embedded_unfocused_border", "Window", window)
    result.set_color("title_color", "Window", INK)
    result.set_color("title_outline_modulate", "Window", Color.TRANSPARENT)
    result.set_stylebox("panel", "AcceptDialog", _surface(PANEL, EDGE, 0, Layout.PANEL_PADDING))
    result.set_stylebox("panel", "PopupPanel", panel(PANEL, INK, 0, Layout.COMPACT_PADDING))
    result.set_stylebox("panel", "TooltipPanel", panel(Color("232b30"), EDGE, 0, Layout.COMPACT_PADDING))
    result.set_color("font_color", "TooltipLabel", Color("eef2f3"))
    result.set_font_size("font_size", "TooltipLabel", 20)
    result.set_constant("outline_size", "TooltipLabel", 0)
    for type in ["HSeparator", "VSeparator"]:
        result.set_stylebox("separator", type, panel(EDGE, EDGE, 0, 0))
        result.set_constant("separation", type, 1)
    result.set_constant("v_separation", "ItemList", Layout.GAP)
    result.set_constant("h_separation", "ItemList", Layout.GAP)
    result.set_icon("arrow", "OptionButton", CONTROL_GLYPHS.down)
    result.set_constant("arrow_margin", "OptionButton", Layout.GAP)
    result.set_constant("modulate_arrow", "OptionButton", 0)
    result.set_icon("updown", "SpinBox", CONTROL_GLYPHS.updown)
    result.set_icon("clear", "LineEdit", CONTROL_GLYPHS.close)
    for type in ["CheckBox", "PopupMenu"]:
        result.set_icon("checked", type, CONTROL_GLYPHS.check)
        result.set_icon("unchecked", type, CONTROL_GLYPHS.unchecked)
        result.set_icon("radio_checked", type, CONTROL_GLYPHS.radio)
        result.set_icon("radio_unchecked", type, CONTROL_GLYPHS.radio_off)
        result.set_icon("checked_disabled", type, CONTROL_GLYPHS.check)
        result.set_icon("unchecked_disabled", type, CONTROL_GLYPHS.unchecked)
    result.set_icon("submenu", "PopupMenu", CONTROL_GLYPHS.right)
    result.set_icon("submenu_mirrored", "PopupMenu", CONTROL_GLYPHS.right)
    result.set_color("font_hover_color", "PopupMenu", INK)
    result.set_color("font_disabled_color", "PopupMenu", MUTED)
    result.set_font_size("font_size", "PopupMenu", 24)
    result.set_constant("v_separation", "PopupMenu", Layout.GAP)
    result.set_constant("h_separation", "PopupMenu", Layout.GAP)
    for type in ["HScrollBar", "VScrollBar"]:
        for icon in ["increment", "decrement", "increment_highlight", "decrement_highlight", "increment_pressed", "decrement_pressed"]:
            result.set_icon(icon, type, CONTROL_GLYPHS.empty)
    result.set_stylebox("normal", "RichTextLabel", panel(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0))
    result.set_stylebox("focus", "RichTextLabel", _focus_ring(0))
    result.set_color("default_color", "RichTextLabel", INK)
    result.set_color("selection_color", "RichTextLabel", SELECTED)
    result.set_color("table_border", "RichTextLabel", EDGE)
    result.set_constant("line_separation", "RichTextLabel", 5)
    result.set_stylebox("background", "ProgressBar", panel(Color("cbd2d5"), EDGE, 0, 0))
    result.set_stylebox("fill", "ProgressBar", panel(ACCENT, INK, 0, 0))
    for type in ["HSlider", "VSlider"]:
        result.set_stylebox("slider", type, panel(Color("cbd2d5"), EDGE, 0, 2))
        result.set_stylebox("grabber_area", type, panel(ACCENT, INK, 0, 2))
        result.set_stylebox("grabber_area_highlight", type, panel(ACCENT, INK, 0, 2))
        for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
            result.set_icon(icon, type, CONTROL_GLYPHS.grip)
    result.set_icon("close", "Window", CONTROL_GLYPHS.close)
    result.set_icon("close_pressed", "Window", CONTROL_GLYPHS.close)
    return result

static func button(target: Button, primary := false, selected := false, font_size := 24) -> void:
    if target.has_method("set_emphasis"):
        target.call("set_emphasis", primary, selected, font_size)
        return
    target.add_theme_font_size_override("font_size", font_size)
    for state in ["normal", "hover", "pressed"]:
        var fill: Color = ACCENT if primary else SELECTED if selected else PANEL
        var edge: Color = INK if primary or selected else EDGE
        if state == "hover":
            fill = Color("ffeb55") if primary else SELECTED if selected else Color("f4f6f5")
            edge = INK
        if state == "pressed":
            fill = Color("dfc725") if primary else Color("e5dfa9") if selected else Color("d2d9dc")
            edge = INK
        target.add_theme_stylebox_override(state, _control_surface(fill, edge))
    target.add_theme_stylebox_override("disabled", _control_surface(Color("cdd3d5"), Color("abb4b9")))
    target.add_theme_stylebox_override("focus", _focus_ring(0))
    for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
        target.add_theme_color_override(key, INK)
    target.add_theme_color_override("font_disabled_color", MUTED)
    target.add_theme_color_override("icon_disabled_color", MUTED)

static func place(target: Control, rect: Rect2) -> void:
    target.set_anchors_preset(Control.PRESET_TOP_LEFT)
    target.position = rect.position
    target.size = rect.size

static func _focus_ring(radius: int) -> StyleBoxFlat:
    var ring := panel(Color.TRANSPARENT, FOCUS, radius, 0)
    ring.set_border_width_all(3)
    ring.set_expand_margin_all(4)
    return ring

static func _control_surface(fill: Color, edge: Color, pressed := false) -> StyleBoxFlat:
    var style := _surface(fill, edge, 0, Layout.COMPACT_PADDING, pressed)
    style.content_margin_top = Layout.SMALL_GAP
    style.content_margin_bottom = Layout.SMALL_GAP
    return style

static func _surface(fill: Color, edge: Color, radius: int, margin: int, pressed := false) -> StyleBoxFlat:
    return panel(fill.darkened(0.02) if pressed else fill, edge, radius, margin)

static func amount(value: int) -> String:
    var digits := str(absi(value))
    var groups: Array[String] = []
    while digits.length() > 3:
        groups.push_front(digits.right(3))
        digits = digits.left(digits.length() - 3)
    groups.push_front(digits)
    return ("−" if value < 0 else "") + ",".join(groups)

static func _make_surface_texture(fill: Color, edge: Color, radius: int, pressed: bool) -> Texture2D:
    # Legacy callable: square solid surface, thin line, no texture or soft shadow.
    var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
    image.fill(fill.darkened(0.02) if pressed else fill)
    for index in range(64):
        image.set_pixel(index, 0, edge)
        image.set_pixel(index, 63, edge)
        image.set_pixel(0, index, edge)
        image.set_pixel(63, index, edge)
    return ImageTexture.create_from_image(image)

static func _rounded_distance(point: Vector2, half: Vector2, radius: float) -> float:
    var q := point.abs() - half + Vector2.ONE * radius
    return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - radius

