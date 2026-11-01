extends RefCounted

## One final static-scenery pass. Original resources and nodes are retained.
const Batches = preload("res://scripts/map_f_compressed_reference_batches_r8.gd")
const META := "compressed_reference_r8c_install"
const SCOPES := ["AM_AN_WesternWaterfront", "NorthwestQuayConnection", "SoutheastRockshoreTransition", "DualCityProductionScenery"]

static func install(bridge: Node3D) -> Dictionary:
	if bridge.has_meta(META): return bridge.get_meta(META)
	var started := Time.get_ticks_msec()
	var receipt := {"status": "SKIPPED", "instances": 0, "batches": 0, "builds": [], "baseline": {}, "elapsed_ms": 0, "validation": "Each batch is native-audited before originals are hidden. Whole-scene audit is a separate controller acceptance step."}
	for path: String in SCOPES:
		if not bridge.get_node_or_null(path) is Node3D:
			receipt["reason"] = "missing_scenery:" + path
			return _finish(bridge, receipt, started)
	var baseline: Dictionary = Batches.prepare_baseline(bridge)
	receipt.baseline = baseline.get("public", {})
	if receipt.baseline.get("status", "") != "PREPARED" or int(receipt.baseline.get("accepted", 0)) <= 0:
		receipt["reason"] = "no_qualified_source_baseline"
		return _finish(bridge, receipt, started)
	for path: String in SCOPES:
		var result: Dictionary = Batches.build(bridge.get_node(path) as Node3D, baseline)
		receipt.builds.append({"scope": path, "receipt": result})
		if result.get("status", "") != "BUILT":
			receipt["reason"] = "build_rejected:" + path
			receipt["restore"] = Batches.restore(bridge)
			receipt.status = "RESTORED_AFTER_REJECTION" if receipt.restore.get("status", "") == "RESTORED" and int(receipt.restore.get("remaining_batches", -1)) == 0 else "RESTORE_FAILED"
			return _finish(bridge, receipt, started)
		receipt.instances += int(result.get("instances", 0))
		receipt.batches += int(result.get("batches", 0))
	receipt.status = "APPLIED" if int(receipt.instances) > 0 and int(receipt.batches) > 0 else "SKIPPED_NO_ELIGIBLE_GROUPS"
	return _finish(bridge, receipt, started)

static func _finish(bridge: Node3D, receipt: Dictionary, started: int) -> Dictionary:
	receipt.elapsed_ms = Time.get_ticks_msec() - started
	bridge.set_meta(META, receipt)
	print("R8C_STATIC_BATCHES " + JSON.stringify({"status": receipt.status, "instances": receipt.instances, "batches": receipt.batches, "elapsed_ms": receipt.elapsed_ms}))
	return receipt
