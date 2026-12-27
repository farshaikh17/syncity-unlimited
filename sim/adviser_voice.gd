class_name AdviserVoice
extends RefCounted
## Spoken lines for the advisers (data/adviser_lines.json): two lines of character for each problem or piece of good news.
## The numbers still come from Advisors. A screen that wants a voice calls lines_for() with an advice item.

const PATH: String = "res://data/adviser_lines.json"
## The game's problem names on the left, the line file's on the right.
const MATCH: Dictionary = {
	"debt": "bankruptcy_risk", "net_loss": "monthly_deficit", "net_gain": "healthy_surplus", "loans": "high_debt",
	"low_funds": "low_treasury", "service_cost_high": "overfunded_services",
	"police_coverage": "no_police_coverage", "fire_coverage": "no_fire_coverage", "burning": "active_fire",
	"fire_loss": "underfunded_fire", "crime_high": "high_crime", "safe": "very_low_crime",
	"health_coverage": "no_clinic_coverage", "school_coverage": "no_school_coverage", "low_health": "low_life_expectancy",
	"low_education": "low_education_level", "dirty_water": "water_quality_illness", "healthy": "healthy_neighborhoods",
	"slow_commute": "long_commute", "road_jam": "traffic_jam", "flowing": "smooth_traffic",
	"no_power": "unpowered_area", "no_water": "unwatered_area", "power_near_capacity": "low_power",
	"water_near_capacity": "low_water", "rubbish_pile": "piling_garbage", "rubbish_capacity": "waste_capacity_full",
	"connected": "steady_power_margin",
	"dirty_air_homes": "high_air_pollution", "air_pollution": "high_air_pollution", "no_park": "missing_parks",
	"clean_air": "clean_air", "abandoned": "abandoned_buildings", "demand_low": "growth_stalled", "balanced": "balanced_growth",
}

static var _by_id: Dictionary = {}


static func _load() -> void:
	if not _by_id.is_empty():
		return
	var file: FileAccess = FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		for part: String in ["problems", "praise"]:
			for e_v: Variant in (parsed as Dictionary).get(part, []) as Array:
				_by_id[str((e_v as Dictionary)["id"])] = e_v


## {"line1", "line2"} for an item from Advisors.advise(), or {} when there is nothing to say for it.
static func lines_for(item: Dictionary) -> Dictionary:
	_load()
	var e: Dictionary = _by_id.get(MATCH.get(str(item.get("problem", "")), ""), {}) as Dictionary
	if e.is_empty():
		return {}
	return {"line1": str(e["line1"]), "line2": str(e["line2"])}
