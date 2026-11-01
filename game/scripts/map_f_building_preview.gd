class_name MapFBuildingPreview
extends RefCounted

## Presentation-only identifiers for the 26 native LOD0 model renders.
## Invalid, empty or unsupported input stays null; never substitute a level.
const ROOT := "res://assets/ui/building_previews_r8/"
const LARGE_FAMILIES := {
	"COMMERCIAL_CENTER": "commerce", "ENERGY_CENTER": "energy",
	"RESEARCH_INSTITUTE": "research", "PARK": "park",
}
const FAMILY_LEVELS := {"commerce":5, "energy":5, "research":5, "park":5, "wuling":3, "valley":3}
const FAMILY_LABELS := {"commerce":"商业中心", "energy":"能源中心", "research":"研究所", "park":"公园", "wuling":"武陵据点", "valley":"谷地据点"}

static func descriptor(family: String, level: Variant) -> Variant:
	if not FAMILY_LEVELS.has(family) or not level is int: return null
	if level < 1 or level > int(FAMILY_LEVELS[family]): return null
	return {"family":family, "level":level}

static func for_large(building_type: String, level: Variant) -> Variant:
	return descriptor(str(LARGE_FAMILIES.get(building_type, "")), level)

static func for_standard(lot: Dictionary, level: Variant, candidate_region_presentation: bool) -> Variant:
	if str(lot.get("size", "")) != "STANDARD": return null
	var zone := str(lot.get("zone", ""))
	var visual_region := zone
	# Keep exactly the visual bridge's current/legacy split, including the
	# connector's legacy reversed mapping. The catalog region is not the model.
	if candidate_region_presentation or zone == "联络中枢":
		var center_value: Variant = lot.get("center", null)
		if not center_value is Array or center_value.size() != 3: return null
		var x: Variant = center_value[0]
		if not (x is int or x is float): return null
		if not is_finite(float(x)): return null
		if candidate_region_presentation:
			visual_region = "武陵" if float(x) < 0.0 else "四号谷地"
		else:
			visual_region = "四号谷地" if float(x) < 0.0 else "武陵"
	return descriptor(str({"武陵":"wuling", "四号谷地":"valley"}.get(visual_region, "")), level)

static func for_property(lot: Dictionary, building: Dictionary, candidate_region_presentation: bool) -> Variant:
	if building.is_empty() or not building.get("level", null) is int: return null
	var level: int = building["level"]
	if str(lot.get("size", "")) == "LARGE_TWO_TILE" and str(building.get("kind", "")) == "LARGE_SITE":
		return for_large(str(building.get("type", "")), level)
	if str(building.get("kind", "")) == "STANDARD_OUTPOST":
		return for_standard(lot, level, candidate_region_presentation)
	return null

static func path_for(value: Variant) -> String:
	if not value is Dictionary: return ""
	var valid: Variant = descriptor(str(value.get("family", "")), value.get("level", null))
	if valid == null: return ""
	return ROOT + "%s-L%d.png" % [str(valid.family), int(valid.level)]

static func texture_for(value: Variant) -> Texture2D:
	var path := path_for(value)
	if path.is_empty() or not ResourceLoader.exists(path, "Texture2D"): return null
	return load(path) as Texture2D

static func label_for(value: Variant) -> String:
	if path_for(value).is_empty(): return "外观资料不可用"
	return "%s · L%d" % [str(FAMILY_LABELS[value.family]), int(value.level)]
