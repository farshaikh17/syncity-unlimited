class_name AgingSystem
extends RefCounted
## People are born, grow up and grow old. Each residential building tracks its
## population in three groups: children, adults, elderly. Numbers only, never
## individual people, so the system stays cheap for 200,000 people.

const GROUPS: Array[String] = ["children", "adults", "elderly"]

var ages: Dictionary = {} # building id -> counts by age group
var _cfg: Dictionary
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var deaths_last: int = 0


func _init(cfg: Dictionary = {}) -> void:
	_cfg = (Tuning.load_from_file().get("aging", {}) as Dictionary).merged(cfg, true)


## Round cumulative shares to keep the exact headcount, including small households.
static func _split(count: int, adult_share: float, child_share: float) -> Dictionary:
	var adult_count: int = roundi(count * adult_share)
	var adult_and_child: int = roundi(count * (adult_share + child_share))
	return {"children": adult_and_child - adult_count, "adults": adult_count, "elderly": count - adult_and_child}


func split_residents(residents: int) -> Dictionary:
	return _split(residents, float(_cfg["initial_adult_share"]), float(_cfg["initial_child_share"]))


func newcomers(count: int) -> Dictionary:
	return _split(count, float(_cfg["newcomer_adult_share"]), float(_cfg["newcomer_child_share"]))


func register_building(building_id: int, residents: int) -> void:
	if not ages.has(building_id):
		ages[building_id] = split_residents(residents)


func set_mix(building: Dictionary, mix: Dictionary) -> void:
	ages[int(building["id"])] = mix
	building["residents"] = headcount(mix)


func remove_building(building_id: int) -> void:
	ages.erase(building_id)


func vacate(building: Dictionary) -> void:
	if int(building["zone_cat"]) == Zones.Category.RESIDENTIAL:
		remove_building(int(building["id"]))
		building["residents"] = 0


func children(building_id: int) -> int:
	return int((ages.get(building_id, {}) as Dictionary).get("children", 0))


func adults(building_id: int) -> int:
	return int((ages.get(building_id, {}) as Dictionary).get("adults", 0))


func elderly(building_id: int) -> int:
	return int((ages.get(building_id, {}) as Dictionary).get("elderly", 0))


static func add_mix(target: Dictionary, source: Dictionary) -> void:
	for group: String in GROUPS:
		target[group] = int(target.get(group, 0)) + int(source.get(group, 0))


static func headcount(mix: Dictionary) -> int:
	return int(mix.get("children", 0)) + int(mix.get("adults", 0)) + int(mix.get("elderly", 0))


func city_mix() -> Dictionary:
	var totals: Dictionary = {"children": 0, "adults": 0, "elderly": 0}
	for mix: Dictionary in ages.values():
		add_mix(totals, mix)
	return totals


func total_residents() -> int:
	return headcount(city_mix())


func total_adults() -> int:
	return int(city_mix()["adults"])


func workers(adult_count: int) -> int:
	return roundi(adult_count * float(_cfg["adult_workforce_share"]))


func workers_at(building: Dictionary, tuning: Dictionary) -> int:
	var id: int = int(building.get("id", -1))
	if ages.has(id):
		return workers(adults(id))
	# Synthetic buildings and external callers may supply only the aggregate headcount.
	return roundi(int(building.get("residents", 0)) * float(tuning.get("demand", {}).get("workers_per_resident", 1.0)))


## One month of aging: births, children become adults, adults become elderly,
## elderly die. Returns the number of births and deaths this month.
func step_month(world: SimWorld, month: int = -1) -> Dictionary:
	_rng.seed = hash([world.seed_value, world.month_count if month < 0 else month])
	var birth_rate: float = float(_cfg["birth_rate"])
	var child_to_adult: float = float(_cfg["child_to_adult"])
	var adult_to_elderly: float = float(_cfg["adult_to_elderly"])
	var health_effect: float = (0.5 - world.civics.health / 100.0) * float(_cfg["health_mortality_effect"])
	var elderly_death_rate: float = float(_cfg["elderly_death_rate"]) * (1.0 + health_effect)
	var workers_changed: bool = false
	var births: int = 0
	var deaths: int = 0
	var building_ids: Array = ages.keys()
	building_ids.sort()
	for bid_v: Variant in building_ids:
		var bid: int = int(bid_v)
		var a: Dictionary = ages[bid] as Dictionary
		if not world.buildings.has(bid) or bool(world.buildings[bid].get("abandoned", false)):
			ages.erase(bid)
			continue
		var c: int = int(a.get("children", 0))
		var ad: int = int(a.get("adults", 0))
		var el: int = int(a.get("elderly", 0))
		# Births from adults.
		var new_born: int = 0
		if ad > 0:
			new_born = int(float(ad) * birth_rate / 100.0)
			if _rng.randf() < float(ad) * birth_rate / 100.0 - float(new_born):
				new_born += 1
		births += new_born
		c += new_born
		# Children become adults.
		var grow_up: int = int(float(c) * child_to_adult / 100.0)
		if _rng.randf() < float(c) * child_to_adult / 100.0 - float(grow_up):
			grow_up += 1
		c -= grow_up
		ad += grow_up
		# Adults become elderly.
		var age_up: int = int(float(ad) * adult_to_elderly / 100.0)
		if _rng.randf() < float(ad) * adult_to_elderly / 100.0 - float(age_up):
			age_up += 1
		ad -= age_up
		el += age_up
		# Elderly die.
		var pass_on: int = int(float(el) * elderly_death_rate / 100.0)
		if _rng.randf() < float(el) * elderly_death_rate / 100.0 - float(pass_on):
			pass_on += 1
		deaths += pass_on
		el -= pass_on
		a["children"] = c
		workers_changed = workers_changed or workers(int(a["adults"])) != workers(ad)
		a["adults"] = ad
		a["elderly"] = el
		world.buildings[bid]["residents"] = c + ad + el
	deaths_last = deaths
	if births > 0 or deaths > 0:
		world.services.dirty = true
	if workers_changed:
		world.traffic.dirty = true
	return {"births": births, "deaths": deaths, "workers_changed": workers_changed}


func add_newcomers(building_id: int, count: int) -> void:
	if count > 0:
		register_building(building_id, 0)
		add_mix(ages[building_id], newcomers(count))


## The share of older residents who can get a care place, once the city can build them.
func care_coverage(world: SimWorld, mix: Dictionary) -> float:
	var wanted: float = int(mix["elderly"]) * float(_cfg["elderly_care_share"])
	if wanted <= 0.0 or headcount(mix) < int(_cfg["elderly_care_start_population"]):
		return 1.0
	return _coverage(world.services.sum_bonus("elderly_places") * world.budget.get_funding("health"), wanted)


func high_school_demand(children_count: int) -> float:
	return children_count * float(_cfg["high_school_child_share"])


func needs(world: SimWorld, mix: Dictionary, care: float) -> Dictionary:
	var child_count: int = int(mix["children"])
	var adult_count: int = int(mix["adults"])
	var elder_count: int = int(mix["elderly"])
	var services: ServicesSystem = world.services
	var schools: float = _coverage(services.sum_bonus("school_places") * world.budget.get_funding("education"), child_count)
	schools = minf(schools, float(world.civics.cover["education"]))
	var play: float = _coverage(services.sum_bonus("child_play_places"), child_count * float(_cfg["children_play_places_per_child"]))
	var jobs: float = 1.0 - _coverage(world.traffic.unemployed_workers, world.traffic.total_workers) if world.traffic.total_workers > 0 else 1.0
	var leisure: float = _coverage(services.sum_bonus("adult_leisure_places"), adult_count * float(_cfg["adult_leisure_places_per_adult"]))
	leisure = minf(1.0, leisure + _coverage(world.events.cheer, float(_cfg["event_cheer_for_full_leisure"])))
	var clinics: float = float(world.civics.cover["health"])
	var quiet_parks: float = _coverage(services.sum_bonus("quiet_park_places"), elder_count * float(_cfg["quiet_park_places_per_elder"]))
	quiet_parks = minf(quiet_parks, float(world.civics.cover["park"]))
	var scale: float = clampf(inverse_lerp(float(_cfg["needs_start_population"]), float(_cfg["needs_full_population"]), headcount(mix)), 0.0, 1.0)
	return {
		"children": (1.0 - (schools + play) / 2.0) * scale if child_count > 0 else 0.0,
		"adults": (1.0 - (jobs + leisure) / 2.0) * scale if adult_count > 0 else 0.0,
		"elderly": (1.0 - (clinics + quiet_parks + care) / 3.0) * scale if elder_count > 0 else 0.0,
	}


func happiness(rating: float, shortfall: float) -> int:
	return roundi(clampf(rating - shortfall * float(_cfg["happiness_penalty"]), 0.0, 100.0))


func rating_penalty(mix: Dictionary, shortfalls: Dictionary) -> float:
	var unmet: float = 0.0
	for group: String in GROUPS:
		unmet += int(mix[group]) * float(shortfalls[group])
	return float(_cfg["rating_penalty"]) * unmet / maxi(1, headcount(mix))


func care_health_bonus(mix: Dictionary, care: float) -> float:
	if int(mix["elderly"]) == 0 or headcount(mix) < int(_cfg["elderly_care_start_population"]):
		return 0.0
	return care * float(_cfg["care_health_bonus"])


func needs_warning(shortfalls: Dictionary) -> String:
	var worst: String = ""
	var above: float = 1.0 - float(_cfg["needs_warning_below"])
	for group: String in GROUPS:
		var shortfall: float = float(shortfalls.get(group, 0.0))
		if shortfall > above:
			above = shortfall
			worst = group
	return worst


static func _coverage(supply: float, wanted: float) -> float:
	return clampf(supply / wanted, 0.0, 1.0) if wanted > 0.0 else 1.0


func restore_homes(buildings: Dictionary, saved: Dictionary, registry: BuildingRegistry) -> void:
	for building: Dictionary in buildings.values():
		if int(building["zone_cat"]) != Zones.Category.RESIDENTIAL:
			continue
		var id: int = int(building["id"])
		var residents: int = int(building.get("residents", 0))
		var def: Dictionary = registry.get_def(str(building.get("def_id", "")))
		if not building.has("resident_capacity"):
			building["resident_capacity"] = int(def.get("residents", residents))
		if bool(building.get("abandoned", false)):
			vacate(building)
			continue
		var mix: Dictionary = saved.get(id, saved.get(str(id), {})) as Dictionary
		if mix.is_empty():
			register_building(id, residents)
		else:
			set_mix(building, mix.duplicate())
	# Keep the order the city was saved in (a home that emptied and filled again sits at the end), so a reload is the same city.
	var ordered: Dictionary = {}
	for key: Variant in saved.keys():
		var home: int = int(key)
		if ages.has(home):
			ordered[home] = ages[home]
	for home_v: Variant in ages.keys():
		if not ordered.has(home_v):
			ordered[home_v] = ages[home_v]
	ages = ordered

