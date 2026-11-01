extends RefCounted
## Complete perimeter tree/lamp objects only. No terrain, roads, property or rules.

const Waterfront = preload("res://scripts/map_f_western_waterfront.gd")
const CANDIDATES := "res://assets/scheme1_candidates/"
const ROOT_Y := -0.09
const PINE_FOOT_OFFSET := 0.00268071
const WEST_TREES := [
    "S1AK-multi-stem-purple-flowering-tree-native.glb",
    "S1AK-mixed-green-broadleaf-native.glb",
    "S1AJ-layered-pine-native.glb",
]
const EAST_TREES := [
    "S1AI-autumn-branch-tree-native.glb",
    "S1AJ-layered-pine-native.glb",
]
const LAMP := "S1AJ-gold-lamp-native.glb"

static func build(bridge: Node3D) -> void:
    if bridge == null or bridge.get_node_or_null("PerimeterGreenway") != null:
        return
    var root: Node3D = Node3D.new()
    root.name = "PerimeterGreenway"
    root.position = Vector3(0.0, ROOT_Y, 0.0)
    bridge.add_child(root)
    var path_material: Material = Waterfront.material(Color("bdb8a7"))
    # Author coordinates below are in bridge space. Convert Y into this root's
    # local coordinates so the final centres remain at Y=-0.0725.
    Waterfront.box(root, "NorthSolidGreenwayPath", Vector3(-3.0, -0.0725 - ROOT_Y, -22.3), Vector3(44.0, 0.035, 0.5), path_material)
    Waterfront.box(root, "SouthSolidGreenwayPath", Vector3(2.6, -0.0725 - ROOT_Y, 20.5), Vector3(55.0, 0.035, 0.5), path_material)
    _tree_band(root, "North", 16, -23.4, -22.75)
    _tree_band(root, "South", 20, 21.3, 21.35)
    # Final mutation after the complete source objects and paths have been added.
    # This is the existing project's static scenery batch entry point.
    var batches = load("res://scripts/map_f_static_scenery_batches.gd")
    batches.build(root)

static func _tree_band(root: Node3D, band: String, tree_count: int, tree_z: float, lamp_z: float) -> void:
    var east_index: int = 0
    for index in range(tree_count):
        if band == "North" and index in [11, 12]:
            continue # Author reservation for the complete northern substation.
        if band == "South" and index in [5, 6, 13, 16, 17]:
            continue # Complete stone gate, sluice machinery and boat-slip work bay.
        var x: float = -24.0 + float(index) * 2.8 + [-0.16, 0.22, -0.24, 0.10, 0.0][index % 5]
        var natural_z: float = tree_z + [-0.04, 0.05, 0.0, 0.03][index % 4]
        var filename: String
        if x < 0.0:
            filename = str(WEST_TREES[index % WEST_TREES.size()])
        else:
            filename = str(EAST_TREES[east_index % EAST_TREES.size()])
            east_index += 1
        if band == "North" and index in [7, 8]:
            # Preserve the selected full tree and relocate it to a gate flank.
            x = -6.7 if index == 7 else 0.7
            natural_z = -23.5
        var foot_offset: float = PINE_FOOT_OFFSET if filename == "S1AJ-layered-pine-native.glb" else 0.0
        var tree: Node3D = Waterfront.asset(root, CANDIDATES + filename, Vector3(x, foot_offset, natural_z), float(index) * 0.67, true)
        if tree != null:
            tree.name = "%sCompleteTree%02d" % [band, index]
        # One lamp at each fourth planting slot; landmark reservations stay clear.
        if (index + 1) % 4 == 0:
            var lamp_at := Vector3(x + 0.9, 0.0, lamp_z)
            if band == "North" and index == 7:
                lamp_at = Vector3(-6.7, 0.0, -21.1)
            var lamp: Node3D = Waterfront.asset(root, CANDIDATES + LAMP, lamp_at, 0.0, true)
            if lamp != null:
                lamp.name = "%sCompleteGoldLamp%02d" % [band, index]
