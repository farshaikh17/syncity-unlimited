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
var group_happiness: Dictionary = {"children": 100, "adults": 100, "elderly": 100, "overall": 100}
var group_shortfalls: Dictionary = {"children": 0.0, "adults": 0.0, "elderly": 0.0}


func _init(cfg: Dictionary = {}) -> void:
	_cfg = (Tuning.load_from_file().get("aging", {}) as Dictionary).merged(cfg, true)


## Round cumulative shares to keep the exact headcount, including small households.
static func _split(count: int, adult_share: float, child_share: float) -> Dictionary:
	var adult_count: int = roundi(count * adult_share)
	var adult_and_child: int = roundi(count * (adult_share + child_share))
	return {"children": adult_and_child - adult_count, "adults": adult_count, "elderly": count - adult_and_child}


func split_residents(residents: int) -> Dictionary:
	return _split(residents, float(_cfg["initial_adult_share"]), float(_cfg["initial_child_share"]))


func newcomers(count: int, child_happy_score: float = -1.0) -> Dictionary:
	var c_share: float = float(_cfg["newcomer_child_share"])
	var a_share: float = float(_cfg["newcomer_adult_share"])
	if child_happy_score >= 0.0:
		var family_factor: float = clampf(lerpf(0.5, 1.4, child_happy_score / 100.0), 0.5, 1.5)
		c_share = clampf(c_share * family_factor, 0.05, 0.40)
		a_share = 1.0 - c_share
	return _split(count, a_share, c_share)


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
	calculate_group_happiness(world)
	var birth_rate: float = float(_cfg["birth_rate"])
	var child_to_adult: float = float(_cfg["child_to_adult"])
	var adult_to_elderly: float = float(_cfg["adult_to_elderly"])
	var health_effect: float = (0.5 - world.civics.health / 100.0) * float(_cfg["health_mortality_effect"]) if world.civics != null else 0.0
	var elderly_death_rate: float = float(_cfg["elderly_death_rate"]) * (1.0 + health_effect)
	var child_h: float = float(children_happiness())
	var birth_mod: float = clampf(lerpf(0.6, 1.35, child_h / 100.0), 0.5, 1.5)
	birth_rate *= birth_mod
	var elder_h: float = float(elderly_happiness())
	var elder_mortality_mod: float = clampf(lerpf(1.35, 0.70, elder_h / 100.0), 0.6, 1.5)
	elderly_death_rate *= elder_mortality_mod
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


func calculate_group_happiness(world: SimWorld, mix: Dictionary = {}) -> Dictionary:
	var use_mix: Dictionary = mix if not mix.is_empty() else city_mix()
	var total: int = headcount(use_mix)
	var shortfalls: Dictionary = {}
	if world != null and world.services != null and world.civics != null:
		var care: float = care_coverage(world, use_mix)
		shortfalls = needs(world, use_mix, care)
	group_shortfalls = shortfalls.duplicate()
	var base_rating: float = 55.0
	if world != null and world.civics != null:
		base_rating = clampf(world.civics.rating, 30.0, 95.0)
	for g: String in GROUPS:
		group_happiness[g] = happiness(base_rating, float(shortfalls.get(g, 0.0)))
	if total > 0:
		var w_sum: float = float(int(group_happiness["children"])) * int(use_mix.get("children", 0)) \
			+ float(int(group_happiness["adults"])) * int(use_mix.get("adults", 0)) \
			+ float(int(group_happiness["elderly"])) * int(use_mix.get("elderly", 0))
		group_happiness["overall"] = roundi(w_sum / float(total))
	else:
		group_happiness["overall"] = roundi((int(group_happiness["children"]) + int(group_happiness["adults"]) + int(group_happiness["elderly"])) / 3.0)
	return group_happiness.duplicate()


func get_group_happiness() -> Dictionary:
	return group_happiness.duplicate()


func children_happiness() -> int:
	return int(group_happiness.get("children", 100))


func adults_happiness() -> int:
	return int(group_happiness.get("adults", 100))


func elderly_happiness() -> int:
	return int(group_happiness.get("elderly", 100))


func overall_happiness() -> int:
	return int(group_happiness.get("overall", 100))


func growth_demand_factor() -> float:
	var h: float = float(overall_happiness())
	return clampf(lerpf(0.65, 1.30, h / 100.0), 0.60, 1.35)


func building_happiness(world: SimWorld, building_id: int) -> Dictionary:
	if world == null or not world.buildings.has(building_id):
		return group_happiness.duplicate()
	var b: Dictionary = world.buildings[building_id] as Dictionary
	var mix: Dictionary = ages.get(building_id, {}) as Dictionary
	var child_count: int = int(mix.get("children", 0))
	var adult_count: int = int(mix.get("adults", 0))
	var elder_count: int = int(mix.get("elderly", 0))
	var total: int = child_count + adult_count + elder_count
	if total <= 0:
		return group_happiness.duplicate()
	var o: Vector2i = b.get("origin", Vector2i.ZERO) as Vector2i
	var w: int = world.width
	var idx: int = o.y * w + o.x
	var edu_cover: float = 0.0
	var health_cover: float = 0.0
	var park_val: float = 0.0
	if world.coverage_education_layer != null and idx >= 0 and idx < world.coverage_education_layer.raw_floats().size():
		edu_cover = minf(1.0, world.coverage_education_layer.get_value(o.x, o.y) / 128.0)
	if world.coverage_health_layer != null and idx >= 0 and idx < world.coverage_health_layer.raw_floats().size():
		health_cover = minf(1.0, world.coverage_health_layer.get_value(o.x, o.y) / 128.0)
	if world.park_layer != null and idx >= 0 and idx < world.park_layer.raw_floats().size():
		park_val = minf(1.0, maxf(0.0, world.park_layer.get_value(o.x, o.y)) / 20.0)
	var services: ServicesSystem = world.services
	var civ_edu_cover: float = float(world.civics.cover.get("education", 0.0)) if world.civics != null else 0.0
	var civ_health_cover: float = float(world.civics.cover.get("health", 0.0)) if world.civics != null else 0.0
	var civ_park_cover: float = float(world.civics.cover.get("park", 0.0)) if world.civics != null else 0.0
	var funding_edu: float = world.budget.get_funding("education") if world.budget != null else 1.0
	var schools: float = _coverage(services.sum_bonus("school_places") * funding_edu, maxf(1.0, float(child_count))) if services != null else 0.0
	schools = minf(schools, maxf(edu_cover, civ_edu_cover))
	var play: float = _coverage(services.sum_bonus("child_play_places"), maxf(1.0, float(child_count) * float(_cfg.get("children_play_places_per_child", 0.25)))) if services != null else 0.0
	var unemp: float = float(b.get("unemployed_ratio", 0.0))
	var jobs: float = clampf(1.0 - unemp, 0.0, 1.0)
	var cheer: float = world.events.cheer if world.events != null else 0.0
	var leisure: float = _coverage(services.sum_bonus("adult_leisure_places"), maxf(1.0, float(adult_count) * float(_cfg.get("adult_leisure_places_per_adult", 0.1)))) if services != null else 0.0
	leisure = minf(1.0, leisure + _coverage(cheer, float(_cfg.get("event_cheer_for_full_leisure", 8.0))))
	var clinics: float = maxf(health_cover, civ_health_cover)
	var quiet_parks: float = maxf(park_val, civ_park_cover)
	var care: float = care_coverage(world, mix)
	var scale: float = clampf(inverse_lerp(float(_cfg.get("needs_start_population", 500)), float(_cfg.get("needs_full_population", 3000)), total_residents()), 0.0, 1.0)
	var c_shortfall: float = (1.0 - (schools + play) / 2.0) * scale if child_count > 0 else 0.0
	var a_shortfall: float = (1.0 - (jobs + leisure) / 2.0) * scale if adult_count > 0 else 0.0
	var el_shortfall: float = (1.0 - (clinics + quiet_parks + care) / 3.0) * scale if elder_count > 0 else 0.0
	var base_rating: float = clampf(world.civics.rating, 30.0, 95.0) if world.civics != null else 55.0
	var c_h: int = happiness(base_rating, c_shortfall)
	var a_h: int = happiness(base_rating, a_shortfall)
	var el_h: int = happiness(base_rating, el_shortfall)
	var ov: int = roundi((c_h * child_count + a_h * adult_count + el_h * elder_count) / float(total))
	return {"children": c_h, "adults": a_h, "elderly": el_h, "overall": ov}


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
