extends RefCounted

## Apply only to environment instances; never to roads, actors or properties.
## Natural scenery substitutions retain placement; simulation stays independent.
static func apply(root: Node) -> void:
	preload("res://scripts/map_f_nature_library.gd").apply(root)
	_disable_interaction(root)

static func _disable_interaction(root: Node) -> void:
	if root is CollisionObject3D:
		var collision := root as CollisionObject3D
		collision.collision_layer = 0
		collision.collision_mask = 0
		collision.input_ray_pickable = false
	if root is RigidBody3D:
		(root as RigidBody3D).freeze = true
	if root is Area3D:
		var area := root as Area3D
		area.monitoring = false
		area.monitorable = false
	if root is NavigationRegion3D:
		(root as NavigationRegion3D).enabled = false
	if root is NavigationLink3D:
		(root as NavigationLink3D).enabled = false
	if root is NavigationObstacle3D:
		(root as NavigationObstacle3D).avoidance_enabled = false
	for child: Node in root.get_children():
		_disable_interaction(child)
