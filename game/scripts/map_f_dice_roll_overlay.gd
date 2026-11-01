class_name MapFDiceRollOverlay
extends Control
const UiTheme = preload("res://scripts/map_f_ui_theme.gd")
const DiceStage = preload("res://scripts/map_f_dice_stage.gd")
var face_value := 1
var rolling := false
var _dice_stage: Control

func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -210; offset_top = -170; offset_right = 210; offset_bottom = 170
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dice_stage = DiceStage.new()
	_dice_stage.name = "DicePresentationStage"
	_dice_stage.position = Vector2(8,23)
	_dice_stage.size = Vector2(404,260)
	add_child(_dice_stage)
	hide()

func show_face(value: int, is_rolling: bool) -> void:
	face_value = clampi(value,1,12)
	rolling = is_rolling
	_dice_stage.set_face(face_value,rolling)
	show()
	queue_redraw()

func _draw() -> void:
	var points := PackedVector2Array([Vector2(16,0),Vector2(size.x,0),Vector2(size.x,size.y-16),Vector2(size.x-16,size.y),Vector2(0,size.y),Vector2(0,16)])
	draw_colored_polygon(points,Color("14191cee"))
	draw_polyline(points+PackedVector2Array([points[0]]),Color("74818b"),1.0,true)
	draw_rect(Rect2(18,18,4,18),UiTheme.ACCENT)
	draw_rect(Rect2(18,288,size.x-36,36),UiTheme.ACCENT)
	var font := get_theme_default_font()
	if font == null: return
	draw_string(font,Vector2(32,33),"行动骰子",HORIZONTAL_ALIGNMENT_LEFT,350,20,Color("eef2f3"))
	draw_string(font,Vector2(0,314),"掷骰中…" if rolling else "前进 %d 格" % face_value,HORIZONTAL_ALIGNMENT_CENTER,size.x,24,UiTheme.INK)
