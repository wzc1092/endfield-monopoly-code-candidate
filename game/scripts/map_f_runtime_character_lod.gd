class_name MapFRuntimeCharacterLod
extends Node3D

signal footstep_contact

## Development runtime adapter: it switches only visual GLBs and never reads or
## changes MapF match state.  LOD is selected by the bridge camera mode.

const SPECS := {
	"陈千语": {
		"lod0": preload("res://assets/runtime_characters_production_weights/chen_qianyu/character-chen_qianyu-lod0.glb"),
		"lod1": preload("res://assets/runtime_characters_production_weights/chen_qianyu/character-chen_qianyu-lod1.glb"),
	},
	"佩丽卡": {
		"lod0": preload("res://assets/runtime_characters_production_weights/perlica/character-perlica-lod0.glb"),
		"lod1": preload("res://assets/runtime_characters_production_weights/perlica/character-perlica-lod1.glb"),
	},
	"提弗洛斯": {
		"lod0": preload("res://assets/runtime_characters_production_weights/typhoeus/character-typhoeus-lod0.glb"),
		"lod1": preload("res://assets/runtime_characters_production_weights/typhoeus/character-typhoeus-lod1.glb"),
	},
	"管理员": {
		"lod0": preload("res://assets/runtime_characters_production_weights/female_penguin_admin/character-female_penguin_admin-lod0.glb"),
		"lod1": preload("res://assets/runtime_characters_production_weights/female_penguin_admin/character-female_penguin_admin-lod1.glb"),
	},
}

var player_id := ""
var current_lod := ""
var visual_height := 1.32
var _visual: Node3D
var _motion := "idle"
var _motion_cycle_seconds := 0.0
var _last_step_half := -1
static var _walk_profiles: Dictionary = {}
static var _walk_profiles_loaded := false

func get_walk_cell_seconds(fallback := 0.63) -> float:
	# Board pace is shared. Authored gait distance controls the clip, never
	# the time another character needs to traverse the same road cell.
	return fallback

func get_walk_cycle_seconds(cell_seconds: float) -> float:
	var profile := _walk_profile()
	var distances: Dictionary = profile.get("cycle_distance_m", {})
	var distance := float(distances.get(current_lod, 0.0))
	var reference_height := float(profile.get("reference_height_m", visual_height))
	var height_ratio := visual_height / reference_height
	return cell_seconds * (distance if distance > 0.0 else 1.25) * height_ratio / 1.25

func set_visual_height(value: float) -> void:
	visual_height = maxf(value, 0.1)

func _walk_profile() -> Dictionary:
	if not _walk_profiles_loaded:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/runtime_characters/stride-profile.json"))
		if data is Dictionary: _walk_profiles = data.get("profiles", {})
		_walk_profiles_loaded = true
	return _walk_profiles.get(_folder_for(player_id), {})

func configure(next_player_id: String, next_lod := "lod0") -> bool:
	if not SPECS.has(next_player_id): return false
	if player_id != next_player_id: current_lod = ""
	player_id = next_player_id
	return set_lod(next_lod)

func set_lod(next_lod: String) -> bool:
	if player_id.is_empty() or not SPECS.has(player_id): return false
	if next_lod != "lod0" and next_lod != "lod1": return false
	if current_lod == next_lod and _visual != null: return true
	var old_phase := 0.0
	if is_instance_valid(_visual):
		var previous := _visual.find_child("AnimationPlayer",true,false) as AnimationPlayer
		if previous != null and previous.current_animation_length > 0.0:
			old_phase = fposmod(previous.current_animation_position / previous.current_animation_length,1.0)
	var scene: PackedScene = (SPECS[player_id] as Dictionary).get(next_lod)
	if scene == null: return false
	var candidate := scene.instantiate() as Node3D
	if candidate == null: return false
	candidate.name = "ImportedRuntime_%s_%s" % [player_id, next_lod]
	# CHAR-16 frozen assets use the same -Z forward as the kitchen characters.
	# Road-facing rotation belongs to the renderer parent, outside animation tracks.
	candidate.rotation.y = 0.0
	add_child(candidate)
	var animation := candidate.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation == null or not animation.has_animation("idle") or not animation.has_animation("walk"):
		candidate.queue_free()
		return false
	for library_name in animation.get_animation_library_list():
		var library := animation.get_animation_library(library_name).duplicate(true) as AnimationLibrary
		animation.remove_animation_library(library_name)
		animation.add_animation_library(library_name, library)
	for clip in ["idle", "walk"]:
		animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_normalize_visual(candidate)
	animation.play(_motion)
	animation.speed_scale = animation.get_animation(_motion).length / _motion_cycle_seconds if _motion == "walk" and _motion_cycle_seconds > 0.0 else 1.0
	animation.seek(old_phase * animation.get_animation(_motion).length,true)
	if is_instance_valid(_visual):
		remove_child(_visual)
		_visual.queue_free()
	_visual = candidate
	current_lod = next_lod
	return true

func get_visual() -> Node3D:
	return _visual

func get_source_asset() -> String:
	if player_id.is_empty() or current_lod.is_empty(): return ""
	return "res://assets/runtime_characters_production_weights/%s/%s" % [_folder_for(player_id), _filename_for(player_id, current_lod)]

func get_animation_name() -> String:
	if _visual == null: return ""
	var animation := _visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	return str(animation.current_animation) if animation != null else ""

func set_motion(motion: String, cycle_seconds := 0.0) -> void:
	if _visual == null or motion not in ["walk", "idle"]: return
	var animation := _visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation != null and animation.has_animation(motion):
		if motion != _motion: _last_step_half = -1
		_motion = motion
		_motion_cycle_seconds = cycle_seconds if motion == "walk" else 0.0
		animation.speed_scale = animation.get_animation(motion).length / _motion_cycle_seconds if _motion_cycle_seconds > 0.0 else 1.0
		var blend_seconds := minf(0.08, _motion_cycle_seconds * 0.18) if motion == "walk" and _motion_cycle_seconds > 0.0 else 0.08
		animation.play(motion, blend_seconds)

func _process(_delta: float) -> void:
	if _motion != "walk" or not is_instance_valid(_visual):
		_last_step_half = -1
		return
	var animation := _visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation == null or animation.current_animation_length <= 0.0: return
	# Authored left/right support begins at phase 0 and 0.5. Reading the clip
	# keeps footsteps in sync at all three speeds and across preserved LOD phase.
	var phase := fposmod(animation.current_animation_position / animation.current_animation_length, 1.0)
	var half := 0 if phase < 0.5 else 1
	if half != _last_step_half:
		_last_step_half = half
		footstep_contact.emit()

func _normalize_visual(candidate: Node3D) -> void:
	# Each LOD has its own authoring units. Normalize both to one metre, with
	# the soles on Y=0, before the bridge applies the chosen board pawn height.
	var points: Array[Vector3] = []
	_collect_points(candidate, candidate.transform, points)
	if points.is_empty(): return
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points: bounds = bounds.expand(point)
	var factor := 1.0 / maxf(bounds.size.y, 0.001)
	candidate.scale *= factor
	candidate.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor

func _collect_points(node: Node3D, transform_from_root: Transform3D, points: Array[Vector3]) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		if mesh.mesh != null:
			var box := mesh.get_aabb()
			for x in [box.position.x, box.end.x]:
				for y in [box.position.y, box.end.y]:
					for z in [box.position.z, box.end.z]: points.append(transform_from_root * Vector3(x, y, z))
	for child in node.get_children():
		if child is Node3D: _collect_points(child, transform_from_root * child.transform, points)

func get_current_lod() -> String:
	return current_lod

func _folder_for(id: String) -> String:
	match id:
		"陈千语": return "chen_qianyu"
		"佩丽卡": return "perlica"
		"提弗洛斯": return "typhoeus"
		"管理员": return "female_penguin_admin"
		_: return ""

func _filename_for(id: String, lod: String) -> String:
	var folder := _folder_for(id)
	return "character-%s-%s.glb" % [folder, lod]
