extends Node3D

## ART-04 is a local candidate review scene. It overlays two already-copied GLBs
## on the approved Map-F visual prototype without touching the frozen layout or
## the legacy 73-cell GameState. It is not a player controller or a release scene.

const PrototypeScene: PackedScene = preload("res://map_f_visual.tscn")
const Presenter = preload("res://scripts/local_character_presenter.gd")
const ROAD_SURFACE_Y := 0.105
const VISUAL_LANE_LIMIT := 0.70
const LOCAL_SCOPE := "LOCAL_DEVELOPMENT_CANDIDATES_ONLY_NOT_RELEASE_OR_MAIN_GAME"
const PLACEMENTS := [
	{
		"id": "ef:chen",
		"title": "陈千语",
		"asset_relative": "assets/models/kitchen_reuse/chen_qianyu/chen_qianyu.glb",
		"cell_id": "F3-C20-R14",
		"direction": Vector3.RIGHT,
	},
	{
		"id": "ef:perlica",
		"title": "佩丽卡",
		"asset_relative": "assets/models/kitchen_reuse/perlica/perlica.glb",
		"cell_id": "F3-C21-R14",
		"direction": Vector3.LEFT,
	},
]

var prototype: Node3D
var actors: Dictionary = {}
var _errors: Array[String] = []
var _stage_summary: Dictionary = {}
var _stage_ready := false

func _ready() -> void:
	prototype = PrototypeScene.instantiate()
	prototype.name = "ApprovedMapFStaticPrototype"
	add_child(prototype)
	await get_tree().process_frame
	var old_hud := prototype.get_node_or_null("PrototypeHud")
	if old_hud != null:
		old_hud.visible = false
	if not prototype.set_camera_mode("CENTER"):
		_errors.append("map_camera_center_unavailable")
	for placement_value in PLACEMENTS:
		_add_candidate(placement_value)
	await get_tree().process_frame
	_configure_staging_camera()
	_build_hud()
	_stage_summary = _build_summary()
	_stage_ready = _errors.is_empty() and actors.size() == PLACEMENTS.size()

func _absolute_asset_path(relative_path: String) -> String:
	return ProjectSettings.globalize_path("res://../" + relative_path)

func _add_candidate(placement: Dictionary) -> void:
	var identity := str(placement.get("id", ""))
	var cell_id := str(placement.get("cell_id", ""))
	var actor = Presenter.new()
	actor.name = "LocalCandidate_" + identity.replace(":", "_")
	add_child(actor)
	var asset_relative := str(placement.get("asset_relative", ""))
	var error := actor.load_asset_absolute(_absolute_asset_path(asset_relative))
	if error != OK:
		_errors.append("candidate_load_failed:%s:%d" % [identity, error])
		actor.queue_free()
		return
	if not actor.fit_to_visual_lane(VISUAL_LANE_LIMIT):
		_errors.append("candidate_fit_failed:" + identity)
		actor.queue_free()
		return
	var road_position: Vector3 = prototype.get_world_position_for_cell_id(cell_id)
	if road_position == Vector3.ZERO:
		_errors.append("candidate_unknown_road_cell:" + cell_id)
		actor.queue_free()
		return
	actor.position = road_position + Vector3(0.0, ROAD_SURFACE_Y, 0.0)
	actor.set_meta("identity", identity)
	actor.set_meta("title", str(placement.get("title", "")))
	actor.set_meta("road_cell_id", cell_id)
	actor.set_meta("road_surface_y", ROAD_SURFACE_Y)
	actor.set_meta("visual_lane_limit", VISUAL_LANE_LIMIT)
	actor.set_meta("asset_relative", asset_relative)
	actor.set_meta("scope", LOCAL_SCOPE)
	actor.set_locomotion(placement.get("direction", Vector3.FORWARD), false)
	actors[identity] = actor

func _configure_staging_camera() -> void:
	if actors.size() != PLACEMENTS.size():
		return
	var camera: Camera3D = prototype.get_node_or_null("MapCamera")
	if camera == null:
		_errors.append("map_camera_missing")
		return
	var midpoint := Vector3.ZERO
	for actor_value in actors.values():
		var actor: Node3D = actor_value
		midpoint += actor.position
	midpoint /= float(actors.size())
	# This review camera is intentionally tighter than the map overview: it must
	# make the local candidate scale, road clearance and facing visually auditable.
	camera.position = midpoint + Vector3(0.0, 4.3, 5.5)
	camera.fov = 36.0
	camera.look_at(midpoint + Vector3(0.0, 0.62, 0.0), Vector3.UP)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Art04ScopeHud"
	add_child(layer)
	var label := Label.new()
	label.name = "ScopeLabel"
	label.position = Vector2(18, 16)
	label.add_theme_font_size_override("font_size", 18)
	label.text = "ART-04｜陈千语 / 佩丽卡本地候选棋盘表现样机\n只验证导入、静态脚底、朝向与视觉道路净空；不接入主局、不代表发行资产。"
	layer.add_child(label)

func _build_summary() -> Dictionary:
	var rows: Array = []
	for placement_value in PLACEMENTS:
		var placement: Dictionary = placement_value
		var identity := str(placement.get("id", ""))
		var actor = actors.get(identity)
		if actor == null:
			continue
		var footprint: Vector2 = actor.get_visual_footprint()
		rows.append({
			"identity": identity,
			"title": str(placement.get("title", "")),
			"road_cell_id": str(placement.get("cell_id", "")),
			"asset_relative": str(placement.get("asset_relative", "")),
			"rest_floor_offset": actor.rest_floor_offset,
			"visual_scale": actor.applied_visual_scale,
			"visual_footprint": [footprint.x, footprint.y],
			"static_ground_y": actor.get_static_ground_y(),
		})
	return {
		"scope": LOCAL_SCOPE,
		"baseline_id": str(prototype.get_build_summary().get("baseline_id", "")) if prototype != null else "",
		"road_surface_y": ROAD_SURFACE_Y,
		"visual_lane_limit": VISUAL_LANE_LIMIT,
		"actors": rows,
		"errors": _errors.duplicate(),
		"not_in_scope": ["GameState", "purchase", "events", "AI", "release_permission", "female_penguin_administrator"],
	}

func is_stage_ready() -> bool:
	return _stage_ready

func get_stage_summary() -> Dictionary:
	return _stage_summary.duplicate(true)

func get_actor(identity: String):
	return actors.get(identity)
