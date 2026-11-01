class_name MapF3DPreviewPanel
extends Control

## Development view only: project the public property snapshot into the existing
## visual bridge. No match controller, player state or gameplay writes live here.

const BRIDGE_SCENE: PackedScene = preload("res://map_f_visual_bridge.tscn")
const SCOPE := "DEVELOPMENT_3D_PREVIEW_ONLY_NO_GAMEPLAY_MUTATION"

var _viewport: SubViewport
var _bridge: Node3D
var _properties: Dictionary = {}
var _players: Array = []
var _divine_entities: Dictionary = {}
var _has_applied_snapshot := false
var _last_apply_succeeded := false
var _static_hud_hidden := false
var _camera_mode := "OVERVIEW"

func _ready() -> void:
	custom_minimum_size = Vector2(320, 260)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layout := VBoxContainer.new()
	layout.name = "PreviewLayout"
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)
	var header := HBoxContainer.new()
	header.name = "PreviewHeader"
	header.hide()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(header)
	var scope_label := Label.new()
	scope_label.name = "PreviewScopeLabel"
	scope_label.text = "地图 F｜棋盘总览"
	scope_label.add_theme_font_size_override("font_size", 18)
	scope_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scope_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(scope_label)
	for camera_spec in [["总览", "OVERVIEW"], ["西区", "LEFT"], ["中区", "CENTER"], ["东区", "RIGHT"]]:
		var camera_button := Button.new()
		camera_button.text = str(camera_spec[0])
		camera_button.pressed.connect(func(mode = str(camera_spec[1])): set_camera_mode(mode))
		header.add_child(camera_button)
	var container := SubViewportContainer.new()
	container.name = "PreviewContainer"
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(container)
	_viewport = SubViewport.new()
	_viewport.name = "PreviewViewport"
	_viewport.size = Vector2i(1024, 620)
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(_viewport)
	_bridge = BRIDGE_SCENE.instantiate()
	_bridge.name = "MapFVisualBridge"
	_viewport.add_child(_bridge)
	var foundation := _bridge.get_node_or_null("MapFStaticFoundation")
	if foundation != null:
		foundation.set_process_unhandled_input(false)
		var prototype_hud := foundation.get_node_or_null("PrototypeHud") as CanvasLayer
		if prototype_hud != null:
			prototype_hud.hide()
			_static_hud_hidden = not prototype_hud.visible
	set_camera_mode("OVERVIEW")
	_apply_properties()

func set_camera_mode(mode: String) -> bool:
	if mode not in ["OVERVIEW", "LEFT", "CENTER", "RIGHT"] or _bridge == null:
		return false
	if not _bridge.set_camera_mode(mode):
		return false
	_camera_mode = mode
	return true

func set_match_state(value: Dictionary) -> void:
	var raw_properties: Variant = value.get("properties", {})
	var next_properties: Dictionary = raw_properties if raw_properties is Dictionary else {}
	var raw_players: Variant = value.get("players", [])
	var next_players: Array = raw_players.duplicate(true) if raw_players is Array else []
	var cursor := str(value.get("presentation_cell_id", ""))
	var actor_index := int(value.get("current_player_index", -1))
	if not cursor.is_empty() and actor_index >= 0 and actor_index < next_players.size():
		next_players[actor_index]["current_cell_id"] = cursor
	var next_divine: Dictionary = Dictionary(Dictionary(value.get("divine_state", {})).get("entities", {}))
	if _has_applied_snapshot and next_properties == _properties and next_players == _players and next_divine == _divine_entities:
		return
	_properties = next_properties.duplicate(true)
	_players = next_players.duplicate(true)
	_divine_entities = next_divine.duplicate(true)
	if is_node_ready():
		_apply_properties()

func _apply_properties() -> void:
	if _bridge == null:
		return
	_last_apply_succeeded = _bridge.set_property_visuals(_properties) and _bridge.set_player_visuals(_players) and _bridge.set_divine_visuals(_divine_entities)
	_has_applied_snapshot = _last_apply_succeeded

func focus_cell(cell_id: String) -> bool:
	if _bridge == null or not _bridge.focus_cell(cell_id): return false
	_camera_mode = "FOLLOW"
	return true

func set_interaction_focus(enabled: bool) -> void:
	if _bridge != null: _bridge.set_interaction_focus(enabled)

func set_ground_guidance(rows: Array) -> bool:
	return _bridge.set_ground_guidance(rows) if _bridge != null else false

func set_hud_occlusion_rects(rects: Array[Rect2]) -> void:
	if _bridge == null or _viewport == null or size.x <= 0 or size.y <= 0: return
	var local_rects: Array[Rect2] = []
	var scale_factor := Vector2(_viewport.size) / size
	for box in rects:
		local_rects.append(Rect2((box.position-global_position)*scale_factor, box.size*scale_factor))
	_bridge.set_hud_occlusion_rects(local_rects)

func set_active_player(index: int) -> void:
	if _bridge != null: _bridge.set_active_player(index)

func get_property_presentation_metadata(property_id: String) -> Dictionary:
	# Use the exact rendered lot coordinates; the gameplay catalog deliberately
	# contains cell IDs rather than duplicated presentation geometry.
	if _bridge == null or _bridge._base == null: return {}
	return _bridge._base.get_lot_metadata(property_id)

func animate_path(index: int, path: Array[String]) -> void:
	if _bridge != null: await _bridge.animate_path(index, path)

func prepare_divine_movement(receipts: Array) -> void:
	if _bridge != null: _bridge.prepare_divine_movement(receipts)

func play_landing_effect(cell_id: String, tint: Color) -> bool:
	return _bridge.play_landing_effect(cell_id, tint) if _bridge != null else false

func play_property_completion_effect(property_id: String, tint: Color) -> bool:
	return _bridge.play_property_completion_effect(property_id, tint) if _bridge != null else false

func play_wallet_change(index: int, cash_delta: int, deposit_delta: int) -> void:
	if _bridge != null: _bridge.play_wallet_change(index, cash_delta, deposit_delta)

func get_preview_summary() -> Dictionary:
	var bridge_summary: Dictionary = _bridge.get_bridge_summary() if _bridge != null else {}
	return {
		"scope": SCOPE,
		"bridge": bridge_summary,
		"dynamic_count": int(bridge_summary.get("dynamic_count", 0)),
		"mutates_gameplay": false,
		"viewport_available": is_instance_valid(_viewport),
		"static_hud_hidden": _static_hud_hidden,
		"last_apply_succeeded": _last_apply_succeeded,
		"camera_mode": _camera_mode,
	}


