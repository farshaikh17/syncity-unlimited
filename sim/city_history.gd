class_name CityHistory
extends RefCounted
## Remembers the city month by month for the graphs. Up to 100 years are kept.

const MAX_MONTHS: int = 1200
## key -> label and group for the graph screen.
const STATS: Dictionary = {
	"population": ["People", "People"],
	"workers": ["Workers", "People"],
	"unemployment": ["Out of work %", "People"],
	"education": ["Education", "People"],
	"health": ["Health", "People"],
	"rating": ["Your popularity", "People"],
	"jobs_c": ["Shop and office jobs", "Work"],
	"jobs_i": ["Industry jobs", "Work"],
	"demand_r": ["Wish for homes", "Work"],
	"demand_c": ["Wish for shops", "Work"],
	"demand_i": ["Wish for industry", "Work"],
	"funds": ["Money", "Money"],
	"net": ["Result per month", "Money"],
	"taxes": ["Taxes", "Money"],
	"costs": ["Running costs", "Money"],
	"land_value": ["Land value", "City"],
	"crime": ["Crime", "City"],
	"air": ["Air pollution", "City"],
	"garbage": ["Garbage", "City"],
	"commute": ["Minutes to work", "City"],
	"power_use": ["Power used", "City"],
	"water_use": ["Water used", "City"],
	"buildings": ["Buildings", "City"],
	"abandoned": ["Empty buildings", "City"],
}

var series: Dictionary = {} # stat -> PackedFloat32Array
var first_month: int = 0


func _init() -> void:
	for key_v: Variant in STATS.keys():
		series[key_v] = PackedFloat32Array()


func size() -> int:
	return (series["population"] as PackedFloat32Array).size()


func record(world: SimWorld) -> void:
	var d: DemandModel = world.demand_model
	var c: CivicsSystem = world.civics
	var abandoned: int = 0
	var power: int = 0
	var water: int = 0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		abandoned += 1 if bool(b["abandoned"]) else 0
		power += int(b["power_use"])
		water += int(b["water_use"])
	var workers: int = world.traffic.total_workers
	var values: Dictionary = {
		"population": d.pop_total, "workers": workers,
		"unemployment": 100.0 * float(world.traffic.unemployed_workers) / float(maxi(1, workers)),
		"education": c.education, "health": c.health, "rating": c.rating,
		"jobs_c": d.jobs_c, "jobs_i": d.jobs_i, "demand_r": d.bar_r * 100.0, "demand_c": d.bar_c * 100.0, "demand_i": d.bar_i * 100.0,
		"funds": world.funds, "net": world.budget.last_net, "taxes": world.budget.last_tax_income,
		"costs": world.budget.last_tax_income - world.budget.last_net,
		"land_value": c.avg_land_value, "crime": c.avg_crime, "air": c.avg_air, "garbage": c.garbage_made, "commute": c.avg_commute,
		"power_use": power, "water_use": water, "buildings": world.buildings.size(), "abandoned": abandoned,
	}
	for key_v: Variant in STATS.keys():
		var arr: PackedFloat32Array = series.get(key_v, PackedFloat32Array()) as PackedFloat32Array
		arr.append(float(values[key_v]))
		if arr.size() > MAX_MONTHS:
			arr.remove_at(0)
		series[key_v] = arr
	first_month = world.month_count - size() + 1


## The last months of one stat (0 = everything).
func get_last(stat: String, months: int = 0) -> PackedFloat32Array:
	var arr: PackedFloat32Array = series.get(stat, PackedFloat32Array()) as PackedFloat32Array
	return arr if months <= 0 or arr.size() <= months else arr.slice(arr.size() - months)
