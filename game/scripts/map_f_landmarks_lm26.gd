extends RefCounted

## Approved P2.0 landmarks are scenery only, outside the existing batch scopes.
static func build(bridge: Node3D) -> void:
	var root: Node3D = Node3D.new()
	root.name = "WulingApprovedLandmarksLM26"
	_add_landmark(root, "res://assets/wuling_landmarks_lm26/sword_courtyard_p2.glb",
		"SwordCourtyard", Vector3(-23.75, -0.09, -11.25), Vector2(4.50, 4.50), PI)
	_add_landmark(root, "res://assets/wuling_landmarks_lm26/sandao_bell_p2.glb",
		"SandaoBell", Vector3(-18.625, -0.09, -11.875), Vector2(4.25, 3.25), PI)
	preload("res://scripts/map_f_scenery_runtime_boundary.gd").apply(root)
	bridge.add_child(root)

static func _add_landmark(root: Node3D, scene_path: String, landmark_name: String,
		anchor: Vector3, footprint: Vector2, yaw: float) -> void:
	var scene: PackedScene = load(scene_path) as PackedScene
	if scene == null:
		push_error("LM26 landmark scene could not be loaded: " + scene_path)
		return
	var landmark: Node3D = Node3D.new()
	landmark.name = landmark_name
	landmark.rotation.y = yaw
	var content: Node3D = scene.instantiate() as Node3D
	landmark.add_child(content)
	# Include the imported root and every descendant transform after facing north.
	var bounds: AABB = _mesh_bounds(landmark)
	if bounds.size.x <= 0.0 or bounds.size.z <= 0.0:
		push_error("LM26 landmark has no usable horizontal bounds: " + scene_path)
		landmark.free()
		return
	var fit: float = minf(footprint.x / bounds.size.x, footprint.y / bounds.size.z)
	var bottom_center: Vector3 = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	landmark.scale = Vector3.ONE * fit
	landmark.position = anchor - bottom_center * fit
	root.add_child(landmark)

## Bounds in parent_transform's coordinate space, including node.transform.
## Pass the node's parent global_transform to measure a placed world AABB.
static func _mesh_bounds(node: Node, parent_transform: Transform3D = Transform3D.IDENTITY) -> AABB:
	var transform: Transform3D = parent_transform
	if node is Node3D:
		transform = parent_transform * (node as Node3D).transform
	var bounds: AABB = AABB()
	var found: bool = false
	if node is MeshInstance3D:
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh != null:
			bounds = transform * instance.get_aabb()
			found = true
	for child: Node in node.get_children():
		var child_bounds: AABB = _mesh_bounds(child, transform)
		if not child_bounds.has_surface():
			continue
		bounds = bounds.merge(child_bounds) if found else child_bounds
		found = true
	return bounds
