class_name MapFBoardView
extends Control

## Runtime-readable Map F board renderer. It derives every location from the
## 54x32 map data and only visualizes temporary graybox state; it is not final
## Endfield art or a substitute for the approved Blender asset pipeline.

const OWNER_COLORS := [Color("f3bd60"), Color("65bfdc"), Color("c394dc"), Color("84c2a6")]
var _cells: Array = []
var _visual_lots: Dictionary = {}
var _properties_by_id: Dictionary = {}
var _functions_by_landing: Dictionary = {}
var _state: Dictionary = {}

func _ready() -> void:
	custom_minimum_size = Vector2(920, 540)
	_load_data()
	queue_redraw()

func set_match_state(value: Dictionary) -> void:
	_state = value.duplicate(true)
	queue_redraw()

func _load_data() -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/map-f-v3.json"))
	if not raw is Dictionary: return
	_cells = Array(Dictionary(raw).get("cells", [])).duplicate(true)
	for property_raw in Array(Dictionary(raw).get("properties", [])):
		var property: Dictionary = Dictionary(property_raw)
		_properties_by_id[str(property.get("property_id", ""))] = property.duplicate(true)
		for visual_cell_id in Array(property.get("visual_lot_cell_ids", [])): _visual_lots[str(visual_cell_id)] = str(property.get("property_id", ""))
	for function_raw in Array(Dictionary(raw).get("functions", [])):
		var function_data: Dictionary = Dictionary(function_raw); _functions_by_landing[str(function_data.get("landing_cell_id", ""))] = function_data

func _draw() -> void:
	if _cells.is_empty(): return
	var board_rect := Rect2(Vector2(10, 10), size - Vector2(20, 20)); var tile: float = min(board_rect.size.x / 54.0, board_rect.size.y / 32.0); var origin: Vector2 = board_rect.position + (board_rect.size - Vector2(54, 32) * tile) * 0.5
	draw_rect(Rect2(origin - Vector2(4, 4), Vector2(54, 32) * tile + Vector2(8, 8)), Color("101a25"), true)
	var properties: Dictionary = Dictionary(_state.get("properties", {}))
	for raw_cell in _cells:
		var cell: Dictionary = Dictionary(raw_cell); var cell_id := str(cell.get("cell_id", "")); var rect := Rect2(origin + Vector2(int(cell.get("col", 0)), int(cell.get("row", 0))) * tile, Vector2(tile, tile))
		if bool(cell.get("walkable", false)):
			draw_rect(rect.grow(-max(1.0, tile * 0.12)), Color("617580"), true)
			if str(cell.get("kind", "")).begins_with("PROPERTY_"): draw_circle(rect.get_center(), max(2.0, tile * 0.12), Color("dce7ea"))
		if _functions_by_landing.has(cell_id):
			var function_data: Dictionary = Dictionary(_functions_by_landing[cell_id]); var function_type := str(function_data.get("type", "")); var marker := "S" if function_type == "START" else ("卡" if function_type == "CARD_SHOP" else ("银" if function_type == "BANK" else ("魔" if function_type == "MAGIC_HOUSE" else "事")))
			draw_circle(rect.get_center(), max(3.0, tile * 0.28), Color("ffd166") if function_type != "RANDOM_EVENT" else Color("e98cff"))
			draw_string(ThemeDB.fallback_font, rect.position + Vector2(tile * 0.20, tile * 0.72), marker, HORIZONTAL_ALIGNMENT_LEFT, -1, max(8, int(tile * 0.55)), Color("14212b"))
	for property_id in _properties_by_id:
		_draw_property_pad(str(property_id), Dictionary(_properties_by_id[property_id]), Dictionary(properties.get(property_id, {})), origin, tile)
	var player_offset := 0
	for player_raw in Array(_state.get("players", [])):
		var player: Dictionary = Dictionary(player_raw); var cell_id := str(player.get("current_cell_id", "")); var cell_rect := _rect_for_cell(cell_id, origin, tile)
		if cell_rect.size.x <= 0: continue
		var color: Color = _owner_color(player_offset, Array(_state.get("players", [])))
		draw_circle(cell_rect.get_center() + Vector2((player_offset % 2 - 0.5) * tile * 0.28, (player_offset / 2 - 0.5) * tile * 0.28), max(3.0, tile * 0.17), Color("3b3b3b") if bool(player.get("bankrupt", false)) else color)
		player_offset += 1

func _draw_property_pad(property_id: String, property: Dictionary, runtime: Dictionary, origin: Vector2, tile: float) -> void:
	var cells: Array = Array(property.get("visual_lot_cell_ids", []))
	if cells.is_empty(): return
	var bounds := Rect2()
	for raw_cell_id in cells:
		var rect := _rect_for_cell(str(raw_cell_id), origin, tile)
		if rect.size.x <= 0.0: return
		bounds = rect if bounds.size == Vector2.ZERO else bounds.merge(rect)
	var owner := int(runtime.get("owner_id", -1))
	var color: Color = _owner_color(owner, Array(_state.get("players", []))) if owner >= 0 else Color("9db0b8")
	var inset: float = maxf(1.0, tile * 0.08)
	var pad := bounds.grow(-inset)
	draw_rect(pad, color.darkened(0.25) if owner >= 0 else color, true)
	draw_rect(pad, color.lightened(0.20), false, max(1.0, tile * 0.08))
	var building: Dictionary = Dictionary(runtime.get("building_state", {}))
	var level := int(building.get("level", 0))
	if level <= 0: return
	var face := str(Dictionary(property.get("presentation", {})).get("entrance_faces", ""))
	var plaque_size := Vector2(max(12.0, minf(pad.size.x * .50, tile * 1.20)), max(12.0, tile * .48))
	var plaque := _road_front_plaque(pad, plaque_size, face)
	draw_rect(plaque, Color("17242b"), true)
	draw_rect(plaque, color.lightened(.28), false, max(1.0, tile*.06))
	draw_string(ThemeDB.fallback_font, plaque.position + Vector2(0.0, plaque.size.y*.76), str(level), HORIZONTAL_ALIGNMENT_CENTER, plaque.size.x, max(9, int(plaque.size.y*.86)), Color("fff8df"))

func _road_front_plaque(pad: Rect2, plaque_size: Vector2, face: String) -> Rect2:
	var center := pad.get_center()
	match face:
		"NORTH": center.y = pad.position.y + plaque_size.y*.64
		"SOUTH": center.y = pad.end.y - plaque_size.y*.64
		"WEST": center.x = pad.position.x + plaque_size.x*.64
		"EAST": center.x = pad.end.x - plaque_size.x*.64
	return Rect2(center - plaque_size*.5, plaque_size)

func _owner_color(owner: int, players: Array) -> Color:
	if owner >= 0 and owner < players.size() and players[owner] is Dictionary:
		return Color.from_string(str(Dictionary(players[owner]).get("seat_color", "")), OWNER_COLORS[owner % OWNER_COLORS.size()])
	return OWNER_COLORS[owner % OWNER_COLORS.size()] if owner >= 0 else Color("9db0b8")

func _rect_for_cell(cell_id: String, origin: Vector2, tile: float) -> Rect2:
	for raw_cell in _cells:
		var cell: Dictionary = Dictionary(raw_cell)
		if str(cell.get("cell_id", "")) == cell_id: return Rect2(origin + Vector2(int(cell["col"]), int(cell["row"])) * tile, Vector2(tile, tile))
	return Rect2()
