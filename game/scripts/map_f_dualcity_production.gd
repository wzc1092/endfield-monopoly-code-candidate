extends RefCounted

## Scenery is independent of property ownership and movement graph state.
const SCENERY_PATH := "res://assets/scheme1_candidates/S1-combined-nine-plus-al-r3-scenery.tscn"

static func install(bridge) -> void:
	load("res://scripts/scheme1_candidate_environment.gd").apply(bridge)
	load("res://scripts/scheme1_candidate_environment.gd").apply_z_coast(bridge)
	var earth: Dictionary = load("res://scripts/scheme1_ak_excavation.gd").apply(bridge, Vector2(-12.125, -17.75), true)
	load("res://scripts/scheme1_al_excavation.gd").apply(earth, Vector2(-33.1, -19.0))
	load("res://scripts/map_f_western_waterfront.gd").build(bridge, earth)
	load("res://scripts/map_f_west_mid_waterworks_connection.gd").build(bridge)
	load("res://scripts/map_f_west_small_tidal_gate_connection.gd").build(bridge)
	load("res://scripts/map_f_southern_waterworks.gd").build(bridge, earth)
	load("res://scripts/map_f_south_valve_sluice_connection.gd").build(bridge)
	load("res://scripts/map_f_south_wood_dock_connection.gd").build(bridge)
	load("res://scripts/map_f_south_equipment_pier_connection.gd").build(bridge)
	load("res://scripts/map_f_south_waterside_dressing_connection.gd").build(bridge)
	load("res://scripts/map_f_south_tree_islet_connection.gd").build(bridge)
	load("res://scripts/map_f_south_continuous_floodwall_connection.gd").build(bridge)
	load("res://scripts/map_f_south_west_wall_return_connection.gd").build(bridge)
	load("res://scripts/map_f_north_sunken_workshop_connection.gd").build(bridge, earth)
	load("res://scripts/map_f_industrial_quay.gd").build(bridge)
	load("res://scripts/map_f_east_drilling_service_connection.gd").build(bridge)
	load("res://scripts/map_f_quarry_service_connection.gd").build(bridge)
	load("res://scripts/map_f_perimeter_greenway.gd").build(bridge)
	load("res://scripts/map_f_northern_quarry.gd").build(bridge)
	load("res://scripts/map_f_northern_waterfront.gd").build(bridge, earth)
	load("res://scripts/map_f_nw_quay_connection.gd").build(bridge)
	load("res://scripts/map_f_nw_stone_pumphouse_connection.gd").build(bridge)
	load("res://scripts/map_f_north_quarry_transfer_connection.gd").build(bridge)
	load("res://scripts/map_f_north_quarry_west_connection.gd").build(bridge)
	load("res://scripts/map_f_southeast_rockshore.gd").build(bridge)
	load("res://scripts/map_f_ne_quay_pad.gd").build(bridge, earth)
	load("res://scripts/map_f_ne_headland.gd").build(bridge)
	load("res://scripts/map_f_ne_transfer_connection.gd").build(bridge)
	load("res://scripts/map_f_north_transfer_gallery_connection.gd").build(bridge)
	load("res://scripts/map_f_east_mid_transfer_connection.gd").build(bridge)
	load("res://scripts/map_f_east_continuous_gallery_connection.gd").build(bridge)
	load("res://scripts/map_f_sw_quay_connection.gd").build(bridge)
	load("res://scripts/map_f_sw_water_stairs_connection.gd").build(bridge)
	load("res://scripts/map_f_sw_hex_pavilion_connection.gd").build(bridge)
	load("res://scripts/map_f_sw_pavilion_garden_connection.gd").build(bridge)
	load("res://scripts/map_f_north_gate_connection.gd").build(bridge)
	load("res://scripts/map_f_north_garden_connection.gd").build(bridge)
	load("res://scripts/map_f_north_garden_planting_connection.gd").build(bridge)
	load("res://scripts/map_f_north_white_hall_connection.gd").build(bridge)
	load("res://scripts/map_f_north_pond_connection.gd").build(bridge)
	var scene := load(SCENERY_PATH) as PackedScene
	if scene != null:
		var scenery := scene.instantiate() as Node3D
		scenery.name = "DualCityProductionScenery"
		preload("res://scripts/map_f_industrial_style_iu28.gd").prepare_scenery(scenery)
		preload("res://scripts/map_f_scenery_runtime_boundary.gd").apply(scenery)
		bridge.add_child(scenery)
		preload("res://scripts/map_f_scenery_runtime_boundary.gd").apply(scenery)
		preload("res://scripts/scheme1_ak_candidate_water.gd").apply(scenery)
		scenery.set_meta("ground_r7_receipt", preload("res://scripts/map_f_ground_surface_r7.gd").apply(scenery))
		preload("res://scripts/map_f_static_scenery_batches.gd").build(scenery)
	var environment: Environment = bridge._base.get_node("Environment").environment
	environment.ambient_light_energy = 0.50
	environment.ambient_light_color = Color("cddce4")
	var key := bridge._base.get_node("KeyLight") as DirectionalLight3D
	key.light_energy = 0.60
	key.shadow_enabled = true
	preload("res://scripts/map_f_industrial_style_iu28.gd").build_shore_group(bridge)
	preload("res://scripts/map_f_compressed_reference_install_r8.gd").install(bridge)
	preload("res://scripts/map_f_landmarks_lm26.gd").build(bridge)
	preload("res://scripts/map_f_wuling_north_garden_lm28.gd").build(bridge)
