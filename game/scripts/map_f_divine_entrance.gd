extends Control

## Public-result animation only. The Match has already committed the event;
## this node never asks the model to repeat an effect.
const Portraits = preload("res://scripts/map_f_divine_portraits.gd")
const DURATION := 1.65
signal finished
const ACCENTS := {
	"WEALTH": Color("f8c765"), "POVERTY": Color("b5a7d5"),
	"FORTUNE": Color("9edb91"), "DECLINE": Color("8797b5"),
	"ANGEL": Color("f4e7ab"), "DEMON": Color("d598b8"),
	"LAND": Color("b6d798"), "CONFUSION": Color("a9a4e8"),
	"MARTIAL": Color("e9b080"), "FEROCITY": Color("ef9589"),
}

var _age := 0.0
var _accent := Color("f8c765")
var _profile := ""
var _kind := ""
var _duration := DURATION
var _portrait: TextureRect
var _name: Label
var _caption: Label
var _visual: Control

func _ready() -> void:
	name = "DivineEncounterEntrance"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual = Control.new()
	_visual.name = "EncounterFigureStage"
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual.set_anchors_preset(Control.PRESET_CENTER)
	_visual.offset_left = -250; _visual.offset_top = -290
	_visual.offset_right = 250; _visual.offset_bottom = 290
	add_child(_visual)
	_portrait = TextureRect.new()
	_portrait.name = "EncounterPortrait"
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.position = Vector2(60, 15)
	_portrait.size = Vector2(380, 400)
	_portrait.pivot_offset = _portrait.size * .5
	_visual.add_child(_portrait)
	_name = Label.new()
	_name.name = "EncounterName"
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", 42)
	_name.add_theme_color_override("font_color", Color("eef2f3"))
	_name.position = Vector2(0, 430); _name.size = Vector2(500, 60)
	_visual.add_child(_name)
	_caption = Label.new()
	_caption.name = "EncounterCaption"
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 27)
	_caption.add_theme_color_override("font_color", Color("c9d0d4"))
	_caption.position = Vector2(0, 492); _caption.size = Vector2(500, 48)
	_visual.add_child(_caption)
	hide()

func play(profile: String, kind: String, reason := "", source := "") -> void:
	if profile.is_empty(): return
	_kind = kind
	_profile = profile
	_duration = 1.05 if _is_departure() else DURATION
	_portrait.texture = Portraits.standee(profile)
	if _portrait.texture == null: _portrait.texture = Portraits.deity_portrait(profile)
	if _portrait.texture == null: return
	_accent = ACCENTS.get(profile, Color("f8c765"))
	_name.text = "%s · %s" % [Portraits.display_name(profile), Portraits.role(profile)]
	if kind == "RETIRED":
		_caption.text = "旧同行退场" if reason == "REPLACED" else "本次同行结束"
	elif kind == "TRANSFERRED":
		_caption.text = "同行已转移"
	else:
		_caption.text = "来访干员加入同行"
	if not source.is_empty(): _caption.text = source
	_age = 0.0
	_portrait.scale = Vector2.ONE * (1.0 if _is_departure() else .72)
	_portrait.rotation = 0.0
	_portrait.modulate.a = 1.0
	modulate.a = 0.0
	show()
	set_process(true)
	queue_redraw()

func stop() -> void:
	if not visible: return
	hide()
	set_process(false)
	finished.emit()

func _process(delta: float) -> void:
	_age += delta
	var opening := clampf(_age / .22 if _is_departure() else _age / .32, 0.0, 1.0)
	var closing := clampf((_duration - _age) / .26 if _is_departure() else (_duration - _age) / .37, 0.0, 1.0)
	modulate.a = minf(opening, closing)
	if _is_departure():
		var recede := clampf(_age / .90, 0.0, 1.0)
		_portrait.scale = Vector2.ONE * lerpf(1.0, .31, pow(recede, 1.25))
		_portrait.rotation = -.11 * recede
		_portrait.modulate.a = 1.0 - .65 * recede
	else:
		var bloom := 1.0 - pow(1.0 - opening, 3.0)
		_portrait.scale = Vector2.ONE * lerpf(.72, 1.0, bloom)
	queue_redraw()
	if _age >= _duration: stop()

func _is_departure() -> bool:
	return _kind == "RETIRED" or _kind == "TRANSFERRED"


func _draw() -> void:
	if not visible: return
	var center := size * 0.5 - Vector2(0,60)
	var progress := clampf(_age/0.35,0.0,1.0)
	var extent := 210.0+progress*28.0
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.035,0.045,0.055,0.72))
	draw_rect(Rect2(center-Vector2(300,255),Vector2(600,625)),Color("232b30"))
	var yellow := Color("f5db28")
	draw_line(center+Vector2(-300,-255),center+Vector2(300,-255),yellow,3.0)
	draw_line(center+Vector2(-300,370),center+Vector2(300,370),Color("88939a"),1.0)
	for direction in [-1,1]:
		var x: float = center.x + float(direction)*extent
		draw_line(Vector2(x,center.y-220),Vector2(x,center.y+110),Color("88939a"),1.0)
		for mark in range(9):
			var y: float = center.y-204+float(mark)*35.0
			draw_line(Vector2(x,y),Vector2(x-float(direction)*10,y),Color("88939a"),1.0)
	# The visitor identity and portrait remain supplied by the committed event.
	_draw_motif(center+Vector2(0,-232),12.0,0.0,0.9)

func _draw_motif(at: Vector2, radius: float, angle: float, alpha: float) -> void:
	# Small original graphic cues distinguish the adapted gods without using
	# original-game sprites; they are drawn behind the central full-body figure.
	var color := Color(_accent.r, _accent.g, _accent.b, alpha)
	var axis := Vector2(cos(angle), sin(angle))
	var side := Vector2(-axis.y, axis.x)
	match _profile:
		"WEALTH":
			draw_colored_polygon(PackedVector2Array([at-axis*radius, at-side*radius*.75, at+axis*radius, at+side*radius*.75]), color)
			draw_line(at-side*radius*.38, at+side*radius*.38, Color(1, 1, 1, alpha*.72), 2.0, true)
		"POVERTY":
			draw_arc(at, radius*.73, .35+angle, PI+angle, 12, color, 4.0, true)
			draw_arc(at, radius*.73, PI+.35+angle, TAU+angle, 12, color, 4.0, true)
		"FORTUNE":
			draw_colored_polygon(PackedVector2Array([at-axis*radius, at-side*radius*.25, at+axis*radius, at+side*radius*.25]), color)
			draw_colored_polygon(PackedVector2Array([at-side*radius, at-axis*radius*.25, at+side*radius, at+axis*radius*.25]), color)
		"DECLINE":
			draw_colored_polygon(PackedVector2Array([at-axis*radius, at-side*radius*.62+axis*radius*.18, at+axis*radius*.85, at+side*radius*.62+axis*radius*.18]), color)
		"ANGEL":
			for feather in range(-1, 2):
				var start := at+side*float(feather)*radius*.32-axis*radius*.66
				draw_line(start, start+axis*radius*1.26+side*radius*.20, color, 3.0, true)
		"DEMON":
			draw_colored_polygon(PackedVector2Array([at-axis*radius, at+axis*radius*.62-side*radius*.77, at+axis*radius*.62+side*radius*.77]), color)
			draw_circle(at+axis*radius*.15, radius*.17, Color(.40, .03, .08, alpha))
		"LAND":
			draw_line(at-axis*radius*.65, at+axis*radius*.70, color, 3.0, true)
			draw_circle(at+axis*radius*.20+side*radius*.35, radius*.28, color)
			draw_circle(at+axis*radius*.31-side*radius*.35, radius*.28, color)
		"CONFUSION":
			draw_arc(at, radius*.82, angle, angle+PI*1.55, 20, color, 3.0, true)
			draw_arc(at, radius*.40, angle+PI*.45, angle+PI*2.0, 16, color, 3.0, true)
		"MARTIAL":
			draw_line(at-axis*radius*.72-side*radius*.55, at+axis*radius*.72+side*radius*.55, color, 4.0, true)
			draw_line(at-axis*radius*.72+side*radius*.55, at+axis*radius*.72-side*radius*.55, color, 4.0, true)
		"FEROCITY":
			for claw in range(-1, 2):
				var offset := side*float(claw)*radius*.38
				draw_line(at-axis*radius*.70+offset, at+axis*radius*.70+offset+side*radius*.15, color, 3.0, true)
