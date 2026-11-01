extends Control

const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
var step: int = 0
var labels := ["准备席位", "用卡与移动", "建设与资金", "保存与结算"]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	if font == null or size.x <= 0.0 or size.y <= 0.0: return
	var span := size.x / 4.0
	var active := clampi(step, 0, 3)
	for index in range(4):
		var x := float(index) * span
		var width := span - (12.0 if index < 3 else 0.0)
		var height := size.y - 10.0
		var selected := index == active
		var shape := PackedVector2Array([Vector2(x + 12, 0), Vector2(x + width, 0), Vector2(x + width, height - 12), Vector2(x + width - 12, height), Vector2(x, height), Vector2(x, 12)])
		draw_colored_polygon(shape, Color("e3e9ea") if selected else Color("2a343b"))
		var outline := shape.duplicate()
		outline.append(shape[0])
		draw_polyline(outline, UiTheme.ACCENT if selected else Color("73848e"), 1.0, true)
		draw_rect(Rect2(x + 12, 12, 58, height - 24), UiTheme.ACCENT if selected else Color("3c4b54"))
		draw_string(font, Vector2(x + 22, height * 0.5 + 11), "%02d" % (index + 1), HORIZONTAL_ALIGNMENT_LEFT, 48, 30, UiTheme.INK if selected else Color("e4edef"))
		draw_string(font, Vector2(x + 88, 25), "当前章节" if selected else "教程章节", HORIZONTAL_ALIGNMENT_LEFT, width - 106, 15, UiTheme.MUTED if selected else Color("a9bbc5"))
		draw_string(font, Vector2(x + 88, 59), str(labels[index]), HORIZONTAL_ALIGNMENT_LEFT, width - 106, 24, UiTheme.INK if selected else Color("e4edef"))
	draw_rect(Rect2(0, size.y - 3, size.x, 3), Color("52626b"))
	draw_rect(Rect2(0, size.y - 3, size.x * float(active + 1) / 4.0, 3), UiTheme.ACCENT)

