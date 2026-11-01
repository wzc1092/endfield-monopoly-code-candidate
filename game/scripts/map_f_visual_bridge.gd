class_name MapFVisualBridge
extends Node3D

var _camera_tracks_actor := false
var _camera_view_revision: int = 0
var _camera_motion_tween: Tween

## Development-only 3D visual bridge.  It reads a copied runtime property
## snapshot and displays existing candidate GLBs without changing map data,
## turn state, economy, AI or save data.

const BASE_SCENE: PackedScene = preload("res://map_f_visual.tscn")
const RuntimeCharacterLod = preload("res://scripts/map_f_runtime_character_lod.gd")
const FootprintFit = preload("res://scripts/model_footprint_fit.gd")
const PropertyMarkers = preload("res://scripts/map_f_property_markers.gd")
const BuildingFinish = preload("res://scripts/map_f_building_finish.gd")

const SCOPE := "DEVELOPMENT_VISUAL_BRIDGE_ONLY_NO_GAMEPLAY_MUTATION"
const LARGE_TYPES := ["ENERGY_CENTER","RESEARCH_INSTITUTE","COMMERCIAL_CENTER","PARK"]
## Shared visual pace: 0.42 seconds per cell at the default 1.5 setting.
const WALK_CELL_SECONDS := 0.63
const SHARED_LARGE_SPECIAL_SPECS := {
	"ENERGY_CENTER": {
		1: {"lod0_asset": "res://assets/buildings/visual_r6/energy-L1-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/energy-L1-lod1.glb"},
		2: {"lod0_asset": "res://assets/buildings/visual_r6/energy-L2-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/energy-L2-lod1.glb"},
		3: {"lod0_asset": "res://assets/buildings/visual_r6/energy-L3-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/energy-L3-lod1.glb"},
		4: {"lod0_asset": "res://assets/buildings/visual_r6/energy-L4-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/energy-L4-lod1.glb"},
		5: {"lod0_asset": "res://assets/buildings/visual_r6/energy-L5-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/energy-L5-lod1.glb"},
	},
	"RESEARCH_INSTITUTE": {
		1: {"lod0_asset": "res://assets/buildings/visual_r6/research-L1-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/research-L1-lod1.glb"},
		2: {"lod0_asset": "res://assets/buildings/visual_r6/research-L2-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/research-L2-lod1.glb"},
		3: {"lod0_asset": "res://assets/buildings/visual_r6/research-L3-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/research-L3-lod1.glb"},
		4: {"lod0_asset": "res://assets/buildings/visual_r6/research-L4-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/research-L4-lod1.glb"},
		5: {"lod0_asset": "res://assets/buildings/visual_r6/research-L5-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/research-L5-lod1.glb"},
	},
	"COMMERCIAL_CENTER": {
		1: {"lod0_asset": "res://assets/buildings/visual_r6/commerce-L1-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/commerce-L1-lod1.glb"},
		2: {"lod0_asset": "res://assets/buildings/visual_r6/commerce-L2-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/commerce-L2-lod1.glb"},
		3: {"lod0_asset": "res://assets/buildings/visual_r6/commerce-L3-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/commerce-L3-lod1.glb"},
		4: {"lod0_asset": "res://assets/buildings/visual_r6/commerce-L4-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/commerce-L4-lod1.glb"},
		5: {"lod0_asset": "res://assets/buildings/visual_r6/commerce-L5-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/commerce-L5-lod1.glb"},
	},
	"PARK": {
		1: {"lod0_asset": "res://assets/buildings/visual_r6/park-L1-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/park-L1-lod1.glb"},
		2: {"lod0_asset": "res://assets/buildings/visual_r6/park-L2-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/park-L2-lod1.glb"},
		3: {"lod0_asset": "res://assets/buildings/visual_r6/park-L3-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/park-L3-lod1.glb"},
		4: {"lod0_asset": "res://assets/buildings/visual_r6/park-L4-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/park-L4-lod1.glb"},
		5: {"lod0_asset": "res://assets/buildings/visual_r6/park-L5-lod0.glb", "lod1_asset": "res://assets/buildings/visual_r6/park-L5-lod1.glb"},
	},
}
const PLAYER_SPECS := {
	"陈千语": {"kind": "KITCHEN_LOCAL_DERIVATIVE_RUNTIME_LOD_CHEN_QIANYU"},
	"佩丽卡": {"kind": "KITCHEN_LOCAL_DERIVATIVE_RUNTIME_LOD_PERLICA"},
	# Horns occupy a large part of the imported bounds. A slightly taller pawn
	# gives the face and torso comparable screen presence without stretching axes.
	"提弗洛斯": {"kind": "REFERENCE_DERIVED_RUNTIME_LOD_TYPHOEUS_CANDIDATE", "pawn_height": 1.72},
	"管理员": {"kind": "USER_SUPPLIED_LOCAL_ONLY_RUNTIME_LOD_FEMALE_PENGUIN_ADMIN"},
}
const STANDARD_OUTPOST_SPECS := {
	"四号谷地": {
		1: {"lod0_asset":"res://assets/buildings/visual_r6/valley-L1-lod0.glb", "lod1_asset":"res://assets/buildings/visual_r6/valley-L1-lod1.glb"},
		2: {"lod0_asset":"res://assets/buildings/visual_r6/valley-L2-lod0.glb", "lod1_asset":"res://assets/buildings/visual_r6/valley-L2-lod1.glb"},
		3: {"lod0_asset":"res://assets/buildings/visual_r6/valley-L3-lod0.glb", "lod1_asset":"res://assets/buildings/visual_r6/valley-L3-lod1.glb"},
	},
	"武陵": {
		1: {"lod0_asset":"res://assets/buildings/visual_r6/wuling-L1-lod0.glb", "lod1_asset":"res://assets/buildings/visual_r6/wuling-L1-lod1.glb"},
		2: {"lod0_asset":"res://assets/buildings/visual_r6/wuling-L2-lod0.glb", "lod1_asset":"res://assets/buildings/visual_r6/wuling-L2-lod1.glb"},
		3: {"lod0_asset":"res://assets/buildings/visual_r6/wuling-L3-lod0.glb", "lod1_asset":"res://assets/buildings/visual_r6/wuling-L3-lod1.glb"},
	},
}

var _base: Node3D
var _dynamic_root: Node3D
var _visual_cache_stats:Dictionary={}
var _records: Array[Dictionary] = []
# Explicit candidate presentation only. Catalog zones/save identities remain intact.
var candidate_region_presentation := false
var _player_root: Node3D
var _divine_movement_receipts: Array = []
var _player_records: Array[Dictionary] = []
var _active_player_index := 0
var _crowd_active_overlay: ShaderMaterial
var _focus_marker: Node3D
var _shown_properties: Dictionary = {}
var _property_snapshot_ready := false
var _shown_player_key: Array = []
var _player_headings: Dictionary = {}
var _owner_colors: Dictionary = {}
var _property_markers: Control
var _property_landings: Dictionary = {}
var _large_building_lod := "lod0"
var _ground_guidance: Node3D
var _divine_presence: Node3D

func _ready() -> void:
	_base = BASE_SCENE.instantiate()
	_base.name = "MapFStaticFoundation"
	add_child(_base)
	if not bool(ProjectSettings.get_setting("production/use_legacy_scenery", false)):
		preload("res://scripts/map_f_dualcity_production.gd").install(self)
	_ground_guidance = preload("res://scripts/map_f_ground_guidance.gd").new()
	_ground_guidance.name = "RoadGroundGuidance"
	_ground_guidance.base = _base
	add_child(_ground_guidance)
	# Source-display samples belong in the separate art review, not on the
	# playable board perimeter. Current scenery uses the checked open terrain.
	var reference_assets := _base.get_node_or_null("ReferenceDrivenAssets")
	if reference_assets != null: reference_assets.hide()
	var scenic_background := _base.get_node_or_null("ScenicBackground")
	if scenic_background != null: scenic_background.hide()
	_dynamic_root = Node3D.new()
	_dynamic_root.name = "DynamicLargeBuildingCandidates"
	_dynamic_root.set_meta("scope", SCOPE)
	add_child(_dynamic_root)
	_player_root = Node3D.new()
	_player_root.name = "DevelopmentPlayerMarkers"
	_player_root.set_meta("scope", SCOPE)
	add_child(_player_root)
	_divine_presence = preload("res://scripts/map_f_divine_presence.gd").new()
	_divine_presence.name = "NamedDivinePresence"
	_divine_presence.base = _base; _divine_presence.players = _player_root
	add_child(_divine_presence)
	_focus_marker = Node3D.new()
	_focus_marker.name = "ActivePlayerIndicator"
	_focus_marker.hide()
	add_child(_focus_marker)
	var pointer := Label3D.new()
	pointer.name = "ActivePlayerLabel"
	pointer.text = "▼"
	pointer.font_size = 54
	pointer.pixel_size = 0.014
	pointer.modulate = Color("ffe593")
	pointer.outline_size = 10
	pointer.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pointer.no_depth_test = true
	_focus_marker.add_child(pointer)
	_divine_presence.focus_marker = _focus_marker
	var marker_layer := CanvasLayer.new()
	marker_layer.name = "PropertyMarkerLayer"
	add_child(marker_layer)
	_property_markers = PropertyMarkers.new()
	_property_markers.name = "PropertyMarkers"
	marker_layer.add_child(_property_markers)
	_property_markers.camera = _base.get_node("MapCamera")
	_property_markers.divine_presence = _divine_presence
	_property_markers.actors = _player_root
	for property in _base._layout.get("properties", []):
		_property_landings[str(property.get("property_id", ""))] = Array(property.get("landing_cell_ids", [])).duplicate()
	var service_rows: Array[Dictionary] = []
	for marker in _base.get_node("Functions").get_children():
		var caption := marker.get_node_or_null("GroundFunctionCaption") as Label3D
		if caption != null: caption.hide()
		service_rows.append({"function_id":str(marker.get_meta("function_id", "")),
			"landing_cell_id":str(marker.get_meta("landing_cell_id", "")),
			"function_type":str(marker.get_meta("function_type", "")),
			"anchor":marker.global_position + Vector3(0.0, 0.118, 0.0)})
	_property_markers.functions = service_rows

func set_divine_visuals(entities: Dictionary) -> bool:
	if _divine_presence == null: return false
	_divine_presence.set_entities(entities)
	return true

func set_property_visuals(runtime_properties: Dictionary) -> bool:
	if _base == null or _dynamic_root == null: return false
	if _property_snapshot_ready and _shown_properties == runtime_properties: return true
	_base.update_lot_states(runtime_properties)
	var next:Dictionary={}
	for raw_id in runtime_properties:
		var property_id:=str(raw_id)
		var state:Variant=runtime_properties[raw_id]
		if not state is Dictionary:continue
		var building:Dictionary=Dictionary(Dictionary(state).get("building_state",{}))
		var type:=str(building.get("type",""));var level:=int(building.get("level",0))
		var lot:Dictionary=_base.get_lot_metadata(property_id)
		var large:bool=str(lot.get("size",""))=="LARGE_TWO_TILE" and level>0 and type in LARGE_TYPES
		var standard:bool=str(lot.get("size",""))=="STANDARD" and str(building.get("kind",""))=="STANDARD_OUTPOST"
		if large or standard:next[property_id]={"key":[type,str(building.get("kind","")),level,_large_building_lod],"large":large,"type":type,"level":level,"lot":lot}
	var retained:Dictionary={};var created:=0;var removed:=0
	for child in _dynamic_root.get_children():
		var property_id:=str(child.get_meta("property_id",""))
		if next.has(property_id) and child.get_meta("visual_cache_key",[])==next[property_id].key and not child.is_queued_for_deletion():retained[property_id]=child
		else:_dynamic_root.remove_child(child);child.queue_free();removed+=1
	_records.assign(_records.filter(func(record):return retained.has(str(record.property_id))))
	for property_id in next:
		if retained.has(property_id):continue
		var spec:Dictionary=next[property_id]
		var ok:bool=_add_candidate(property_id,spec.type,spec.lot,spec.level) if spec.large else _add_standard_outpost(property_id,spec.lot,spec.level)
		if not ok:
			push_error(("LARGE_VISUAL_FAILED " if spec.large else "STANDARD_VISUAL_FAILED ")+property_id)
			return false
		var found:=false
		for child in _dynamic_root.get_children():
			if str(child.get_meta("property_id",""))==property_id and not child.is_queued_for_deletion():child.set_meta("visual_cache_key",spec.key);found=true;break
		if not found:push_error("VISUAL_CACHE_HOLDER_MISSING "+property_id);return false
		created+=1
	# Preserve the original record and marker ordering, independent of reuse.
	var by_id:Dictionary={}
	for record in _records:by_id[str(record.property_id)]=record
	_records.clear()
	for raw_id in runtime_properties:
		if by_id.has(str(raw_id)):_records.append(by_id[str(raw_id)])
	_visual_cache_stats={"retained":retained.size(),"created":created,"removed":removed,"records":_records.size()}
	_shown_properties=runtime_properties.duplicate(true)
	_property_snapshot_ready=true
	_refresh_property_markers(runtime_properties)
	return true

func _refresh_property_markers_uncached(properties: Dictionary) -> void:
	var marker_rows: Array[Dictionary] = []
	var empty_rows: Array[Dictionary] = []
	for record in _records:
		var property_id := str(record.property_id)
		var state: Dictionary = properties.get(property_id, {})
		var lot: Dictionary = _base.get_lot_metadata(property_id)
		var center: Array = Array(lot.get("center", []))
		var footprint: Array = Array(lot.get("footprint_size", []))
		var face := str(lot.get("entrance_faces", ""))
		var front := _road_facing_vector(face)
		var edge := (float(footprint[0]) if absf(front.x) > 0.0 else float(footprint[1])) * .40 if footprint.size() == 2 else 0.0
		var anchor := Vector3(float(center[0]), .18, float(center[2])) + front * edge if center.size() == 3 else Vector3.ZERO
		marker_rows.append({"property_id":property_id, "owner":int(state.get("owner_id", -1)),
			"building_type":str(record.get("building_type", "")),
			"level":int(record.level), "owner_color":str(_owner_colors.get(int(state.get("owner_id", -1)), "")),
			"landing_cell_ids":Array(_property_landings.get(property_id, [])), "anchor":anchor})
	# The standalone map review may still use its own labels; the playable
	# bridge replaces them with bounded screen-space pills to avoid overlap.
	for lot in _base.get_node("Lots").get_children():
		var old_label := lot.get_node_or_null("OwnerLevel") as Label3D
		if old_label != null: old_label.hide()
		var old_sign := lot.get_node_or_null("AvailableLotSign") as Node3D
		if old_sign != null: old_sign.hide()
	for raw_id in properties:
		var property_id := str(raw_id)
		var state: Dictionary = properties[raw_id]
		if int(Dictionary(state.get("building_state", {})).get("level", 0)) > 0: continue
		var lot: Dictionary = _base.get_lot_metadata(property_id)
		var center: Array = Array(lot.get("center", []))
		if center.size() != 3: continue
		var owner := int(state.get("owner_id", -1))
		empty_rows.append({"property_id":property_id, "owner":owner,
			"owner_color":str(_owner_colors.get(owner, "")),
			"landing_cell_ids":Array(_property_landings.get(property_id, [])),
			"anchor":Vector3(float(center[0]), .18, float(center[2]))})
	_property_markers.items = marker_rows
	_property_markers.empty_items = empty_rows
	_property_markers.refresh_layout()

func set_hud_occlusion_rects(rects: Array[Rect2]) -> void:
	if _property_markers == null: return
	_property_markers.obstacles = rects.duplicate()
	_divine_presence.hud_obstacles = rects.duplicate()
	_property_markers.refresh_layout()

func set_large_building_visuals(runtime_properties: Dictionary) -> bool:
	return set_property_visuals(runtime_properties)

func set_player_visuals(runtime_players: Array) -> bool:
	if _base == null or _player_root == null:
		return false
	var player_key: Array = []
	var next_owner_colors: Dictionary = {}
	for index in range(runtime_players.size()):
		var value: Variant = runtime_players[index]
		if value is Dictionary:
			player_key.append([str(value.get("player_id", "")), str(value.get("previous_cell_id", "")), str(value.get("current_cell_id", "")), bool(value.get("bankrupt", false)), str(value.get("seat_color", ""))])
			next_owner_colors[index] = Color.from_string(str(value.get("seat_color", "")), [Color("f3bd60"), Color("65bfdc"), Color("c394dc"), Color("84c2a6")][index % 4]).to_html(false)
	_owner_colors = next_owner_colors
	_base.set_owner_colors(_owner_colors)
	if _property_snapshot_ready:
		_refresh_property_markers(_shown_properties)
	if player_key == _shown_player_key and not _player_records.is_empty(): return true
	for child in _player_root.get_children():
		# Release the stable name now; queue_free alone keeps it reserved until
		# frame end and silently renames the replacement used by animate_path.
		_player_root.remove_child(child)
		child.queue_free()
	_player_records.clear()
	# Several players start on the same road cell.  Gameplay keeps that exact
	# cell ID; this local presentation offset merely prevents their meshes from
	# hiding one another in the 3D preview.
	var cell_totals: Dictionary = {}
	for raw_player in runtime_players:
		if not raw_player is Dictionary:
			continue
		if bool(Dictionary(raw_player).get("bankrupt", false)):
			continue
		var counted_cell := str(Dictionary(raw_player).get("current_cell_id", ""))
		if not counted_cell.is_empty():
			cell_totals[counted_cell] = int(cell_totals.get(counted_cell, 0)) + 1
	var cell_slots: Dictionary = {}
	for index in range(runtime_players.size()):
		var raw_player: Variant = runtime_players[index]
		if not raw_player is Dictionary:
			continue
		var player: Dictionary = raw_player
		var player_id := str(player.get("player_id", ""))
		var previous_cell_id := str(player.get("previous_cell_id", ""))
		var cell_id := str(player.get("current_cell_id", ""))
		var road_position: Vector3 = _base.get_world_position_for_cell_id(cell_id)
		if cell_id.is_empty():
			continue
		var slot := int(cell_slots.get(cell_id, 0))
		var visible_player := not bool(player.get("bankrupt", false))
		if visible_player:
			cell_slots[cell_id] = slot + 1
		var display_offset := _player_stack_offset(slot, int(cell_totals.get(cell_id, 1))) if visible_player else Vector3.ZERO
		if not _add_player_visual(index, player_id, previous_cell_id, cell_id, road_position, display_offset, Color.from_string(str(player.get("seat_color", "")), Color("f3bd60"))):
			return false
		var created := _player_root.get_children().back() as Node3D
		created.visible = visible_player
	_shown_player_key = player_key
	set_active_player(_active_player_index)
	return true

func set_active_player(index: int) -> void:
	_active_player_index = index
	_update_crowded_player_emphasis()
	if _focus_marker == null: return
	_focus_marker.visible = index >= 0 and index < _player_records.size()
	if not _focus_marker.visible: return
	var record: Dictionary = _player_records[index]
	var offset: Array = record.get("display_offset", [0.0, 0.0, 0.0])
	_focus_marker.position = _base.get_world_position_for_cell_id(str(record.cell_id)) + Vector3(float(offset[0]), 1.65, float(offset[2]))

func play_property_completion_effect(property_id: String, tint: Color) -> bool:
	if _base == null: return false
	var lot: Dictionary = _base.get_lot_metadata(property_id)
	var center: Array = Array(lot.get("center", []))
	if center.size() != 3: return false
	var at := Vector3(float(center[0]), 0.04, float(center[2]))
	return preload("res://scripts/map_f_construction_effects.gd").play(self, at, tint) != null

func play_wallet_change(index: int, cash_delta: int, deposit_delta: int) -> void:
	if _player_root == null or index < 0 or index >= _player_records.size(): return
	var record: Dictionary = _player_records[index]
	var holder := _player_root.get_node_or_null("PlayerMarker_%d_%s" % [index, str(record.player_id)]) as Node3D
	if holder == null: return
	preload("res://scripts/map_f_world_effects.gd").wallet_change(self, holder.global_position, cash_delta, deposit_delta)

func play_landing_effect(cell_id: String, tint: Color) -> bool:
	if _base == null or not _base._cells_by_id.has(cell_id): return false
	var pulse := preload("res://scripts/map_f_landing_pulse.gd").new()
	pulse.name = "LandingPulse"
	add_child(pulse)
	pulse.position = _base.get_world_position_for_cell_id(cell_id) + Vector3(0, 0.18, 0)
	pulse.start(tint, 1.15)
	return true

func animate_path(index: int, path: Array[String]) -> void:
	if path.size() < 2 or index < 0 or index >= _player_records.size(): return
	var record: Dictionary = _player_records[index]
	var holder := _player_root.get_node_or_null("PlayerMarker_%d_%s" % [index, str(record.player_id)]) as Node3D
	if holder == null: return
	var renderer: Variant = holder.get_node_or_null("RuntimeCharacterLOD")
	# Movement is presentation only. All characters share board pace; their
	# reconstructed jog clips match that pace through measured cycle distance.
	var cell_seconds: float = renderer.get_walk_cell_seconds(WALK_CELL_SECONDS) if renderer != null else WALK_CELL_SECONDS
	cell_seconds /= clampf(float(ProjectSettings.get_setting("production/animation_speed", 1.5)), 1.0, 2.0)
	await _prepare_path_spacing(index,path)
	# Motion gives the actor its own visual cue; restore the other pawns until
	# the confirmed landing cell has its next resting arrangement.
	_set_crowded_player_emphasis(false)
	var origin: Vector3 = _base.get_world_position_for_cell_id(path[0])
	var offset: Vector3 = holder.position - origin
	var focus_offset: Vector3 = _focus_marker.position - origin
	var camera := _base.get_node("MapCamera") as Camera3D
	var camera_offset := camera.position - origin
	var camera_revision: int = _camera_view_revision
	for step in range(1, path.size()):
		var point: Vector3 = _base.get_world_position_for_cell_id(path[step])
		MapFAudio.set_music("wuling" if point.x < 0.0 else "valley")
		var direction := _road_heading(path[step - 1], path[step])
		if renderer != null and direction != Vector3.ZERO:
			# Pivot at the confirmed road centre, then walk along the next edge.
			# Rotating while translating cuts corners and leaves the feet sideways.
			var turn := _turn_renderer_to_heading(renderer, direction)
			if turn != null: await turn.finished
			if step == 1 or turn != null: renderer.set_motion("walk", renderer.get_walk_cycle_seconds(cell_seconds))
			_remember_player_heading(str(record.player_id), direction)
		var tween := create_tween()
		tween.tween_property(holder, "position", point + offset, cell_seconds).set_trans(Tween.TRANS_LINEAR)
		tween.parallel().tween_property(_focus_marker, "position", point + focus_offset, cell_seconds)
		if _camera_tracks_actor:
			if camera_revision != _camera_view_revision:
				camera_offset = Vector3(8.0,13.0,12.0)
				camera_revision = _camera_view_revision
			_move_follow_camera(point + camera_offset, cell_seconds, Tween.TRANS_LINEAR, Tween.EASE_IN_OUT)
		await tween.finished
		_set_marker_focus(path[step])
		_divine_presence.present_confirmed_step(index, path[step], _divine_movement_receipts)
	if renderer != null:
		renderer.set_motion("idle")
		var final_heading := _road_heading(path[-2], path[-1])
		if final_heading != Vector3.ZERO:
			_apply_renderer_heading(renderer, final_heading)
			_remember_player_heading(str(record.player_id), final_heading)
			record["heading_direction"] = [final_heading.x, final_heading.y, final_heading.z]
			record["heading_yaw"] = _heading_yaw(final_heading)
			_player_records[index] = record
	record["cell_id"] = path[-1]
	holder.set_meta("cell_id",path[-1])
	_player_records[index] = record
	# Animation changed the displayed cell. A repeated caller snapshot must
	# still rebuild its requested position rather than hit the old input key.
	_shown_player_key = []
	await _restore_resting_spacing(index)
	_update_crowded_player_emphasis()
	play_landing_effect(path[-1], Color("ffdc83"))
	_divine_movement_receipts.clear()

func prepare_divine_movement(receipts: Array) -> void:
	_divine_movement_receipts = receipts.duplicate(true)

func _prepare_path_spacing(index: int, path: Array[String]) -> void:
	var camera := _base.get_node("MapCamera") as Camera3D
	var moving_spec: Dictionary = PLAYER_SPECS.get(str(_player_records[index].player_id),{})
	var moving_head := float(moving_spec.get("pawn_height",1.32))*.78
	var points: Array[Vector2] = []
	for cell_id in path:
		var world: Vector3 = _base.get_world_position_for_cell_id(cell_id)
		points.append(Vector2(world.x,world.z))
	var others: Array[Dictionary] = []
	for other_index in range(_player_records.size()):
		if other_index == index: continue
		var holder := _player_holder(other_index)
		if holder==null or not holder.visible: continue
		var row: Dictionary = _player_records[other_index]
		var center: Vector3 = _base.get_world_position_for_cell_id(str(row.cell_id))
		var value: Array = row.display_offset
		var spec: Dictionary = PLAYER_SPECS.get(str(row.player_id),{})
		others.append({"index":other_index,"center":Vector2(center.x,center.z),"offset":Vector2(float(value[0]),float(value[2])),
			"view_right":camera.global_basis.x.normalized(),"view_up":camera.global_basis.y.normalized(),
			"head_delta":float(spec.get("pawn_height",1.32))*.78-moving_head})
	var old: Array = _player_records[index].display_offset
	var plan: Dictionary = preload("res://scripts/map_f_pawn_spacing.gd").plan(points,Vector2(float(old[0]),float(old[2])),others)
	_player_holder(index).set_meta("path_spacing_plan",plan.duplicate(true))
	var targets := {index:Vector2(plan.moving)}
	for i in range(others.size()): targets[int(others[i].index)] = Vector2(plan.offsets[i])
	await _reflow_player_offsets(targets,index)

func _restore_resting_spacing(active_index: int) -> void:
	var totals := {}
	for index in range(_player_records.size()):
		var holder := _player_holder(index)
		if holder==null or not holder.visible: continue
		var cell_id := str(_player_records[index].cell_id)
		totals[cell_id] = int(totals.get(cell_id,0))+1
	var slots := {}
	var targets := {}
	for index in range(_player_records.size()):
		var holder := _player_holder(index)
		if holder==null or not holder.visible: continue
		var cell_id := str(_player_records[index].cell_id)
		var slot := int(slots.get(cell_id,0))
		slots[cell_id] = slot+1
		var offset := _player_stack_offset(slot,int(totals[cell_id]))
		targets[index] = Vector2(offset.x,offset.z)
	await _reflow_player_offsets(targets,active_index)

func _player_holder(index: int) -> Node3D:
	var row: Dictionary = _player_records[index]
	return _player_root.get_node_or_null("PlayerMarker_%d_%s" % [index,str(row.player_id)]) as Node3D

func _update_crowded_player_emphasis() -> void:
	_set_crowded_player_emphasis(true)

func _set_crowded_player_emphasis(enabled: bool) -> void:
	var active_cell := ""
	if enabled and _active_player_index >= 0 and _active_player_index < _player_records.size():
		active_cell = str(_player_records[_active_player_index].cell_id)
	var same_cell_count := 0
	for index in range(_player_records.size()):
		var candidate := _player_holder(index)
		if candidate != null and candidate.visible and str(_player_records[index].cell_id) == active_cell and not active_cell.is_empty():
			same_cell_count += 1
	if _crowd_active_overlay == null:
		var shader := Shader.new()
		shader.code = "shader_type spatial; render_mode unshaded, cull_front; void vertex() { VERTEX += NORMAL * 0.045; } void fragment() { ALBEDO = vec3(1.0, 0.87, 0.48); }"
		_crowd_active_overlay = ShaderMaterial.new()
		_crowd_active_overlay.shader = shader
	for index in range(_player_records.size()):
		var holder := _player_holder(index)
		if holder == null or not holder.visible: continue
		var renderer := holder.get_node_or_null("RuntimeCharacterLOD")
		if renderer == null: continue
		var highlighted := same_cell_count > 1 and index == _active_player_index
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(renderer, meshes)
		for mesh in meshes:
			if not mesh.has_meta("crowd_overlay_baseline_captured"):
				mesh.set_meta("original_material_overlay", mesh.material_overlay)
				mesh.set_meta("crowd_overlay_baseline_captured", true)
			mesh.material_overlay = _crowd_active_overlay if highlighted else mesh.get_meta("original_material_overlay")

func _reflow_player_offsets(targets: Dictionary, active_index: int) -> void:
	var tween: Tween = null
	for key in targets:
		var index := int(key)
		var holder := _player_holder(index)
		if holder==null: continue
		var row: Dictionary = _player_records[index]
		var old: Array = row.display_offset
		var offset: Vector2 = targets[key]
		var delta := Vector3(offset.x-float(old[0]),0,offset.y-float(old[2]))
		if delta.length_squared() < .000001: continue
		if tween==null: tween=create_tween().set_parallel(true)
		tween.tween_property(holder,"position",holder.position+delta,.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if index==active_index:
			tween.tween_property(_focus_marker,"position",_focus_marker.position+delta,.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			if _camera_tracks_actor:
				var camera := _base.get_node("MapCamera") as Camera3D
				_move_follow_camera(camera.position + delta, .18, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		row["display_offset"] = [offset.x,0.0,offset.y]
		holder.set_meta("display_offset",row.display_offset)
		_player_records[index] = row
	if tween!=null: await tween.finished

func _player_stack_offset(slot: int, total: int) -> Vector3:
	if total <= 1:
		return Vector3.ZERO
	# Keep foot anchors inside the 1.25m square while leaving room for chibi
	# silhouettes. Four corners separate both the feet and the projected heads;
	# a diamond put two heads on the same camera column.
	# These are display offsets only; cell identity and road heading stay exact.
	var right := Vector3(12, 0, -8).normalized()
	var depth := Vector3(8, 0, 12).normalized()
	if total == 2:
		return right * (-.54 if slot == 0 else .54)
	if total == 3:
		return [-right*.59-depth*.08, right*.59-depth*.08, depth*.62][clampi(slot, 0, 2)]
	return [Vector3(-.58,0,.58),Vector3(-.58,0,-.58),Vector3(.58,0,-.58),Vector3(.58,0,.58)][clampi(slot, 0, 3)]

func _add_player_visual(index: int, player_id: String, previous_cell_id: String, cell_id: String, road_position: Vector3, display_offset: Vector3, seat_color: Color) -> bool:
	var holder := Node3D.new()
	holder.name = "PlayerMarker_%d_%s" % [index, player_id]
	holder.set_meta("player_id", player_id)
	holder.set_meta("ui_seat_color", seat_color)
	holder.set_meta("cell_id", cell_id)
	holder.set_meta("display_offset", [display_offset.x, display_offset.y, display_offset.z])
	_player_root.add_child(holder)
	var visual_kind := "NEUTRAL_DEVELOPMENT_PAWN"
	var mesh_count := 0
	var animation_name := ""
	if PLAYER_SPECS.has(player_id):
		var spec: Dictionary = PLAYER_SPECS[player_id]
		# The adapter is preloaded as a script rather than globally registered, so
		# keep this as Variant for Godot's headless parser on a fresh import scan.
		var renderer: Variant = RuntimeCharacterLod.new()
		renderer.name = "RuntimeCharacterLOD"
		renderer.footstep_contact.connect(func(): MapFAudio.play_cue("walk"))
		holder.add_child(renderer)
		if not renderer.configure(player_id, "lod0"):
			holder.queue_free()
			return false
		var imported: Node3D = renderer.get_visual()
		if imported == null:
			holder.queue_free()
			return false
		var heading := _resting_heading(player_id, previous_cell_id, cell_id)
		_apply_renderer_heading(renderer, heading)
		holder.set_meta("source_asset", renderer.get_source_asset())
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(imported, meshes)
		if meshes.is_empty():
			holder.queue_free()
			return false
		var bounds := _bounds_in_holder(holder, meshes)
		var footprint := maxf(bounds.size.x, bounds.size.z)
		if footprint <= 0.0:
			holder.queue_free()
			return false
		# Hair, weapons and transparent mesh extents differ greatly by source.
		# Fit pawns by standing height; a footprint-only fit shrank Chen to a dot.
		var factor := float(spec.get("pawn_height",1.32)) / maxf(bounds.size.y, 0.01)
		renderer.set_visual_height(float(spec.get("pawn_height", 1.32)))
		var center := bounds.get_center()
		holder.scale = Vector3.ONE * factor
		holder.position = road_position + display_offset + Vector3(0.0, 0.13, 0.0) - Vector3(center.x * factor, bounds.position.y * factor, center.z * factor)
		visual_kind = str(spec["kind"])
		animation_name = renderer.get_animation_name()
		mesh_count = meshes.size()
	else:
		var pawn := MeshInstance3D.new()
		pawn.name = "NeutralDevelopmentPawn"
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.18
		mesh.bottom_radius = 0.23
		mesh.height = 0.34
		mesh.radial_segments = 16
		pawn.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = seat_color
		material.roughness = 0.48
		pawn.material_override = material
		holder.position = road_position + display_offset + Vector3(0.0, 0.30, 0.0)
		holder.add_child(pawn)
		mesh_count = 1
	var recorded_heading: Vector3 = _player_headings.get(player_id, Vector3.FORWARD)
	_player_records.append({"player_id":player_id, "cell_id":cell_id, "previous_cell_id":previous_cell_id, "display_offset":[display_offset.x, display_offset.y, display_offset.z], "heading_direction":[recorded_heading.x, recorded_heading.y, recorded_heading.z], "heading_yaw":_heading_yaw(recorded_heading), "visual_kind":visual_kind, "animation":animation_name, "mesh_count":mesh_count, "lod":"lod0", "source_asset":str(holder.get_meta("source_asset", "")), "scope":SCOPE})
	return true

func _resting_heading(player_id: String, previous_cell_id: String, cell_id: String) -> Vector3:
	var heading := _road_heading(previous_cell_id, cell_id)
	if heading == Vector3.ZERO:
		heading = _player_headings.get(player_id, Vector3.ZERO)
	if heading == Vector3.ZERO:
		heading = _first_adjacent_road_heading(cell_id)
	if heading == Vector3.ZERO:
		# This is reachable only for malformed visual input with no road neighbor.
		heading = Vector3.FORWARD
	_remember_player_heading(player_id, heading)
	return heading

func _road_heading(previous_cell_id: String, cell_id: String) -> Vector3:
	if _base == null or previous_cell_id.is_empty() or cell_id.is_empty():
		return Vector3.ZERO
	var previous: Dictionary = _base._cells_by_id.get(previous_cell_id, {})
	var current: Dictionary = _base._cells_by_id.get(cell_id, {})
	if previous.is_empty() or current.is_empty() or not bool(previous.get("walkable", false)) or not bool(current.get("walkable", false)):
		return Vector3.ZERO
	var column_delta := int(current.get("col", 0)) - int(previous.get("col", 0))
	var row_delta := int(current.get("row", 0)) - int(previous.get("row", 0))
	if absi(column_delta) + absi(row_delta) != 1:
		return Vector3.ZERO
	var heading: Vector3 = _base.get_world_position_for_cell_id(cell_id) - _base.get_world_position_for_cell_id(previous_cell_id)
	heading.y = 0.0
	return heading.normalized()

func _first_adjacent_road_heading(cell_id: String) -> Vector3:
	if _base == null:
		return Vector3.ZERO
	var current: Dictionary = _base._cells_by_id.get(cell_id, {})
	if current.is_empty() or not bool(current.get("walkable", false)):
		return Vector3.ZERO
	for offset in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var neighbor_id := "F3-C%02d-R%02d" % [int(current.get("col", 0)) + offset.x, int(current.get("row", 0)) + offset.y]
		var heading := _road_heading(neighbor_id, cell_id)
		if heading != Vector3.ZERO:
			return heading
	return Vector3.ZERO

func _remember_player_heading(player_id: String, heading: Vector3) -> void:
	if player_id.is_empty() or heading == Vector3.ZERO:
		return
	_player_headings[player_id] = heading.normalized()

func _apply_renderer_heading(renderer: Node3D, heading: Vector3) -> void:
	renderer.rotation.y = _heading_yaw(heading)

func _turn_renderer_to_heading(renderer: Node3D, heading: Vector3) -> Tween:
	if heading == Vector3.ZERO: return null
	var target := _heading_yaw(heading)
	var delta := wrapf(target - renderer.rotation.y, -PI, PI)
	if absf(delta) < 0.001:
		_apply_renderer_heading(renderer, heading)
		return null
	# This is a visual pivot only: no cell, dice, movement receipt or clock edit.
	if renderer.has_method("set_motion"): renderer.set_motion("idle")
	var turn := create_tween()
	var seconds := clampf(absf(delta) / (PI / 2.0) * 0.14, 0.08, 0.24)
	turn.tween_property(renderer, "rotation:y", renderer.rotation.y + delta, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return turn

func _heading_yaw(heading: Vector3) -> float:
	return atan2(-heading.x, -heading.z)

func _add_candidate(property_id: String, building_type: String, lot_meta: Dictionary, level: int) -> bool:
	var zone := str(lot_meta.get("zone", ""))
	var level_specs: Dictionary = Dictionary(SHARED_LARGE_SPECIAL_SPECS.get(building_type, {}))
	var spec: Dictionary = Dictionary(level_specs.get(level, {})).duplicate(true)
	if spec.is_empty(): return false
	var asset_key := _large_building_lod + "_asset"
	var asset_path := str(spec.get(asset_key, ""))
	if asset_path.is_empty() or not ResourceLoader.exists(asset_path):
		push_error("ASSET7_LARGE_ASSET_MISSING " + asset_path)
		return false
	var scene := ResourceLoader.load(asset_path) as PackedScene
	if scene == null:
		push_error("ASSET7_LARGE_ASSET_NOT_PACKED_SCENE " + asset_path)
		return false
	# R3 deliberately selects by type plus level only; ASSET7 adds the existing
	# camera-distance LOD choice without making zone a visual selection input.
	spec["evidence_status"] = "ASSET7_SHARED_TYPE_LEVEL_LOD_RUNTIME_CANDIDATE_NOT_FINAL_ART"
	spec["model_selection_key"] = [building_type, level]
	spec["level_geometry_status"] = "ASSET9_L1_L5_RUNTIME_GEOMETRY"
	var holder := Node3D.new()
	holder.name = "Candidate_" + property_id
	holder.set_meta("property_id", property_id)
	holder.set_meta("building_type", building_type)
	holder.set_meta("source_asset", asset_path)
	holder.set_meta("lod", _large_building_lod)
	holder.set_meta("scope", SCOPE)
	_dynamic_root.add_child(holder)
	var imported: Node = scene.instantiate()
	imported.name = "Imported_" + building_type
	holder.add_child(imported)
	BuildingFinish.apply(imported as Node3D)
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(imported, meshes)
	if meshes.is_empty():
		holder.queue_free()
		return false
	var bounds := _bounds_in_holder(holder, meshes)
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0 or bounds.size.z <= 0.0:
		holder.queue_free()
		return false
	var vertical_emphasis := 1.0
	if not _fit_building(holder, bounds, lot_meta, vertical_emphasis):
		holder.queue_free()
		return false
	var entrance_face := str(lot_meta.get("entrance_faces", ""))
	var world_bounds := _bounds_in_world(meshes)
	var orientation := _orientation_metadata(holder, imported as Node3D, lot_meta)
	if not bool(orientation.get("valid", false)):
		push_error("ASSET7_LARGE_ORIENTATION_INVALID " + property_id + " " + str(orientation.get("failures", [])))
		holder.queue_free()
		return false
	if not _bounds_inside_lot(world_bounds, lot_meta):
		push_error("ASSET7_LARGE_OUTSIDE_LOT " + property_id)
		holder.queue_free()
		return false
	var road_overlap_ids := _road_overlap_ids(world_bounds)
	if not road_overlap_ids.is_empty():
		push_error("BUILDING_ROAD_OVERLAP " + property_id + " " + str(road_overlap_ids))
		holder.queue_free()
		return false
	_records.append({"property_id":property_id, "building_type":building_type, "zone":zone, "level":level, "lod":_large_building_lod, "model_selection_key":spec.get("model_selection_key", []), "level_geometry_status":str(spec.get("level_geometry_status", "")), "source_asset":asset_path, "expected_root":"GLTF_SCENE_ROOT_UPRIGHT", "evidence_status":str(spec.get("evidence_status", "GENERIC_DEVELOPMENT_CANDIDATE_NO_REGIONAL_CLAIM")), "mesh_count":meshes.size(), "entrance_faces":entrance_face, "frontage_inset":0.0, "vertical_emphasis":vertical_emphasis, "orientation":orientation, "world_bounds":{"min":[world_bounds.position.x, world_bounds.position.y, world_bounds.position.z], "size":[world_bounds.size.x, world_bounds.size.y, world_bounds.size.z]}, "road_overlap_count":0, "road_overlap_ids":[], "road_clear":true, "scope":SCOPE})
	return true

func _add_standard_outpost(property_id: String, lot_meta: Dictionary, level: int) -> bool:
	var zone := str(lot_meta.get("zone", ""))
	# The connector is a map region, not a third canonical building culture.
	# Reuse the adjoining regional kit by world X; keep the catalog zone intact.
	var visual_region := zone
	if candidate_region_presentation:
		var center: Array = lot_meta.get("center", [])
		if center.size() != 3: return false
		visual_region = "武陵" if float(center[0]) < 0.0 else "四号谷地"
	elif zone == "联络中枢":
		var center: Array = lot_meta.get("center", [])
		if center.size() != 3: return false
		visual_region = "四号谷地" if float(center[0]) < 0.0 else "武陵"
	var zone_specs: Dictionary = Dictionary(STANDARD_OUTPOST_SPECS.get(visual_region, {}))
	var spec: Dictionary = Dictionary(zone_specs.get(level, {}))
	if spec.is_empty():
		return false
	var asset_path := str(spec.get(_large_building_lod + "_asset", ""))
	if not ResourceLoader.exists(asset_path): return false
	var scene := load(asset_path) as PackedScene
	if scene == null:
		return false
	var holder := Node3D.new()
	holder.name = "StandardOutpost_" + property_id
	holder.set_meta("property_id", property_id)
	holder.set_meta("zone", zone)
	holder.set_meta("level", level)
	holder.set_meta("source_asset", asset_path)
	holder.set_meta("scope", SCOPE)
	_dynamic_root.add_child(holder)
	var imported: Node3D = scene.instantiate() as Node3D
	if imported == null:
		holder.queue_free()
		return false
	holder.add_child(imported)
	BuildingFinish.apply(imported as Node3D)
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(imported, meshes)
	if meshes.is_empty():
		holder.queue_free()
		return false
	var bounds := _bounds_in_holder(holder, meshes)
	if not _fit_building(holder, bounds, lot_meta, 1.0):
		holder.queue_free()
		return false
	var entrance_face := str(lot_meta.get("entrance_faces", ""))
	var world_bounds := _bounds_in_world(meshes)
	var orientation := _orientation_metadata(holder, imported, lot_meta)
	if not bool(orientation.get("valid", false)) or not _bounds_inside_lot(world_bounds, lot_meta):
		push_error("STANDARD_ORIENTATION_OR_BOUNDS_FAILED " + property_id + " " + str(orientation))
		holder.queue_free()
		return false
	var road_overlap_ids := _road_overlap_ids(world_bounds)
	if not road_overlap_ids.is_empty():
		push_error("BUILDING_ROAD_OVERLAP " + property_id + " " + str(road_overlap_ids))
		holder.queue_free()
		return false
	_records.append({"property_id":property_id, "building_type":"STANDARD_OUTPOST", "zone":zone, "visual_region":visual_region, "level":level, "lod":_large_building_lod, "orientation":orientation, "source_asset":asset_path, "mesh_count":meshes.size(), "entrance_faces":entrance_face, "frontage_inset":0.0, "world_bounds":{"min":[world_bounds.position.x, world_bounds.position.y, world_bounds.position.z], "size":[world_bounds.size.x, world_bounds.size.y, world_bounds.size.z]}, "road_overlap_count":0, "road_clear":true, "scope":SCOPE})
	return true

func _fit_building(holder: Node3D, bounds: AABB, lot_meta: Dictionary, height_emphasis: float) -> bool:
	var center: Array = lot_meta.get("center", [])
	var footprint: Array = lot_meta.get("footprint_size", [])
	if center.size() != 3 or footprint.size() != 2: return false
	var target := Vector3(float(center[0]), 0.13, float(center[2]))
	var result: Dictionary = FootprintFit.fit_xz(bounds, Vector2(float(footprint[0]),float(footprint[1])), target, _rotation_for_entrance(str(lot_meta.get("entrance_faces", ""))))
	if not bool(result.get("ok", false)): return false
	var fitted: Transform3D = result.transform
	# Height emphasis changes only Y. X/Z remain within the real lot footprint.
	fitted.basis.y *= height_emphasis
	fitted.origin.y = target.y - bounds.position.y * fitted.basis.y.y
	holder.transform = fitted
	return true

func _orientation_metadata(holder: Node3D, imported: Node3D, lot_meta: Dictionary) -> Dictionary:
	var failures: Array[String] = []
	if imported == null:
		return {"valid":false, "failures":["imported_root_missing"]}
	var anchors: Array[Node] = imported.find_children("RoadFrontAnchor", "", true, false)
	if anchors.size() != 1:
		failures.append("road_front_anchor_count=" + str(anchors.size()))
		return {"valid":false, "failures":failures}
	var anchor := anchors[0] as Node3D
	if anchor == null:
		return {"valid":false, "failures":["road_front_anchor_not_node3d"]}
	var root_basis := imported.transform.basis
	var holder_basis := holder.global_transform.basis
	if not _basis_is_upright_and_axis_aligned(root_basis): failures.append("imported_root_not_upright")
	if not _basis_is_upright_and_axis_aligned(holder_basis): failures.append("holder_not_upright_axis_aligned")
	var local_anchor := imported.to_local(anchor.global_position)
	if local_anchor.z >= -0.000001: failures.append("anchor_not_local_negative_z")
	var center: Array = lot_meta.get("center", [])
	if center.size() != 3:
		failures.append("lot_center_missing")
		return {"valid":false, "failures":failures}
	var road_front := _road_facing_vector(str(lot_meta.get("entrance_faces", "")))
	var anchor_front := anchor.global_position - Vector3(float(center[0]), 0.0, float(center[2]))
	anchor_front.y = 0.0
	var front_dot := -1.0
	if anchor_front.length() <= 0.000001 or road_front == Vector3.ZERO:
		failures.append("road_front_vector_missing")
	else:
		front_dot = anchor_front.normalized().dot(road_front)
		if front_dot < 0.999: failures.append("anchor_not_road_facing")
	var forward := -holder_basis.z.normalized()
	var yaw := atan2(-forward.x, -forward.z)
	if absf(yaw - roundf(yaw / (PI * 0.5)) * (PI * 0.5)) > 0.000001:
		failures.append("yaw_not_quarter_turn")
	return {"valid":failures.is_empty(), "failures":failures, "local_anchor":[local_anchor.x, local_anchor.y, local_anchor.z], "anchor_front_dot":front_dot, "yaw_radians":yaw, "root_upright":_basis_is_upright_and_axis_aligned(root_basis), "holder_upright":_basis_is_upright_and_axis_aligned(holder_basis)}

func _basis_is_upright_and_axis_aligned(basis: Basis) -> bool:
	var scale := basis.get_scale()
	if scale.x <= 0.0 or scale.y <= 0.0 or scale.z <= 0.0: return false
	if absf(scale.x - scale.y) > 0.000001 or absf(scale.x - scale.z) > 0.000001: return false
	var x_axis := basis.x.normalized()
	var y_axis := basis.y.normalized()
	var z_axis := basis.z.normalized()
	if absf(x_axis.dot(y_axis)) > 0.000001 or absf(x_axis.dot(z_axis)) > 0.000001 or absf(y_axis.dot(z_axis)) > 0.000001: return false
	if y_axis.dot(Vector3.UP) < 0.999999: return false
	return absf(x_axis.y) <= 0.000001 and absf(z_axis.y) <= 0.000001 \
		and maxf(absf(x_axis.x), absf(x_axis.z)) >= 0.999999 \
		and maxf(absf(z_axis.x), absf(z_axis.z)) >= 0.999999

func _bounds_inside_lot(bounds: AABB, lot_meta: Dictionary, tolerance := 0.001) -> bool:
	var center: Array = lot_meta.get("center", [])
	var footprint: Array = lot_meta.get("footprint_size", [])
	if center.size() != 3 or footprint.size() != 2: return false
	return bounds.position.x >= float(center[0]) - float(footprint[0]) * 0.5 - tolerance \
		and bounds.end.x <= float(center[0]) + float(footprint[0]) * 0.5 + tolerance \
		and bounds.position.z >= float(center[2]) - float(footprint[1]) * 0.5 - tolerance \
		and bounds.end.z <= float(center[2]) + float(footprint[1]) * 0.5 + tolerance

func _collect_meshes(node: Node, output: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D: output.append(node as MeshInstance3D)
	for child in node.get_children(): _collect_meshes(child, output)

func _bounds_in_holder(holder: Node3D, meshes: Array[MeshInstance3D]) -> AABB:
	var has_point := false
	var bounds := AABB()
	for mesh_node in meshes:
		var box := mesh_node.get_aabb()
		for x in [box.position.x, box.end.x]:
			for y in [box.position.y, box.end.y]:
				for z in [box.position.z, box.end.z]:
					var point := holder.to_local(mesh_node.to_global(Vector3(x, y, z)))
					if has_point: bounds = bounds.expand(point)
					else:
						bounds = AABB(point, Vector3.ZERO)
						has_point = true
	return bounds

func _bounds_in_world(meshes: Array[MeshInstance3D]) -> AABB:
	var has_point := false
	var bounds := AABB()
	for mesh_node in meshes:
		var box := mesh_node.get_aabb()
		for x in [box.position.x, box.end.x]:
			for y in [box.position.y, box.end.y]:
				for z in [box.position.z, box.end.z]:
					var point := mesh_node.to_global(Vector3(x, y, z))
					if has_point: bounds = bounds.expand(point)
					else:
						bounds = AABB(point, Vector3.ZERO)
						has_point = true
	return bounds

func _road_overlap_ids(candidate_bounds: AABB) -> Array[String]:
	var ids: Array[String] = []
	if _base == null:
		return ["BASE_MISSING"]
	var roads := _base.get_node_or_null("Roads")
	if roads == null:
		return ["ROADS_MISSING"]
	var road_meshes: Array[MeshInstance3D] = []
	_collect_meshes(roads, road_meshes)
	for road_mesh in road_meshes:
		if _xz_overlaps(candidate_bounds, _bounds_in_world([road_mesh])):
			ids.append(str(road_mesh.get_meta("cell_id", road_mesh.name)))
	return ids

func _xz_overlaps(left: AABB, right: AABB) -> bool:
	return left.position.x < right.end.x and left.end.x > right.position.x and left.position.z < right.end.z and left.end.z > right.position.z

func _road_facing_vector(face: String) -> Vector3:
	match face:
		"NORTH": return Vector3(0.0, 0.0, -1.0)
		"SOUTH": return Vector3(0.0, 0.0, 1.0)
		"WEST": return Vector3(-1.0, 0.0, 0.0)
		"EAST": return Vector3(1.0, 0.0, 0.0)
		_: return Vector3.ZERO

func _rotation_for_entrance(face: String) -> float:
	match face:
		"NORTH": return 0.0
		"SOUTH": return PI
		"WEST": return PI * 0.5
		"EAST": return -PI * 0.5
		_: return 0.0

func set_camera_mode(mode: String) -> bool:
	if _base == null or not _base.set_camera_mode(mode): return false
	_stop_follow_camera()
	_camera_tracks_actor = false
	_camera_view_revision += 1
	_property_markers.overview = mode == "OVERVIEW"
	_property_markers.refresh_layout()
	var desired_lod := "lod1" if mode == "OVERVIEW" else "lod0"
	if not _set_large_building_lod(desired_lod): return false
	for holder in _player_root.get_children():
		var renderer: Variant = holder.get_node_or_null("RuntimeCharacterLOD")
		if renderer == null or not renderer.set_lod(desired_lod): return false
		for index in range(_player_records.size()):
			var row: Dictionary = _player_records[index]
			if str(row.get("player_id", "")) == str(holder.get_meta("player_id", "")):
				row["lod"] = renderer.get_current_lod()
				row["source_asset"] = renderer.get_source_asset()
				row["animation"] = renderer.get_animation_name()
				_player_records[index] = row
	_update_crowded_player_emphasis()
	return true

func _set_large_building_lod(next_lod: String) -> bool:
	if next_lod != "lod0" and next_lod != "lod1": return false
	if _large_building_lod == next_lod: return true
	_large_building_lod = next_lod
	if not _property_snapshot_ready: return true
	var snapshot := _shown_properties.duplicate(true)
	_property_snapshot_ready = false
	_shown_properties = {}
	return set_property_visuals(snapshot)

func set_interaction_focus(enabled: bool) -> void:
	if _base != null: _base.set_interaction_focus(enabled)

func set_ground_guidance(rows: Array) -> bool:
	return _ground_guidance.set_markers(rows) if _ground_guidance != null else false

func focus_cell(cell_id: String) -> bool:
	if _base == null or not _base.focus_cell(cell_id):
		return false
	_stop_follow_camera()
	_camera_tracks_actor = true
	_camera_view_revision += 1
	if not _set_large_building_lod("lod0"): return false
	_property_markers.overview = false
	_set_marker_focus(cell_id)
	_property_markers.refresh_layout()
	# The active street is inspected at close range, so use the actual LOD0
	# character candidates rather than the overview proxy meshes.
	for holder in _player_root.get_children():
		var renderer: Variant = holder.get_node_or_null("RuntimeCharacterLOD")
		if renderer == null or not renderer.set_lod("lod0"):
			return false
		for index in range(_player_records.size()):
			var row: Dictionary = _player_records[index]
			if str(row.get("player_id", "")) == str(holder.get_meta("player_id", "")):
				row["lod"] = renderer.get_current_lod()
				row["source_asset"] = renderer.get_source_asset()
				row["animation"] = renderer.get_animation_name()
				_player_records[index] = row
	_update_crowded_player_emphasis()
	return true

func _set_marker_focus(cell_id: String) -> void:
	_property_markers.focus_cell_id = cell_id
	_property_markers.focus_world = _base.get_world_position_for_cell_id(cell_id)
func get_large_property_ids() -> Array[String]:
	var ids: Array[String] = []
	if _base == null: return ids
	for property_id in ["LP3-L-OUT-T-01", "LP3-R-OUT-T-01", "LP3-L-OUT-W-01", "LP3-L-IN-T-01", "LP3-C-IN-T-01", "LP3-C-IN-E-01", "LP3-L-IN-B-01", "LP3-C-IN-B-01", "LP3-L-OUT-B-01", "LP3-L-OUT-B-02", "LP3-R-OUT-B-01"]:
		if not _base.get_lot_metadata(property_id).is_empty(): ids.append(property_id)
	return ids

func get_bridge_summary() -> Dictionary:
	return {"scope":SCOPE, "base":_base.get_build_summary() if _base != null else {}, "dynamic_candidates":_records.duplicate(true), "dynamic_count":_records.size(), "player_markers":_player_records.duplicate(true), "player_marker_count":_player_records.size(), "mutates_gameplay":false}


var _marker_data_ready:=false
var _marker_data_properties:Dictionary={}
var _marker_data_owners:Dictionary={}
var _marker_data_records:Array=[]
var _marker_legacy_nodes:Array[Node3D]=[]
var marker_data_rebuilds:=0
var marker_data_reuses:=0
func _refresh_property_markers(properties:Dictionary) -> void:
	if _marker_data_ready and _marker_data_properties==properties and _marker_data_owners==_owner_colors and _marker_data_records==_records:
		marker_data_reuses+=1
		# update_lot_states can show these legacy signs again, even when the
		# input data is unchanged. Preserve the original hide side effect on
		# every hit, without 241 repeated node-path lookups or data rebuilding.
		for legacy in _marker_legacy_nodes:legacy.hide()
		_property_markers.refresh_layout()
		return
	_refresh_property_markers_uncached(properties)
	if _marker_legacy_nodes.is_empty():
		for lot in _base.get_node("Lots").get_children():
			for child_name in ["OwnerLevel","AvailableLotSign"]:
				var legacy:Node3D=lot.get_node_or_null(child_name)
				if legacy!=null:_marker_legacy_nodes.append(legacy)
	_marker_data_properties=properties.duplicate(true)
	_marker_data_owners=_owner_colors.duplicate(true)
	_marker_data_records=_records.duplicate(true)
	_marker_data_ready=true
	marker_data_rebuilds+=1

func _stop_follow_camera() -> void:
	if _camera_motion_tween != null and _camera_motion_tween.is_valid():
		_camera_motion_tween.kill()
	_camera_motion_tween = null

func _move_follow_camera(target: Vector3, seconds: float, transition: Tween.TransitionType, easing: Tween.EaseType) -> void:
	_stop_follow_camera()
	if not _camera_tracks_actor or _base == null: return
	var camera := _base.get_node("MapCamera") as Camera3D
	_camera_motion_tween = create_tween()
	_camera_motion_tween.tween_property(camera,"position",target,seconds).set_trans(transition).set_ease(easing)
