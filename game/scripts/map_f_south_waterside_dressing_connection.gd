extends RefCounted

## Complete waterside details do not write road, ownership or actor state.
const SCENE := preload("res://assets/environment/south_waterside_dressing/south_waterside_dressing.tscn")

static func _detail(parent: Node3D, at: Vector3, variant: int, yaw: float) -> void:
	var item := SCENE.instantiate() as Node3D
	item.set("variant",variant)
	item.position = at
	item.rotation.y = yaw
	parent.add_child(item)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(item)

static func build(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "SouthWatersideDressing"
	bridge.add_child(root)
	var helper = preload("res://scripts/map_f_western_waterfront.gd")
	var sand: Material = helper.material(Color("9f9c80"))
	var positions: Array[Vector2] = [Vector2(-21,22.2),Vector2(-13,22.5),Vector2(-3,22.3),Vector2(3,22.8),Vector2(7,22.2),Vector2(16,22.8),Vector2(24.5,22.1)]
	for i in range(positions.size()):
		var at: Vector2 = positions[i]
		helper.box(root,"CompleteSandBearing%02d" % i,Vector3(at.x,-.85,at.y),Vector3(1.25,.14,.90),sand)
		_detail(root,Vector3(at.x,-.09,at.y),0,float(i)*.47)
	for at: Vector2 in [Vector2(26.1,21.2),Vector2(26.1,22.2),Vector2(-26.1,23.0)]:
		_detail(root,Vector3(at.x,-.09,at.y),1,at.y*.17)
	for at: Vector2 in [Vector2(26.0,20.9),Vector2(26.0,23.2),Vector2(-26.1,22.0),Vector2(-26.1,23.8)]:
		_detail(root,Vector3(at.x,-.09,at.y),2,at.y*.29)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
