extends Node3D

## ART-04 local-development visual adapter. It loads only copied candidate GLBs
## for a staging scene; it never owns board movement, game state, or release
## permissions. The female penguin administrator is deliberately unsupported.

var model: Node3D
var player: AnimationPlayer
var asset_path := ""
var rest_floor_offset := 0.0
var rest_local_bounds := AABB()
var applied_visual_scale := 1.0

func nodes_of_type(node: Node, type_name: String, result: Array) -> void:
	if node.is_class(type_name):
		result.append(node)
	for child in node.get_children():
		nodes_of_type(child, type_name, result)

func _bounds_in_model_space(candidate: Node3D, meshes: Array) -> AABB:
	var minimum := Vector3(INF, INF, INF)
	var maximum := Vector3(-INF, -INF, -INF)
	for mesh_value in meshes:
		var mesh: MeshInstance3D = mesh_value
		var local_transform: Transform3D = candidate.global_transform.affine_inverse() * mesh.global_transform
		var box: AABB = mesh.get_aabb()
		for corner in range(8):
			var point := local_transform * box.get_endpoint(corner)
			minimum = minimum.min(point)
			maximum = maximum.max(point)
	return AABB(minimum, maximum - minimum)

func load_asset_absolute(path: String) -> Error:
	if path.is_empty() or not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_file(path, state)
	if error != OK:
		return error
	var candidate := document.generate_scene(state)
	if candidate == null or not candidate is Node3D:
		return ERR_INVALID_DATA
	var candidate_root: Node3D = candidate
	var players: Array = []
	var meshes: Array = []
	nodes_of_type(candidate_root, "AnimationPlayer", players)
	nodes_of_type(candidate_root, "MeshInstance3D", meshes)
	if players.size() != 1 or meshes.is_empty():
		candidate_root.free()
		return ERR_INVALID_DATA
	var candidate_player: AnimationPlayer = players[0]
	if not candidate_player.has_animation("idle") or not candidate_player.has_animation("walk"):
		candidate_root.free()
		return ERR_INVALID_DATA
	add_child(candidate_root)
	var bounds := _bounds_in_model_space(candidate_root, meshes)
	if not bounds.position.is_finite() or not bounds.size.is_finite() or bounds.size.x <= 0.0 or bounds.size.z <= 0.0:
		remove_child(candidate_root)
		candidate_root.free()
		return ERR_INVALID_DATA
	# Ground only the display child. The presenter root remains the road-cell anchor.
	candidate_root.position.y -= bounds.position.y
	for clip in ["idle", "walk"]:
		candidate_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if is_instance_valid(model):
		remove_child(model)
		model.queue_free()
	model = candidate_root
	player = candidate_player
	asset_path = path
	rest_floor_offset = -bounds.position.y
	rest_local_bounds = bounds
	applied_visual_scale = 1.0
	player.play("idle")
	player.advance(0.0)
	return OK

func fit_to_visual_lane(max_footprint: float) -> bool:
	if not is_instance_valid(model) or not is_finite(max_footprint) or max_footprint <= 0.0:
		return false
	var widest := maxf(rest_local_bounds.size.x, rest_local_bounds.size.z)
	if widest <= 0.0 or not is_finite(widest):
		return false
	applied_visual_scale = minf(1.0, max_footprint / widest)
	model.scale = Vector3.ONE * applied_visual_scale
	return true

func get_visual_footprint() -> Vector2:
	return Vector2(rest_local_bounds.size.x * applied_visual_scale, rest_local_bounds.size.z * applied_visual_scale)

func get_static_ground_y() -> float:
	if not is_instance_valid(model):
		return INF
	var meshes: Array = []
	nodes_of_type(model, "MeshInstance3D", meshes)
	var minimum_y := INF
	for mesh_value in meshes:
		var mesh: MeshInstance3D = mesh_value
		var box: AABB = mesh.get_aabb()
		for corner in range(8):
			minimum_y = minf(minimum_y, (mesh.global_transform * box.get_endpoint(corner)).y)
	return minimum_y

func set_locomotion(direction: Vector3, moving: bool) -> bool:
	if not is_instance_valid(player) or not direction.is_finite():
		return false
	var horizontal := Vector3(direction.x, 0.0, direction.z)
	if moving and horizontal.length_squared() < 0.000001:
		return false
	if horizontal.length_squared() >= 0.000001:
		look_at(global_position + horizontal.normalized(), Vector3.UP)
	var desired := "walk" if moving else "idle"
	if player.current_animation != desired or not player.is_playing():
		player.play(desired, 0.12)
	return true
