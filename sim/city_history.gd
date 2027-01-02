class_name CityHistory
extends RefCounted
## Remembers the city month by month for the graphs, and its big moments for the timeline. Up to 100 years are kept.

const MAX_MONTHS: int = 1200
const MAX_EVENTS: int = 400
const PEOPLE_MARKS: Array[int] = [100, 500, 1000, 5000, 10000, 25000, 50000, 100000, 200000]
## key -> label and group for the graph screen.
const STATS: Dictionary = {
	"population": ["People", "People"],
	"workers": ["Workers", "People"],
	"unemployment": ["Out of work %", "People"],
	"education": ["Education", "People"],
	"health": ["Health", "People"],
	"rating": ["Your popularity", "People"],
	"happiness": ["Resident happiness", "People"],
	"jobs": ["Total jobs", "Work"],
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
	"traffic": ["Road load", "City"],
	"power_use": ["Power used", "City"],
	"water_use": ["Water used", "City"],
	"buildings": ["Buildings", "City"],
	"abandoned": ["Empty buildings", "City"],
}

var series: Dictionary = {} # stat -> PackedFloat32Array
var first_month: int = 0
## The guide stays skipped in this city until the player resumes or replays it.
var tutorial_skipped: bool = false
## Big moments, oldest first: {"month", "key", "text"}. A key is only ever recorded once.
var events: Array[Dictionary] = []
var seen: Dictionary = {} # key -> true
## False until the first look at a city, so a city saved before the timeline existed doesn't get old news dated today.
var watching: bool = false
## Presentation history: the actual ticker headlines the player was shown, newest added last.
var news: Array[Dictionary] = []
const MAX_NEWS: int = 60
const MAX_WARNINGS: int = 80
const NO_WARNING_TILE: Vector2i = Vector2i(-1, -1)
signal warning_recorded()
## Warning episodes and their real map locations are saved with this city.
var warnings: Array[Dictionary] = []
var active_warning_ids: Dictionary = {}
const MAX_MONTHLY_REPORTS: int = 24
signal monthly_report_ready(report: Dictionary)
## Screen-ready monthly reports (newest last), saved automatically with CityHistory.
var monthly_reports: Array[Dictionary] = []


func record_warning(month: int, id: String, title: String, text: String, tile: Vector2i = NO_WARNING_TILE, deduplicate: bool = true) -> bool:
	if deduplicate:
		for row: Dictionary in warnings:
			if int(row["month"]) == month and row["id"] == id and row["title"] == title and row["text"] == text and row["tile"] == tile:
				return false
	warnings.append({"month": month, "id": id, "title": title, "text": text, "tile": tile})
	if warnings.size() > MAX_WARNINGS:
		warnings.pop_front()
	warning_recorded.emit()
	return true


## Record each issue once until it actually clears, even across save/reload.
## Cash uses its own saved escalation levels and is handled separately.
func record_warning_episodes(month: int, rows: Array[Dictionary]) -> Array[Dictionary]:
	var current: Dictionary = {}
	var added: Array[Dictionary] = []
	for row: Dictionary in rows:
		var id: String = str(row["id"])
		if id in ["money", "debt"] or current.has(id):
			continue
		current[id] = true
		if not active_warning_ids.has(id):
			record_warning(month, id, str(row["title"]), str(row["text"]), row.get("tile", NO_WARNING_TILE), false)
			added.append(row)
	active_warning_ids = current
	return added


func record_news(month: int, text: String) -> void:
	if text.strip_edges().is_empty():
		return
	if not news.is_empty() and str(news.back()["text"]) == text and int(news.back()["month"]) == month:
		return
	news.append({"month": month, "text": text})
	if news.size() > MAX_NEWS:
		news.pop_front()


func _init() -> void:
	for key_v: Variant in STATS.keys():
		series[key_v] = PackedFloat32Array()


func size() -> int:
	return (series["population"] as PackedFloat32Array).size()


func record(world: SimWorld) -> void:
	# A city from an older save already has months behind it: what is true now is old news and gets no date.
	var old_city: bool = not watching and size() > 1
	watching = true
	_watch(world, -1 if old_city else world.month_count)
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
		"education": c.education, "health": c.health, "rating": c.rating, "happiness": resident_happiness(world),
		"jobs": d.jobs_c + d.jobs_i + d.landmark_jobs,
		"jobs_c": d.jobs_c, "jobs_i": d.jobs_i, "demand_r": d.bar_r * 100.0, "demand_c": d.bar_c * 100.0, "demand_i": d.bar_i * 100.0,
		"funds": world.funds, "net": world.budget.last_net, "taxes": world.budget.last_tax_income,
		"costs": world.budget.last_tax_income - world.budget.last_net,
		"land_value": c.avg_land_value, "crime": c.avg_crime, "air": c.avg_air, "garbage": c.garbage_made, "commute": c.avg_commute,
		"traffic": road_load(world),
		"power_use": power, "water_use": water, "buildings": world.buildings.size(), "abandoned": abandoned,
	}
	for key_v: Variant in STATS.keys():
		var arr: PackedFloat32Array = series.get(key_v, PackedFloat32Array()) as PackedFloat32Array
		arr.append(float(values[key_v]))
		if arr.size() > MAX_MONTHS:
			arr.remove_at(0)
		series[key_v] = arr
	first_month = world.month_count - size() + 1
	var report: Dictionary = MonthlyReport.build(world, self)
	monthly_reports.append(report)
	if monthly_reports.size() > MAX_MONTHLY_REPORTS:
		monthly_reports.pop_front()
	monthly_report_ready.emit(report)


func latest_monthly_report() -> Dictionary:
	return monthly_reports.back() if not monthly_reports.is_empty() else {}


func get_monthly_report(month: int) -> Dictionary:
	for row: Dictionary in monthly_reports:
		if int(row.get("month", -1)) == month:
			return row
	return {}


func get_monthly_reports(limit: int = 0) -> Array[Dictionary]:
	if limit <= 0 or limit >= monthly_reports.size():
		return monthly_reports.duplicate()
	return monthly_reports.slice(monthly_reports.size() - limit, monthly_reports.size())


## Use the same score as City Hall's age-group happiness, weighted by the
## number of residents in each group. Before anyone moves in, the simulation
## has just the baseline rating (zero age-need shortfall).
static func resident_happiness(world: SimWorld) -> float:
	var mix: Dictionary = world.aging.city_mix()
	var people: int = AgingSystem.headcount(mix)
	if people == 0:
		return world.aging.happiness(world.civics.rating, 0.0)
	var total: float = 0.0
	for group: String in AgingSystem.GROUPS:
		total += int(mix[group]) * world.aging.happiness(world.civics.rating, float(world.civics.age_need_shortfalls.get(group, 0.0)))
	return total / people


## Percentage of network road capacity used by the latest counted traffic.
## Weight by road length so splitting a road into edges doesn't alter the result.
## Includes quiet roads, permits over 100% for an overloaded network.
static func road_load(world: SimWorld) -> float:
	var graph: RoadGraph = world.road_graph
	var trips: float = 0.0
	var capacity: float = 0.0
	var per_trip: float = float((world.tuning.get("traffic", {}) as Dictionary).get("load_per_trip", 1.0))
	for edge: Dictionary in graph.edges:
		var cap: float = float(edge.get("capacity", 0.0)) * graph.capacity_mult
		if cap <= 0.0:
			continue
		var length: int = maxi(1, (edge["tiles"] as Array).size() - 1)
		capacity += cap * length
		trips += maxf(0.0, float(world.traffic.edge_volumes.get(int(edge["id"]), 0.0))) * per_trip * length
	return 100.0 * trips / capacity if capacity > 0.0 else 0.0


## The first recorded month of the returned series, including newly introduced
## stats in older saves. No zeroes or invented history are backfilled.
func first_month_for(stat: String, months: int = 0) -> int:
	return first_month + size() - get_last(stat, months).size()


## The last months of one stat (0 = everything).
func get_last(stat: String, months: int = 0) -> PackedFloat32Array:
	var arr: PackedFloat32Array = series.get(stat, PackedFloat32Array()) as PackedFloat32Array
	return arr if months <= 0 or arr.size() <= months else arr.slice(arr.size() - months)


func _watch(world: SimWorld, month: int) -> void:
	for mark: int in PEOPLE_MARKS:
		if world.demand_model.pop_total >= mark:
			_note("people:%d" % mark, "%s people live here" % UiTheme.number(mark), month)
	for m: Dictionary in world.milestones.milestones:
		if world.milestones.unlocked_milestones.has(str(m.get("id", ""))) and int(m.get("population", 0)) > 0:
			_note("milestone:%s" % m["id"], "Became a %s" % str(m.get("name", m["id"])), month)
	for d: Dictionary in world.wide.disasters.history:
		var lost: int = int(d.get("lost", 0))
		_note("disaster:%s:%d" % [d.get("kind", ""), int(d.get("month", 0))], "%s: %d building%s lost" % [str(d.get("name", "Disaster")), lost, "" if lost == 1 else "s"], month)
	if not world.neighbours.connected.is_empty():
		_note("neighbour", "First road to a neighbouring city", month)
	for id: String in MegaProjects.ids(world):
		if MegaProjects.finished(world, id):
			_note("project:%s" % id, "Finished the %s" % str(world.services.get_def(id).get("name", id)), month)
	if world.budget.months_in_bankruptcy == 1:
		_note("debt:%d" % world.month_count, "The city could not pay its debts", month)


## Events without a date (month -1) are only remembered, never shown.
func _note(key: String, text: String, month: int) -> void:
	if seen.has(key):
		return
	seen[key] = true
	if month < 0:
		return
	events.append({"month": month, "key": key, "text": text})
	if events.size() > MAX_EVENTS:
		events.pop_front()
