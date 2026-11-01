extends RefCounted

## Decorative badge; caller supplies the committed result text.
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
class AwardSeal:
	extends Control
	var tint := Color("f5db28")
	func _ready() -> void:
		custom_minimum_size = Vector2(28,28)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
	func _draw() -> void:
		var centre := size * .5
		var points := PackedVector2Array()
		for i in range(10):
			var angle: float = -PI / 2.0 + float(i) * PI / 5.0
			var radius: float = 9.0 if i % 2 == 0 else 4.2
			points.append(centre + Vector2(cos(angle),sin(angle)) * radius)
		draw_colored_polygon(points,tint)
		for side in [-1.0,1.0]:
			for i in range(4):
				var at: Vector2 = centre + Vector2(side * (11.0 - float(i)*.8),7.0-float(i)*4.0)
				draw_line(at,at+Vector2(-side*3.0,-2.5),tint,2.0,true)
static func build(text: String, winner: bool) -> Control:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint: Color = UiTheme.ACCENT if winner else UiTheme.MUTED
	var style := UiTheme.panel(Color("f5edb3") if winner else Color("e8ecec"),tint,8,0)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel",style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",6)
	panel.add_child(row)
	if winner:
		var seal := AwardSeal.new()
		seal.tint = tint
		row.add_child(seal)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size",20)
	label.add_theme_color_override("font_color",UiTheme.INK if winner else UiTheme.MUTED)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	return panel

