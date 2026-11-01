extends RefCounted

## Visual-only industrial palette and explicit scenery substitutions, before batching.
const ASSETS := "res://assets/environment/industrial_iu28/"
const NATIVE_DIRECTORIES := ["east_transfer_pair","east_arched_repairs","east_low_gallery","east_lifting_tower","industrial_quay_crane","industrial_quay_props","valley_conveyor","east_continuous_gallery","east_drilling_service_group","east_mid_transfer","quarry_service_yard","north_quarry_transfer","north_transfer_gallery","north_sunken_workshop","north_quarry_west","ne_quarry_hoist","ne_transfer_plant","se_equipment_platform","se_platform_transfer","quarry_workshops"]
const ROLES := {"_wall":"shell","_white":"shell","_pale":"shell","_cladding":"shell","_blue":"shell","_steel":"frame","_metal":"frame","_teal":"frame","_rust":"frame","_dark":"core","_roof":"core","_edge":"trim","_concrete":"concrete","_yellow":"yellow","_door":"yellow"}
const COLORS := {"shell":"dbe2df","frame":"465e58","core":"29383d","trim":"b8c7c4","concrete":"aab5ae","yellow":"e6bc3f"}
const S1Z_SUPPRESS := [1,2,3,4,6,8,12,14,16,20,26,27,28,29,31,33,34,35,36,37,38,41,44,45,46,51,52,54,55,56,57,62,63,64,65,70,71,74,75,76,77,85,90,92,94,96,97,99,100,101,102,104,106]
static var _materials: Dictionary = {}

static func surface(role: String) -> StandardMaterial3D:
	if _materials.has(role): return _materials[role]
	var material := StandardMaterial3D.new()
	material.resource_name = "IU28_" + role
	material.albedo_color = Color(COLORS[role])
	material.roughness = 0.52 if role == "shell" else 0.70
	material.metallic = 0.22 if role == "shell" else 0.38
	if role == "concrete":
		material.roughness = 0.92
		material.metallic = 0.0
	_materials[role] = material
	return material

static func apply_native(instance: Node3D, path: String) -> void:
	var family: String = path.get_base_dir().get_file()
	if family == "industrial_iu28":
		instance.set_meta("industrial_iu28_asset",path.get_file().get_basename())
	if family not in NATIVE_DIRECTORIES: return
	var remap: Dictionary = {}
	for property in instance.get_property_list():
		var property_name: String = str(property.name)
		if not ROLES.has(property_name): continue
		var value = instance.get(property_name)
		if value is StandardMaterial3D:
			remap[value.get_instance_id()] = surface(ROLES[property_name])
	var changed: int = 0
	for mesh: MeshInstance3D in instance.find_children("*","MeshInstance3D",true,false):
		var label: String = str(mesh.get_meta("ground_authored_name",mesh.name))
		var old: Material = mesh.material_override
		if old != null and remap.has(old.get_instance_id()):
			mesh.material_override = remap[old.get_instance_id()]
			changed += 1
		# Authored enclosure panels remain pale even when the old asset shared steel.
		if label.contains("Cladding") or label.contains("SideWall") or label.contains("ClosedRoomEnd") or label.contains("CabinWall") or label.contains("RoofHalf") or label.contains("RoofSlab") or label.contains("FullTowerFeedDuct") or label.contains("ClosedGalleryEnd"):
			mesh.material_override = surface("shell")
		elif family == "east_low_gallery":
			if label.contains("Concrete"): mesh.material_override = surface("concrete")
			elif label.contains("Seam") or label.contains("Flange"): mesh.material_override = surface("yellow")
			elif label.contains("Roof"): mesh.material_override = surface("shell")
			else: mesh.material_override = surface("frame")
	instance.set_meta("industrial_iu28_palette",{"family":family,"remapped":changed})

static func _model(parent: Node3D, id: String, label: String, at: Vector3, size: float = 1.0, yaw: float = 0.0) -> Node3D:
	var node: Node3D = (load(ASSETS+id+".glb") as PackedScene).instantiate()
	node.name = label
	node.position = at
	node.scale = Vector3.ONE*size
	node.rotation.y = yaw
	node.set_meta("industrial_iu28_asset",id)
	parent.add_child(node)
	return node

static func thermal_group() -> Node3D:
	var root := Node3D.new()
	root.name = "IU28ThermalGroup"
	for x in [-0.84,0.84]:
		_model(root,"thermal_bank","ThermalBank_"+str(x),Vector3(x,0,0))
	return root

static func prepare_scenery(scenery: Node3D) -> void:
	var coast: Node3D = scenery.find_child("ZEasternCoast",true,false) as Node3D
	assert(coast != null)
	var source: Node3D = coast.get_node("S1Z-water-separated-valid/ROOT")
	for index in S1Z_SUPPRESS:
		var original: Node3D = source.get_node("tripo_part_%d"%index)
		original.hide()
		original.set_meta("iu28_replaced_industrial",true)
	coast.set_meta("industrial_iu28_suppressed",S1Z_SUPPRESS.size())
	var yard: Node3D = scenery.find_child("AFIndustrialYard",true,false) as Node3D
	assert(yard != null)
	for name in ["workshop-tall","workshop-side","loading-canopy","utility-box"]:
		yard.get_node(name).hide()
	_model(yard,"service_cabin","IU28ServiceCabin",Vector3(19.99,-0.09,1.0))
	_model(yard,"thermal_bank","IU28YardThermal",Vector3(24.76,-0.09,1.1))
	_model(yard,"shredder","IU28YardShredder",Vector3(22.3,-0.09,2.4))
	_model(yard,"power_pylon","IU28YardPower",Vector3(25.7,-0.09,3.1),0.65)
	_model(yard,"low_conveyor","IU28YardConveyor",Vector3(24.44,-0.09,2.4),0.65)

static func platform_machines(parent: Node3D) -> void:
	# Authored deck top is exactly Y1.60; intact four feet/columns/rails stay.
	_model(parent,"shredder","IU28PlatformShredder",Vector3(-0.65,1.60,-0.12),0.50)
	_model(parent,"refinery","IU28PlatformRefinery",Vector3(0.60,1.60,-0.12),0.65)

static func build_shore_group(bridge: Node3D) -> void:
	var root := Node3D.new()
	root.name = "IndustrialShoreIU28"
	bridge.add_child(root)
	# Inboard edge of the old source; source shoreline and its open water remain.
	_model(root,"shredder","IU28EastShredder",Vector3(35.0,-0.09,6.0),0.65,-PI/2)
	preload("res://scripts/map_f_scenery_runtime_boundary.gd").apply(root)
	preload("res://scripts/map_f_static_scenery_batches.gd").build(root)
