class_name CivicsSystem
extends RefCounted
## How people are doing: garbage, health, education, dirty water, and what they think of the mayor. Updated once a month.

const DEFAULT_PATH: String = "res://data/civics.json"
const COARSE: int = 4

var cfg: Dictionary = {}
var education: float = 25.0 # 0..100
var health: float = 50.0 # 0..100
var rating: float = 55.0 # 0..100, what people think of you
var garbage_made: float = 0.0
var garbage_capacity: float = 0.0
var garbage_pile: float = 0.0
## 0 = clean streets, 1 = the city is buried in rubbish.
var garbage_stress: float = 0.0
## How much rubbish each landfill currently holds, service id -> amount. Old saves start empty.
var landfill_fill: Dictionary = {}
## How full each landfill is, 0..1, refreshed every month. service id -> fraction.
var landfill_fullness: Dictionary = {}
var dirty_water: float = 0.0 # 0..1, share of the tap water that is polluted
## Sewage made this month, in the same units as water used, and the treatment capacity that cleans it.
var sewage_made: float = 0.0
var sewage_capacity: float = 0.0
## True when the city is past the small-town exemption and its treatment capacity is exceeded.
var sewage_warning: bool = false
var avg_crime: float = 0.0
var avg_air: float = 0.0
var avg_land_value: float = 64.0
var avg_commute: float = 0.0
var seats: Dictionary = {} # "high_places", "college_places", "hospital_places" -> int
## Reasons behind the rating: name -> points, best and worst shown to the player.
var opinions: Dictionary = {}
## Share of people reached by each service, 0..1.
var cover: Dictionary = {"education": 0.0, "health": 0.0, "park": 0.0}
var water_pollution: GridLayer


func _init(p_width: int, p_height: int, path: String = DEFAULT_PATH) -> void:
	water_pollution = GridLayer.new(ceili(float(p_width) / COARSE), ceili(float(p_height) / COARSE), GridLayer.DataType.FLOAT, 0.0)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open civics data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		cfg = ModLoader.changed("civics", parsed) as Dictionary
	education = float(_part("education").get("start", 25.0))
	health = float(_part("health").get("start", 50.0))
	rating = float(_part("rating").get("start", 55.0))


func _part(key: String) -> Dictionary:
	return cfg.get(key, {}) as Dictionary


func get_part(key: String) -> Dictionary:
	return _part(key)


func life_expectancy() -> float:
	return 48.0 + health * 0.38


## Educated people work in cleaner factories, so smoke per job falls.
func industry_smoke(world: SimWorld) -> float:
	var modern: float = clampf((education - 40.0) / 100.0 * 0.6 + world.policies.points("high_tech"), 0.0, 0.7)
	return (1.0 - modern) * world.policies.factor("pollution")


func water_pollution_at(x: int, y: int) -> float:
	return water_pollution.get_value(clampi(x / COARSE, 0, water_pollution.width - 1), clampi(y / COARSE, 0, water_pollution.height - 1))


func step_month(world: SimWorld) -> void:
	measure(world)
	step_environment(world)
	step_people(world)


func step_environment(world: SimWorld) -> void:
	_step_garbage(world, float(world.demand_model.pop_total))
	_step_dirty_water(world, float(world.demand_model.pop_total))


func step_people(world: SimWorld) -> void:
	world.housing.step(world)
	world.slums.step(world)
	var pop: float = float(world.demand_model.pop_total)
	seats = world.services.count_places(world.budget)
	var edu: Dictionary = _part("education")
	var edu_target: float = float(cover["education"]) * float(edu.get("local_weight", 50.0))
	edu_target += _share("high_places", pop * float(edu.get("high_share", 0.09))) * float(edu.get("high_weight", 30.0))
	edu_target += _share("college_places", pop * float(edu.get("college_share", 0.05))) * float(edu.get("college_weight", 20.0))
	edu_target += world.policies.points("education") + world.services.sum_bonus("education_bonus")
	education = move_toward(education, clampf(edu_target, 0.0, 100.0), float(edu.get("monthly_change", 1.2)))

	var hc: Dictionary = _part("health")
	var health_target: float = float(hc.get("base", 15.0)) + float(cover["health"]) * float(hc.get("local_weight", 65.0))
	health_target += _share("hospital_places", pop * float(hc.get("hospital_share", 0.1))) * float(hc.get("hospital_weight", 25.0))
	health_target += world.policies.points("health") + world.services.sum_bonus("health_bonus") - avg_air * float(hc.get("air_penalty", 0.35))
	health_target -= dirty_water * float(hc.get("water_penalty", 30.0)) + garbage_stress * float(hc.get("garbage_penalty", 15.0))
	if sewage_warning:
		health_target -= float(world.tuning.get("sewage", {}).get("health_penalty", 12.0))
	health_target -= world.housing.share() * float(hc.get("homeless_penalty", 100.0))
	# A hamlet lives healthily enough without its own clinic.
	health_target = lerpf(60.0, health_target, clampf(pop / 400.0, 0.0, 1.0))
	health = move_toward(health, clampf(health_target, 0.0, 100.0), float(hc.get("monthly_change", 2.0)))
	_step_rating(world, pop, float(cover["park"]))


func _share(kind: String, wanted: float) -> float:
	return clampf(float(int(seats.get(kind, 0))) / maxf(1.0, wanted), 0.0, 1.0)


## City averages, weighted by how many people live in each building.
func measure(world: SimWorld) -> void:
	var people: float = 0.0
	var edu: float = 0.0
	var hea: float = 0.0
	var park: float = 0.0
	var crime: float = 0.0
	var air: float = 0.0
	var land: float = 0.0
	var commute: float = 0.0
	var commuters: float = 0.0
	var w: int = world.width
	var ce: PackedFloat32Array = world.coverage_education_layer.raw_floats()
	var ch: PackedFloat32Array = world.coverage_health_layer.raw_floats()
	var pk: PackedFloat32Array = world.park_layer.raw_floats()
	var cr: PackedFloat32Array = world.crime_layer.raw_floats()
	var po: PackedFloat32Array = world.pollution_air_layer.raw_floats()
	var lv: PackedFloat32Array = world.land_value_layer.raw_floats()
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var n: float = float(int(b["residents"]))
		if n <= 0.0 or bool(b["abandoned"]):
			continue
		var o: Vector2i = b["origin"] as Vector2i
		var i: int = o.y * w + o.x
		people += n
		# Half coverage is already good service.
		edu += n * minf(1.0, ce[i] / 128.0)
		hea += n * minf(1.0, ch[i] / 128.0)
		park += n * minf(1.0, maxf(0.0, pk[i]) / 20.0)
		crime += n * cr[i]
		air += n * po[i]
		land += n * lv[i]
		var mins: float = float(b.get("last_commute_minutes", INF))
		if mins < INF:
			commute += n * mins
			commuters += n
	var d: float = maxf(1.0, people)
	avg_crime = crime / d
	avg_air = air / d + world.wide.air_drift
	avg_land_value = land / d if people > 0.0 else 64.0
	avg_commute = commute / maxf(1.0, commuters)
	cover = {"education": edu / d, "health": hea / d, "park": park / d}


func _step_garbage(world: SimWorld, pop: float) -> void:
	var g: Dictionary = _part("garbage")
	garbage_made = pop * float(g.get("per_resident", 0.011)) + float(world.demand_model.jobs_c) * float(g.get("per_job_c", 0.012)) + float(world.demand_model.jobs_i) * float(g.get("per_job_i", 0.03))
	garbage_made *= world.policies.factor("garbage")
	var funding: float = world.budget.get_funding("garbage")
	garbage_capacity = (world.services.sum_bonus("garbage") + world.utilities.sum_field("garbage")) * funding + float(world.neighbours.units("export_garbage"))
	# A small town takes its own rubbish away; that help stays the same while the city grows.
	var self_help: float = float(g.get("free_until_population", 500)) * float(g.get("per_resident", 0.011)) * 1.5
	# Landfills collect and store rubbish up to their fill capacity; recycling centres and
	# waste-to-energy plants remove it without landfill. When "running out" is switched off,
	# landfills keep removing rubbish as before but never fill up.
	var landfill_sum: float = _landfill_garbage_sum(world) * funding
	var removal: float
	var store: float = 0.0
	if world.options.resources_run_out:
		removal = garbage_capacity - landfill_sum
		store = landfill_sum
	else:
		removal = garbage_capacity
	var total_removal: float = removal + store + self_help
	var collected: float = min(garbage_made, total_removal)
	garbage_pile = maxf(0.0, garbage_pile + garbage_made - collected)
	# Processing, export and self-help are dealt with first; the rest goes into landfill storage.
	var processed: float = min(collected, removal + self_help)
	var landfilled: float = collected - processed
	var remaining: float = landfilled
	if world.options.resources_run_out:
		for s in _landfills(world):
			var sid: int = int(s["id"])
			var def: Dictionary = world.services.get_def(str(s["def_id"]))
			var cap: float = float(def.get("fill_capacity", 0.0))
			var space: float = cap - float(landfill_fill.get(sid, 0.0))
			if space <= 0.0:
				continue
			var take: float = min(space, remaining)
			landfill_fill[sid] = float(landfill_fill.get(sid, 0.0)) + take
			remaining -= take
			if remaining <= 0.0:
				break
	garbage_pile = maxf(0.0, garbage_pile + remaining)
	var full: float = maxf(5.0, garbage_made * float(g.get("pile_full_months", 6.0)))
	garbage_pile = minf(garbage_pile, full * 1.5)
	garbage_stress = clampf(garbage_pile / full, 0.0, 1.0)
	_landfill_fullness(world)


## All landfill services that are built and not broken or unfinished.
func _landfills(world: SimWorld) -> Array:
	var out: Array = []
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["def_id"]) == "landfill" and not s.has("broken") and not s.has("unfinished"):
			out.append(s)
	return out


## Sum of the `garbage` field of every built landfill, before funding.
func _landfill_garbage_sum(world: SimWorld) -> float:
	var total: float = 0.0
	var def: Dictionary = world.services.get_def("landfill")
	var per: float = float(def.get("garbage", 0.0))
	for s in _landfills(world):
		total += per
	return total


## Reworks landfill_fullness from the current fills.
func _landfill_fullness(world: SimWorld) -> void:
	landfill_fullness.clear()
	for s in _landfills(world):
		var sid: int = int(s["id"])
		var def: Dictionary = world.services.get_def(str(s["def_id"]))
		var cap: float = float(def.get("fill_capacity", 0.0))
		landfill_fullness[sid] = clampf(float(landfill_fill.get(sid, 0.0)) / maxf(1.0, cap), 0.0, 1.0)


func _step_dirty_water(world: SimWorld, pop: float) -> void:
	var c: Dictionary = _part("water_pollution")
	var f: PackedFloat32Array = water_pollution.raw_floats()
	var cw: int = water_pollution.width
	var policy: float = world.policies.factor("water_pollution")
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b["zone_cat"]) != Zones.Category.INDUSTRIAL or bool(b["abandoned"]):
			continue
		var kind: String = DemandModel.kind_of(b, Zones.Category.INDUSTRIAL)
		if kind == "high_tech" or (int(b["density"]) < 2 and kind != "farming"):
			continue
		var o: Vector2i = b["origin"] as Vector2i
		if kind == "farming":
			f[(o.y / COARSE) * cw + o.x / COARSE] += float(c.get("farming", 3.0)) * policy
			continue
		f[(o.y / COARSE) * cw + o.x / COARSE] += float(c.get("industry_medium" if int(b["density"]) == 2 else "industry_high", 7.0)) * policy
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["def_id"]) == "landfill":
			var o: Vector2i = s["origin"] as Vector2i
			f[(o.y / COARSE) * cw + o.x / COARSE] += float(c.get("landfill", 10.0))
	# A sewage outlet pollutes the water around it.
	for u_v: Variant in world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		if str(u["kind"]) == "outlet":
			var o: Vector2i = u["origin"] as Vector2i
			f[(o.y / COARSE) * cw + o.x / COARSE] += float(c.get("outlet_pollution", 12.0)) * policy
	water_pollution.blend_diffuse(0.45, float(c.get("decay", 0.12)))

	var made: float = 0.0
	var dirty: float = 0.0
	for u_v: Variant in world.utilities.utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		if str(u["kind"]) == "water_source":
			var o: Vector2i = u["origin"] as Vector2i
			made += float(int(u["capacity"]))
			dirty += float(int(u["capacity"])) * clampf(water_pollution_at(o.x, o.y) / 40.0, 0.0, 1.0)
	# Sewage from the people themselves matters once a city is large.
	var sewage: float = clampf(pop / 1000.0 * float(c.get("sewage_per_1000", 0.8)) / 20.0, 0.0, 0.5)
	var cleaned: float = clampf((world.utilities.sum_flag("cleans") * 15000.0 + world.utilities.sum_field("clean_people")) * world.budget.get_funding("water") / maxf(1.0, pop), 0.0, 1.0)
	dirty_water = clampf(dirty / maxf(1.0, made) + sewage, 0.0, 1.0) * (1.0 - cleaned)
	# Sewage: every occupied building makes sewage in the units of water it uses.
	sewage_made = 0.0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)) or int(b.get("residents", 0)) <= 0:
			continue
		sewage_made += float(int(b.get("water_use", 1)))
	# Treatment capacity, shared like water capacity.
	sewage_capacity = world.utilities.sum_flag("cleans_sewage") * 1600.0 * world.budget.get_funding("water")
	# A small town manages its own sewage; the warning and penalty start once the city is bigger.
	var s_cfg: Dictionary = world.tuning.get("sewage", {}) as Dictionary
	var exempt: float = float(s_cfg.get("free_until_population", 2000.0))
	sewage_warning = pop > exempt and sewage_made > sewage_capacity


func _step_rating(world: SimWorld, pop: float, park_cover: float) -> void:
	var jobless: float = float(world.traffic.unemployed_workers) / float(maxi(1, world.traffic.total_workers))
	var tax: float = 0.0
	for tier: int in range(1, 4):
		tax += world.demand_model.get_tax_rate(Zones.Category.RESIDENTIAL, tier) / 3.0
	opinions = {
		"Health care": (health - 50.0) * 0.28,
		"Schools": (education - 35.0) * 0.18,
		"Parks": (park_cover - 0.35) * 16.0,
		"Crime": clampf(38.0 - avg_crime, -40.0, 20.0) * 0.4,
		"Clean air": 4.0 - avg_air * 0.35,
		"Finding work": 5.0 - maxf(0.0, jobless - 0.06) * 90.0,
		"Taxes": (9.0 - tax) * 2.4,
		"Rubbish": -garbage_stress * 22.0,
		"Tap water": -dirty_water * 14.0,
		"Journey to work": clampf((4.5 - avg_commute) * 1.6, -9.0, 3.6),
		"City rules": world.policies.points("rating"),
		"City finances": -12.0 if world.funds < 0 else 2.0,
		"City loans": -4.0 * float(maxi(0, world.budget.loans.size() - 1)),
	}
	var homes: HousingSystem = world.housing
	if homes.homeless > 0:
		opinions["Homeless people"] = -minf(15.0, homes.share() * 150.0)
	if homes.crowded > 0:
		opinions["Cramped homes"] = -10.0 * float(homes.crowded) / float(maxi(1, homes.housed))
	if world.events.cheer > 0.0:
		opinions["Events"] = world.events.cheer
	var target: float = 52.0
	for v: Variant in opinions.values():
		target += float(v)
	# In the first months there is little to judge yet.
	target = lerpf(55.0, target, clampf(pop / 500.0, 0.0, 1.0))
	rating = move_toward(rating, clampf(target, 0.0, 100.0), float(_part("rating").get("monthly_change", 3.0)))


## Name of the rating, for the top bar.
static func rating_word(value: float) -> String:
	if value >= 80.0:
		return "Loved"
	if value >= 65.0:
		return "Popular"
	if value >= 45.0:
		return "Fine"
	return "Unpopular" if value >= 28.0 else "Hated"
