extends Control

## Result-only illustration beneath the existing controls. Design coordinates
## follow MapFDesignFrame; it never receives input or changes match state.
const NAVY := Color("232b30")
const NAVY_DEEP := Color("171b1e")
const GOLD := Color("f5db28")
const CREAM := Color("eef2f3")
const PAPER := Color("171b1e")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw() -> void:
	var width := size.x
	var height := size.y
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_rect(Rect2(0, 0, width, 238), NAVY)
	draw_rect(Rect2(0, 232, width, 6), GOLD)
	draw_rect(Rect2(0, 906, width, maxf(0.0, height - 906)), NAVY_DEEP)
	draw_rect(Rect2(0, 906, width, 4), GOLD.darkened(0.16))
	draw_rect(Rect2(24, 45, 7, 60), GOLD)
	# Quiet engineering registration marks surround the native result content.
	for index in range(12):
		var x: float = width - 390.0 + float(index) * 28.0
		draw_line(Vector2(x, 32), Vector2(x - 92.0, 124), Color(CREAM, 0.08), 1.0)
	draw_line(Vector2(width - 428, 152), Vector2(width - 40, 152), Color(CREAM, 0.20), 1.0)
	for index in range(10):
		var x: float = width - 420.0 + float(index) * 40.0
		draw_line(Vector2(x, 144), Vector2(x, 158), Color(CREAM, 0.20), 1.0)
	for index in range(5):
		draw_rect(Rect2(48 + index * 12, 1032, 6, 6), Color(GOLD, 0.55 if index == 0 else 0.16))
	draw_line(Vector2(120, 1035), Vector2(width - 48, 1035), Color(CREAM, 0.09), 1.0)
