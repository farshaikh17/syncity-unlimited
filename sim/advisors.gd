class_name Advisors
extends RefCounted
## Seven advisors who each watch real numbers from the city and give specific advice.
## Every piece of advice carries a place on the map, so the player can click to see it. No generic tips.
## The judging rules live in sim/ so they can be unit-tested; names and faces are kept.

enum Id { FINANCE, SAFETY, HEALTH, TRANSPORT, UTILITIES, ENVIRONMENT, PLANNING }
## 0 = all is well, 1 = worth knowing, 2 = needs attention soon, 3 = urgent
enum Severity { GOOD, INFO, WARN, URGENT }

const NAMES: Array[String] = ["Marta Okafor", "Chief Daniel Reyes", "Dr. Priya Raman", "Tomas Lindqvist", "Hana Watanabe", "Ibrahim Haddad", "Elena Rossi"]
const TITLES: Array[String] = ["Finance", "Safety", "Health and Education", "Transport", "Utilities", "Environment", "City Planning"]
## A coverage value above this counts as "served".
const COVERED: float = 12.0
const NO_PLACE: Vector2i = Vector2i(-1, -1)
## Between problems that are equally bad, what the mayor should look at first.
const FIRST_TO_FIX: Array[int] = [Id.UTILITIES, Id.FINANCE, Id.SAFETY, Id.PLANNING, Id.TRANSPORT, Id.HEALTH, Id.ENVIRONMENT]
## How many things the mayor's advisor names at once.
const NEXT_STEPS: int = 3
## An unsolved problem escalates one severity level after this many open months.
const PROBLEM_ESCALATE_MONTHS: int = 2
## Default proposal limit: at most one interruption per this many game months (urgent proposals excepted).
const PROPOSAL_MONTH_GAP: int = 2

## The stat each advisor pushes hardest (its agenda). Advisors can disagree.
const AGENDA: Array[String] = ["money", "safety", "health", "roads", "power", "parks", "growth"]

## Numbers for advisers, mirrored in data/civics.json under "advisers".
const HIRE_COST: int = 2000
## A bribe costs this share of the full price, quicker and quieter, but it risks a scandal.
const BRIBE_DISCOUNT: float = 0.60
## How many points a bribe can cost the mayor's rating when a scandal breaks.
const BRIBE_SCANDAL_DROP: int = 10
## Rewarding an adviser lifts its loyalty this much (0..100).
const REWARD_LOYALTY_GAIN: int = 5

var cfg: Dictionary = {}

func _init() -> void:
	var path: String = "res://data/civics.json"
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file != null:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			cfg = (parsed as Dictionary).get("advisers", {}) as Dictionary
	if cfg.has("hire_cost"):
		pass  # adviser numbers are documented in data/civics.json under "advisers"; defaults above apply

## All advice for the city right now, grouped by advisor, most urgent first inside each.
## The buildings are looked at once, in one loop, so this stays cheap in a city of thousands of buildings.
static func advise(w: SimWorld) -> Array[Dictionary]:
	var s: Dictionary = _scan(w)
	var out: Array[Dictionary] = []
	out.append_array(_finance(w))
	out.append_array(_safety(w, s))
	out.append_array(_health(w, s))
	out.append_array(_transport(w, s))
	out.append_array(_utilities(w, s))
	out.append_array(_environment(w, s))
	out.append_array(_planning(w, s))
	out.append_array(_heritage(w))
	# The adviser's own two spoken lines ride along, for the screen to show ({} when there are none).
	for item: Dictionary in out:
		item["voice"] = AdviserVoice.lines_for(item)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["advisor"]) != int(b["advisor"]):
			return int(a["advisor"]) < int(b["advisor"])
		return int(a["severity"]) > int(b["severity"]))
	return out

## One pass over all buildings, collecting every count and "first example" the advisors need.
static func _scan(w: SimWorld) -> Dictionary:
	var s: Dictionary = {
		"total": 0, "homes": 0,
		"police_out": 0, "police_tile": NO_PLACE, "fire_out": 0, "fire_tile": NO_PLACE,
		"health_out": 0, "health_tile": NO_PLACE, "school_out": 0, "school_tile": NO_PLACE,
		"no_power": 0, "no_power_tile": NO_PLACE, "no_water": 0, "no_water_tile": NO_PLACE,
		"abandoned": 0, "abandoned_tile": NO_PLACE,
		"crime_peak": 0.0, "crime_tile": NO_PLACE, "air_peak": 0.0, "air_tile": NO_PLACE, "dirty_homes": 0,
		"commuters": 0, "commute_sum": 0.0, "commute_worst": 0.0, "commute_tile": NO_PLACE,
		"unreached_water": 0, "burning": 0,
	}
	var police: PackedFloat32Array = w.coverage_police_layer.raw_floats()
	var fire: PackedFloat32Array = w.coverage_fire_layer.raw_floats()
	var health: PackedFloat32Array = w.coverage_health_layer.raw_floats()
	var school: PackedFloat32Array = w.coverage_education_layer.raw_floats()
	var crime: PackedFloat32Array = w.crime_layer.raw_floats()
	var air: PackedFloat32Array = w.pollution_air_layer.raw_floats()
	var width: int = w.width
	# Plain variables, because writing into the dictionary for each of thousands of buildings takes most of the time.
	var total: int = 0
	var homes: int = 0
	var commuters: int = 0
	var commute_sum: float = 0.0
	var commute_worst: float = 0.0
	var commute_tile: Vector2i = NO_PLACE
	var crime_peak: float = 0.0
	var crime_tile: Vector2i = NO_PLACE
	var air_peak: float = 0.0
	var air_tile: Vector2i = NO_PLACE
	var dirty_homes: int = 0
	for b_v: Variant in w.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var o: Vector2i = b["origin"]
		var i: int = o.y * width + o.x
		var is_home: bool = b.get("zone_cat", 0) == Zones.Category.RESIDENTIAL
		if b.get("abandoned", false):
			_count(s, "abandoned", "abandoned_tile", o)
		else:
			total += 1
			if police[i] < COVERED:
				_count(s, "police_out", "police_tile", o)
			if fire[i] < COVERED:
				_count(s, "fire_out", "fire_tile", o)
			if is_home:
				homes += 1
				if health[i] < COVERED:
					_count(s, "health_out", "health_tile", o)
				if school[i] < COVERED:
					_count(s, "school_out", "school_tile", o)
				var m: float = b.get("last_commute_minutes", 0.0)
				# Homes without any reachable job have an endless journey; they are counted under jobs, not here.
				if m > 0.0 and m != INF:
					commuters += 1
					commute_sum += m
					if m > commute_worst:
						commute_worst = m
						commute_tile = o
		if not b.get("has_power", true):
			_count(s, "no_power", "no_power_tile", o)
		if not b.get("has_water", true) and int(b.get("density", 1)) >= 2:
			_count(s, "no_water", "no_water_tile", o)
		if crime[i] > crime_peak:
			crime_peak = crime[i]
			crime_tile = o
		var dirt: float = air[i]
		if dirt > air_peak:
			air_peak = dirt
			air_tile = o
		if is_home and dirt > 30.0:
			dirty_homes += 1
	s["total"] = total
	s["homes"] = homes
	s["commuters"] = commuters
	s["commute_sum"] = commute_sum
	s["commute_worst"] = commute_worst
	s["commute_tile"] = commute_tile
	s["crime_peak"] = crime_peak
	s["crime_tile"] = crime_tile
	s["air_peak"] = air_peak
	s["air_tile"] = air_tile
	s["dirty_homes"] = dirty_homes
	s["burning"] = w.fires.burning.size()
	return s

static func _count(s: Dictionary, count_key: String, tile_key: String, o: Vector2i) -> void:
	s[count_key] = int(s[count_key]) + 1
	if (s[tile_key] as Vector2i) == NO_PLACE:
		s[tile_key] = o

## Why zoned land stays empty, when a road, power or water is what is missing.
static func _stalled(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dark: int = 0
	var dark_tile: Vector2i = NO_PLACE
	var dry: int = 0
	var dry_tile: Vector2i = NO_PLACE
	for lot_v: Variant in w.lot_subdivider.lots.values():
		var lot: Dictionary = lot_v as Dictionary
		if int(lot.get("building_id", -1)) >= 0:
			continue
		var o: Vector2i = lot["origin"] as Vector2i
		if not w.lot_has_power(o):
			dark += 1
			dark_tile = o if dark_tile == NO_PLACE else dark_tile
		elif Zones.density_of(int(lot.get("zone_type", 0))) >= 2 and not w.lot_has_water(o):
			dry += 1
			dry_tile = o if dry_tile == NO_PLACE else dry_tile
	if dark > 0:
		out.append(_item(Id.PLANNING, Severity.WARN, "%d zoned plot%s empty because no power reaches them. Connect them to a power plant." % [dark, " stays" if dark == 1 else "s stay"], dark_tile, "road", "no_power_plots"))
	if dry > 0:
		out.append(_item(Id.PLANNING, Severity.WARN, "%d zoned plot%s empty because medium and large buildings need water. Add a water tower or pump." % [dry, " stays" if dry == 1 else "s stay"], dry_tile, "road", "no_water_plots"))
	# Plots only exist beside a road, so zones painted away from every road make none at all.
	if w.lot_subdivider.lots.is_empty() and w.buildings.is_empty():
		for y: int in range(w.height):
			for x: int in range(w.width):
				if int(w.zone_layer.get_value(x, y)) != Zones.Type.NONE:
					out.append(_item(Id.PLANNING, Severity.WARN, "Your zones are not beside a road, so nothing can be built there. Lay a road along them.", Vector2i(x, y), "road", "zones_no_road"))
					return out
	return out

## Worst severity of one advisor, which sets the mood of the portrait.
static func mood_of(advice: Array[Dictionary], advisor: int) -> int:
	var worst: int = Severity.GOOD
	for a: Dictionary in advice:
		if int(a["advisor"]) == advisor:
			worst = maxi(worst, int(a["severity"]))
	return worst

## What to do next, the most pressing first, taken from everything the advisors say. Good news is left out.
static func next_steps(advice: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = actionable(advice)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["severity"]) != int(b["severity"]):
			return int(a["severity"]) > int(b["severity"])
		return FIRST_TO_FIX.find(int(a["advisor"])) < FIRST_TO_FIX.find(int(b["advisor"])))
	return out.slice(0, NEXT_STEPS)


static func actionable(advice: Array[Dictionary]) -> Array[Dictionary]:
	return advice.filter(func(a: Dictionary) -> bool: return int(a["severity"]) > Severity.GOOD)

static func _item(advisor: int, severity: int, text: String, tile: Vector2i = NO_PLACE, tool: String = "", problem: String = "") -> Dictionary:
	return {"advisor": advisor, "severity": severity, "text": text, "tile": tile, "tool": tool, "problem": problem}

static func _money(v: int) -> String:
	## Sim-only formatting: no UI dependency.
	var neg: bool = v < 0
	var n: int = abs(v)
	var parts: Array[String] = []
	while n >= 1000:
		parts.append(",%03d" % [n % 1000])
		n /= 1000
	var s: String = str(n)
	for p: String in parts:
		s = s + p
	if neg:
		s = "-" + s
	return "$" + s

static func _finance(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var b: BudgetSystem = w.budget
	var upkeep: int = b.last_road_upkeep + b.last_utility_upkeep + b.last_service_upkeep
	if w.funds < 0:
		out.append(_item(Id.FINANCE, Severity.URGENT, "We are %s in debt. Last month we earned %s and spent %s. %s" % [_money(-w.funds), _money(b.last_tax_income), _money(upkeep), _best_way_out(w)], NO_PLACE, "budget", "debt"))
	elif b.last_net < 0:
		var months: int = b.cash_months(w)
		var runway: String = "cash may run out in about %d months" % months if months >= 0 else "the 12-month forecast does not run out of cash"
		out.append(_item(Id.FINANCE, Severity.URGENT if months >= 0 and months < 6 else Severity.WARN, "We lost %s last month; %s. Roads cost %s, power and water %s, services %s. %s See City Hall Money for more ways out." % [_money(-b.last_net), runway, _money(b.last_road_upkeep), _money(b.last_utility_upkeep), _money(b.last_service_upkeep), _best_way_out(w)], NO_PLACE, "budget", "net_loss"))
	elif w.demand_model.pop_total > 0:
		out.append(_item(Id.FINANCE, Severity.GOOD if b.last_net > 0 else Severity.INFO, "We gain %s a month: %s in taxes against %s running costs." % [_money(b.last_net), _money(b.last_tax_income), _money(upkeep)], NO_PLACE, "budget", "net_gain"))
	if not b.loans.is_empty():
		var owed: int = 0
		for l: Dictionary in b.loans:
			owed += int(l.get("monthly", 0)) * int(l.get("months_left", 0))
		out.append(_item(Id.FINANCE, Severity.INFO, "We have %d loan%s and still owe about %s, paying %s a month. Pay them down when money is plentiful." % [b.loans.size(), "" if b.loans.size() == 1 else "s", _money(owed), _money(b.last_loan_cost)], NO_PLACE, "budget", "loans"))
	elif w.funds < 3000 and w.funds >= 0 and b.last_net <= 0:
		out.append(_item(Id.FINANCE, Severity.INFO, "The bank is nearly empty. A loan of %s keeps building going, but costs %d%% extra over ten years." % [_money(BudgetSystem.LOAN_SIZES[0]), roundi(BudgetSystem.LOAN_INTEREST * 100.0)], NO_PLACE, "budget", "low_funds"))
	if upkeep > 0 and b.last_service_upkeep * 100 / maxi(1, upkeep) > 55 and w.demand_model.pop_total < 300:
		out.append(_item(Id.FINANCE, Severity.INFO, "Services take %d%% of our running costs for only %d people. Build them as the city grows, not before." % [b.last_service_upkeep * 100 / upkeep, w.demand_model.pop_total], NO_PLACE, "budget", "service_cost_high"))
	return out

## The one change that helps the money most, worked out by DebtWarning. Only the two things the player can really do are
## put in front of it: cutting what services get, and raising taxes.
static func _best_way_out(w: SimWorld) -> String:
	var b: BudgetSystem = w.budget
	var report: Dictionary = DebtWarning.evaluate({
		"cash": w.funds,
		"tax_revenue": b.last_tax_income,
		"services_cost": b.last_service_upkeep,
		"tax_rate_pct": w.demand_model.get_tax_rate(Zones.Category.RESIDENTIAL, 1),
	})
	return "Best first step: %s" % str(report["best_help"])


static func _safety(w: SimWorld, s: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var total: int = int(s["total"])
	if total == 0:
		return out
	if int(s["police_out"]) * 100 > total * 20 and total >= 10:
		out.append(_item(Id.SAFETY, Severity.WARN, "%d of %d buildings are out of reach of a police station. Crime grows there. Build a station beside a road near the one I marked." % [int(s["police_out"]), total], s["police_tile"] as Vector2i, "police_station", "police_coverage"))
	if int(s["fire_out"]) * 100 > total * 20 and total >= 10:
		out.append(_item(Id.SAFETY, Severity.WARN, "%d of %d buildings are out of reach of a fire station. A fire there would burn freely." % [int(s["fire_out"]), total], s["fire_tile"] as Vector2i, "fire_station", "fire_coverage"))
	var burning: int = int(s["burning"])
	if burning > 0:
		var engines: int = w.fires.engines(w)
		out.append(_item(Id.SAFETY, Severity.URGENT, "%d building%s on fire right now, and we have %d fire engine%s. Build another fire station near the flames, or the fire will spread." % [burning, " is" if burning == 1 else "s are", engines, "" if engines == 1 else "s"], _first_fire_tile(w), "fire_station", "burning"))
	elif w.fires.lost_total > 0 and w.fires.lost_total >= w.fires.saved_total:
		out.append(_item(Id.SAFETY, Severity.INFO, "Fires have cost us %d buildings against %d saved. More engines and stations closer to the buildings would turn that round." % [w.fires.lost_total, w.fires.saved_total], NO_PLACE, "fire_station", "fire_loss"))
	var peak: float = float(s["crime_peak"])
	if peak > 60.0:
		out.append(_item(Id.SAFETY, Severity.WARN if peak < 80.0 else Severity.URGENT, "Crime is highest near the spot I marked, at %d out of 100. Police stations and fewer run-down blocks bring it down." % roundi(peak), s["crime_tile"] as Vector2i, "police_station", "crime_high"))
	if out.is_empty():
		out.append(_item(Id.SAFETY, Severity.GOOD, "Police and fire stations cover %d%% of the city. The streets are quiet." % [100 - int(s["police_out"]) * 100 / maxi(1, total)], NO_PLACE, "", "safe"))
	return out

static func _first_fire_tile(w: SimWorld) -> Vector2i:
	for f_v: Variant in w.fires.burning.values():
		return (f_v as Dictionary)["origin"] as Vector2i
	return NO_PLACE

static func _health(w: SimWorld, s: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pop: int = w.demand_model.pop_total
	if pop < 60:
		return out
	var homes: int = int(s["homes"])
	var c: CivicsSystem = w.civics
	if homes > 0 and int(s["health_out"]) * 100 > homes * 25:
		out.append(_item(Id.HEALTH, Severity.WARN, "%d of %d homes are far from a clinic. Build one near the homes I marked." % [int(s["health_out"]), homes], s["health_tile"] as Vector2i, "health_clinic", "health_coverage"))
	if homes > 0 and int(s["school_out"]) * 100 > homes * 25:
		out.append(_item(Id.HEALTH, Severity.WARN, "%d of %d homes have no school nearby, so the young leave school early. Build one near the homes I marked." % [int(s["school_out"]), homes], s["school_tile"] as Vector2i, "elementary_school", "school_coverage"))
	if c.health < 45.0:
		out.append(_item(Id.HEALTH, Severity.WARN if c.health >= 30.0 else Severity.URGENT, "Public health is only %d out of 100, so people live to about %d. Clinics, a hospital, clean air and clean water all raise it." % [roundi(c.health), roundi(c.life_expectancy())], NO_PLACE, "hospital", "low_health"))
	if pop > 500 and c.education < 35.0:
		out.append(_item(Id.HEALTH, Severity.INFO, "Schooling is %d out of 100. Educated people earn more and work in cleaner factories. A high school lifts it a lot." % roundi(c.education), NO_PLACE, "high_school", "low_education"))
	if c.dirty_water > 0.15:
		out.append(_item(Id.HEALTH, Severity.WARN if c.dirty_water < 0.4 else Severity.URGENT, "%d%% of our tap water is dirty and it makes people ill. Build a water treatment plant, and keep factories away from the water you draw." % roundi(c.dirty_water * 100.0), NO_PLACE, "water_treatment", "dirty_water"))
	if out.is_empty():
		out.append(_item(Id.HEALTH, Severity.GOOD, "Clinics and schools reach %d%% of the homes. Health is %d out of 100 and schooling %d." % [100 - int(s["health_out"]) * 100 / maxi(1, homes), roundi(c.health), roundi(c.education)], NO_PLACE, "", "healthy"))
	return out

static func _heritage(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var offer: Dictionary = w.heritage.pending_offer
	var bid: int = int(offer.get("building_id", -1))
	if w.buildings.has(bid):
		var item: Dictionary = _item(Id.PLANNING, Severity.INFO, "The building I marked is %d years old. Protect it? It stays as it is for good, costs %s a month and draws visitors." % [int(offer["age_months"]) / 12, _money(int(offer["monthly_cost"]))], w.buildings[bid]["origin"] as Vector2i, "", "heritage_offer")
		item["building"] = bid
		out.append(item)
	return out


static func _transport(w: SimWorld, s: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if w.buildings.is_empty():
		return out
	var counted: int = int(s["commuters"])
	var slow_val: float = float(s["commute_worst"])
	var avg: int = roundi(float(s["commute_sum"]) / float(maxi(1, counted)))
	if counted > 0 and slow_val > 8.0:
		out.append(_item(Id.TRANSPORT, Severity.WARN if slow_val < 14.0 else Severity.URGENT, "Commutes average %d minutes, and the home I marked takes %d. Add a road with more lanes between homes and jobs there." % [avg, roundi(slow_val)], s["commute_tile"] as Vector2i, "road", "slow_commute"))
	var rg: RoadGraph = w.road_graph
	var jam_edge: int = -1
	var jam_ratio: float = 0.0
	for eid_v: Variant in w.traffic.edge_volumes.keys():
		var eid: int = int(eid_v)
		if eid < 0 or eid >= rg.edges.size():
			continue
		var cap: float = maxf(1.0, float(rg.edges[eid].get("capacity", 400.0)))
		var r: float = float(w.traffic.edge_volumes[eid]) / cap
		if r > jam_ratio:
			jam_ratio = r
			jam_edge = eid
	if jam_ratio > 1.0 and jam_edge >= 0:
		var tiles: Array[Vector2i] = rg.edges[jam_edge]["tiles"] as Array[Vector2i]
		out.append(_item(Id.TRANSPORT, Severity.WARN, "One road carries %d%% of what it can hold. Widen it or build a second road beside it, at the spot I marked." % roundi(jam_ratio * 100.0), tiles[tiles.size() / 2], "road", "road_jam"))
	var tw: int = w.traffic.total_workers
	if tw > 40 and w.traffic.unemployed_workers * 100 > tw * 20:
		out.append(_item(Id.TRANSPORT, Severity.WARN, "%d of %d workers cannot reach a job. Zone shops or industry near the homes, or join the roads." % [w.traffic.unemployed_workers, tw], NO_PLACE, "", "unemployment"))
	var packed: Dictionary = {}
	var packed_line: String = ""
	for line_v: Variant in w.transit.lines.values():
		var line: Dictionary = line_v as Dictionary
		var crowd: Dictionary = w.transit.worst_crowd(line)
		if not crowd.is_empty() and (packed.is_empty() or int(crowd["people_waiting"]) > int(packed["people_waiting"])):
			packed = crowd
			packed_line = str(line["name"])
	if not packed.is_empty():
		out.append(_item(Id.TRANSPORT, Severity.WARN, "About %d people crowd the stop I marked on %s in the rush hour. Add vehicles to the line, upgrade its stations or add a second line nearby." % [int(packed["people_waiting"]), packed_line], packed["tile"] as Vector2i, "", "station_crowd"))
	if out.is_empty() and counted > 0:
		out.append(_item(Id.TRANSPORT, Severity.GOOD, "Commutes average %d minutes and no road is jammed." % avg, NO_PLACE, "", "flowing"))
	return out

static func _utilities(w: SimWorld, s: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var np: int = int(s["no_power"])
	var nw: int = int(s["no_water"])
	if np > 0:
		out.append(_item(Id.UTILITIES, Severity.URGENT if np > 5 else Severity.WARN, "%d buildings have no power, starting with the one I marked. Run a road to them from a power plant, or build a bigger plant." % np, s["no_power_tile"] as Vector2i, "gas_plant", "no_power"))
	if nw > 0:
		out.append(_item(Id.UTILITIES, Severity.URGENT if nw > 5 else Severity.WARN, "%d tall buildings have no water, starting with the one I marked. Their pipes follow roads, so connect a water tower or pump." % nw, s["no_water_tile"] as Vector2i, "water_tower", "no_water"))
	var power: Dictionary = w.utilities.get_balance(w, "power_plant")
	var water: Dictionary = w.utilities.get_balance(w, "water_source")
	if int(power["supply"]) > 0 and int(power["use"]) > int(power["supply"]) * 85 / 100:
		out.append(_item(Id.UTILITIES, Severity.WARN, "We use %d of the %d power we make. One more big building could cause blackouts. Build another plant." % [int(power["use"]), int(power["supply"])], NO_PLACE, "gas_plant", "power_near_capacity"))
	if int(water["supply"]) > 0 and int(water["use"]) > int(water["supply"]) * 85 / 100:
		out.append(_item(Id.UTILITIES, Severity.WARN, "We use %d of the %d water we pump. Build another tower or pump before the city grows." % [int(water["use"]), int(water["supply"])], NO_PLACE, "water_tower", "water_near_capacity"))
	var c: CivicsSystem = w.civics
	var pile_pct: int = roundi(c.garbage_stress * 100.0)
	if c.garbage_stress > 0.25:
		out.append(_item(Id.UTILITIES, Severity.WARN if c.garbage_stress < 0.6 else Severity.URGENT, "Rubbish is piling up: the streets are %d%% of the way to being buried. We make %d units a month and can take %d. Build a landfill or a recycling centre." % [pile_pct, roundi(c.garbage_made), roundi(c.garbage_capacity)], NO_PLACE, "recycling_center", "rubbish_pile"))
	elif w.demand_model.pop_total > 200 and c.garbage_capacity < c.garbage_made:
		out.append(_item(Id.UTILITIES, Severity.INFO, "We make %d units of rubbish a month and can take only %d. The pile will grow. Build a landfill or recycling centre soon." % [roundi(c.garbage_made), roundi(c.garbage_capacity)], NO_PLACE, "landfill", "rubbish_capacity"))
	if out.is_empty() and not w.buildings.is_empty():
		out.append(_item(Id.UTILITIES, Severity.GOOD, "Power is %d of %d used and water %d of %d. Every building is connected and the rubbish is collected." % [int(power["use"]), int(power["supply"]), int(water["use"]), int(water["supply"])], NO_PLACE, "", "connected"))
	return out

static func _environment(w: SimWorld, s: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dirty_homes: int = int(s["dirty_homes"])
	var peak: float = float(s["air_peak"])
	if dirty_homes > 0:
		out.append(_item(Id.ENVIRONMENT, Severity.WARN if dirty_homes < 15 else Severity.URGENT, "The air is dirty around %d homes, worst at the spot I marked (%d out of 100). Plant parks, and keep factories and coal plants away from homes." % [dirty_homes, roundi(peak)], s["air_tile"] as Vector2i, "park", "dirty_air_homes"))
	elif peak > 18.0:
		out.append(_item(Id.ENVIRONMENT, Severity.INFO, "Air pollution is building up near the spot I marked. Parks and trees will keep it from reaching the homes.", s["air_tile"] as Vector2i, "park", "air_pollution"))
	if w.civics.dirty_water > 0.15:
		out.append(_item(Id.ENVIRONMENT, Severity.WARN, "Factory waste is getting into the water: %d%% of the supply is polluted. Move heavy industry away from rivers and the shore, and add a treatment plant." % roundi(w.civics.dirty_water * 100.0), NO_PLACE, "water_treatment", "dirty_water"))
	if w.park_tiles.is_empty() and w.demand_model.pop_total > 120:
		out.append(_item(Id.ENVIRONMENT, Severity.INFO, "There is not one park in a city of %d people. Parks lift land value and happiness around them." % w.demand_model.pop_total, NO_PLACE, "park", "no_park"))
	if out.is_empty() and not w.buildings.is_empty():
		out.append(_item(Id.ENVIRONMENT, Severity.GOOD, "The air is clean. The dirtiest spot reads only %d out of 100." % roundi(peak), NO_PLACE, "", "clean_air"))
	return out

static func _planning(w: SimWorld, s: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d: DemandModel = w.demand_model
	var ab: int = int(s["abandoned"])
	if ab > 0:
		out.append(_item(Id.PLANNING, Severity.WARN if ab > 3 else Severity.INFO, "%d buildings are abandoned, the first at the spot I marked. Click it to see why, then fix that or bulldoze it." % ab, s["abandoned_tile"] as Vector2i, "bulldoze", "abandoned"))
	var stalled: Array[Dictionary] = _stalled(w)
	out.append_array(stalled)
	var wants: PackedStringArray = PackedStringArray()
	if d.bar_r > 0.35:
		wants.append("homes")
	if d.bar_c > 0.35:
		wants.append("shops")
	if d.bar_i > 0.35:
		wants.append("industry")
	if not wants.is_empty():
		out.append(_item(Id.PLANNING, Severity.INFO, "Demand is strong for " + " and ".join(wants) + ". Zone more of it next to roads that already have power and water.", NO_PLACE, "zone", "demand_high"))
	var cold: PackedStringArray = PackedStringArray()
	if d.bar_r < -0.35:
		cold.append("homes")
	if d.bar_c < -0.35:
		cold.append("shops")
	if d.bar_i < -0.35:
		cold.append("industry")
	if not cold.is_empty():
		out.append(_item(Id.PLANNING, Severity.INFO, "Nobody wants more " + " or ".join(cold) + " right now. Wait, or fix what scares people away.", NO_PLACE, "", "demand_low"))
	var hw_line: String = CityStart.connection_status_line(w)
	if not hw_line.is_empty():
		out.append(_item(Id.PLANNING, Severity.WARN, hw_line, CityStart.highway_anchor_tile(w), "road", "no_highway_connection"))
	if w.buildings.is_empty() and stalled.is_empty() and hw_line.is_empty():
		out.append(_item(Id.PLANNING, Severity.INFO, "The land is empty. Lay a road, zone beside it, and add power and water. The Guide shows how.", NO_PLACE, "", "empty_land"))
	elif out.is_empty():
		out.append(_item(Id.PLANNING, Severity.GOOD, "Growth is steady and balanced. Keep adding zones beside roads that have power and water.", NO_PLACE, "", "balanced"))
	return out

### ---- Stateful advisor layer (agenda, persistence, mood, fire/replace, proposals) ----

var states: Array[AdvisorState] = []
## Presentation history belongs to the city. Stable problem IDs prevent repeated tips
## even when its numbers, location or severity change.
var tip_seen: Dictionary = {}
var tips_silenced: bool = false


static func tip_key(item: Dictionary) -> String:
	var problem: String = str(item.get("problem", ""))
	return "%d:%s" % [int(item["advisor"]), problem if not problem.is_empty() else str(item["text"])]


func new_tips(items: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if tips_silenced:
		return result
	for item: Dictionary in actionable(items):
		var state: AdvisorState = advisor_state(int(item["advisor"]))
		if (state == null or not state.dismissed) and not tip_seen.has(tip_key(item)):
			result.append(item)
	return result


func remember_tip(item: Dictionary) -> void:
	tip_seen[tip_key(item)] = true


## Resolved tasks leave the live list, but the seen key stays forever.
## Quiet mode permits manually consulting every unresolved problem, without new tips.
func todo_tips(items: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in actionable(items):
		if tips_silenced or tip_seen.has(tip_key(item)):
			result.append(item)
	return result


func silence_tips() -> void:
	tips_silenced = true

var _last_evaluated_month: int = -1

func setup() -> void:
	states.clear()
	tip_seen.clear()
	tips_silenced = false
	for i: int in range(NAMES.size()):
		var s: AdvisorState = AdvisorState.new()
		s.advisor = i
		s.loyalty = 70.0
		s.proposals_enabled = true
		states.append(s)

func advisor_state(id: int) -> AdvisorState:
	for s: AdvisorState in states:
		if s.advisor == id:
			return s
	return null

## Run the pure advice, then fold in persistence: an unsolved problem comes back
## stronger each month until it is solved or dismissed. Mood is the worst severity.
func evaluate(w: SimWorld, month: int) -> Array[Dictionary]:
	var advice: Array[Dictionary] = advise(w)
	var new_month: bool = _last_evaluated_month >= 0 and month > _last_evaluated_month
	_last_evaluated_month = month
	for s: AdvisorState in states:
		if s.dismissed:
			continue
		_reconcile(s, advice, new_month)
	return advice

func _reconcile(s: AdvisorState, advice: Array[Dictionary], new_month: bool) -> void:
	var id: int = s.advisor
	var current: Array[Dictionary] = []
	for a: Dictionary in advice:
		if int(a["advisor"]) == id:
			current.append(a)
	# Update or escalate problems that are still present.
	for a: Dictionary in current:
		var pid: String = str(a.get("problem", ""))
		if pid.is_empty():
			continue
		var found: Problem = null
		for p: Problem in s.problems:
			if p.id == pid:
				found = p
				break
		if found == null:
			var np: Problem = Problem.new()
			np.id = pid
			np.text = str(a.get("text", ""))
			np.severity = int(a["severity"])
			np.months = 0
			np.tile = a.get("tile", NO_PLACE) as Vector2i
			np.tool = str(a.get("tool", ""))
			s.problems.append(np)
		else:
			if new_month:
				found.months += 1
			found.text = str(a.get("text", ""))
			if found.months >= PROBLEM_ESCALATE_MONTHS and found.severity < Severity.URGENT:
				found.severity += 1
				found.months = 0
	# Drop problems that are no longer present (solved).
	var i: int = s.problems.size() - 1
	while i >= 0:
		if not _has_current(current, s.problems[i].id):
			s.problems.remove_at(i)
		i -= 1

func _has_current(current: Array[Dictionary], pid: String) -> bool:
	for a: Dictionary in current:
		if str(a.get("problem", "")) == pid:
			return true
	return false

## Mood of one advisor (worst severity of its open problems). A fired advisor is silent.
func mood_of_state(id: int) -> int:
	var s: AdvisorState = advisor_state(id)
	if s == null or s.dismissed:
		return Severity.GOOD
	var mood: int = Severity.GOOD
	for p in s.problems:
		if p.severity > mood:
			mood = p.severity
	return mood

## Dismiss one open problem of an advisor without fixing it.
func dismiss_problem(id: int, pid: String) -> bool:
	var s: AdvisorState = advisor_state(id)
	if s == null:
		return false
	var i: int = s.problems.size() - 1
	while i >= 0:
		if s.problems[i].id == pid:
			s.problems.remove_at(i)
			return true
		i -= 1
	return false

## Reject the adviser's active proposal: it is cleared without building.
func reject_proposal(id: int) -> bool:
	var s: AdvisorState = advisor_state(id)
	if s == null or s.proposal.is_empty():
		return false
	s.proposal = {}
	return true

## Fire an advisor: it falls silent until a new one is hired.
func fire(id: int) -> bool:
	var s: AdvisorState = advisor_state(id)
	if s == null:
		return false
	s.dismissed = true
	s.proposal = {}
	return true

## Hire (or rehire) an advisor: it speaks again with a fresh emphasis and loyalty.
func hire(id: int, cost: int) -> bool:
	var s: AdvisorState = advisor_state(id)
	if s == null:
		return false
	s.dismissed = false
	s.loyalty = 70.0
	s.problems.clear()
	s.proposal = {}
	return true

## True when the interruption limit allows a new proposal this month: at most one
## proposal per PROPOSAL_MONTH_GAP game months, urgent problems excepted.
func _proposal_due(s: AdvisorState, month: int) -> bool:
	if s.last_proposal_month > 0 and month - s.last_proposal_month < PROPOSAL_MONTH_GAP:
		# urgent problems may break the limit
		for p: Problem in s.problems:
			if p.severity == Severity.URGENT:
				return true
		return false
	return true

## The buildable fix for an advisor's most urgent open problem, or null.
func _buildable_problem(s: AdvisorState, w: SimWorld) -> Problem:
	var best: Problem = null
	var best_sev: int = -1
	for p: Problem in s.problems:
		if p.severity <= best_sev:
			continue
		var payload: Dictionary = _proposal_payload(s.advisor, p, w)
		if not payload.is_empty() and w.funds >= _proposal_price(s.advisor, p, w):
			best = p
			best_sev = p.severity
	return best

## A proposal for one problem: what to build, where, price, upkeep, benefit, drawback.
## The payload is what CommandBus runs when the player presses Approve.
func _proposal_payload(id: int, p: Problem, w: SimWorld) -> Dictionary:
	var tile: Vector2i = p.tile
	match id:
		Id.UTILITIES:
			if p.id == "no_power" and tile != NO_PLACE and w.get_placement_problem("gas_plant", tile) == "":
				return {"op": "place_service", "tile": tile, "service_id": "gas_plant"}
			if p.id == "no_water" and tile != NO_PLACE and w.get_placement_problem("water_tower", tile) == "":
				return {"op": "place_service", "tile": tile, "service_id": "water_tower"}
			if p.id == "rubbish_pile":
				return {"op": "place_service", "tile": tile, "service_id": "recycling_center"}
		Id.HEALTH:
			if p.id == "health_coverage" and tile != NO_PLACE and w.get_placement_problem("health_clinic", tile) == "":
				return {"op": "place_service", "tile": tile, "service_id": "health_clinic"}
			if p.id == "school_coverage" and tile != NO_PLACE and w.get_placement_problem("elementary_school", tile) == "":
				return {"op": "place_service", "tile": tile, "service_id": "elementary_school"}
		Id.SAFETY:
			if p.id == "police_coverage" and tile != NO_PLACE and w.get_placement_problem("police_station", tile) == "":
				return {"op": "place_service", "tile": tile, "service_id": "police_station"}
			if p.id == "fire_coverage" and tile != NO_PLACE and w.get_placement_problem("fire_station", tile) == "":
				return {"op": "place_service", "tile": tile, "service_id": "fire_station"}
		Id.ENVIRONMENT:
			if p.id in ["dirty_air_homes", "no_park"] and tile != NO_PLACE and w.get_placement_problem("park", tile) == "":
				return {"op": "place_service", "tile": tile, "service_id": "park"}
		Id.TRANSPORT:
			if p.id == "road_jam" and tile != NO_PLACE:
				return {"op": "widen_full_roads"}
		Id.PLANNING:
			if p.id == "abandoned" and tile != NO_PLACE:
				return {"op": "bulldoze", "tile": tile}
	return {}

func _proposal_price(id: int, p: Problem, w: SimWorld) -> int:
	# Price from the service/road definition where available, else a flat rate.
	var service_id: String = str(p.tool)
	if w.utilities.has_def(service_id):
		return int(w.utilities.get_def(service_id).get("cost", 1500))
	if w.services.has_def(service_id):
		return int(w.services.get_def(service_id).get("cost", 1500))
	return 1500

func _proposal_upkeep(id: int, p: Problem) -> int:
	return 0

## Where the problem is, in words for the camera button.
func _where_text(id: int, tile: Vector2i) -> String:
	if tile == NO_PLACE:
		return "the city"
	return "tile %d,%d" % [tile.x, tile.y]

## Reward or bribe: an adviser takes over a task and brings a specific proposal.
## It builds only after the player presses Approve. Reward is open and lifts loyalty;
## a bribe is cheaper and quicker but risks a scandal that lowers the mayor's rating.
func propose(id: int, w: SimWorld, month: int, bribe: bool = false) -> Dictionary:
	var s: AdvisorState = advisor_state(id)
	if s == null or s.dismissed or not s.proposals_enabled:
		return {}
	if not _proposal_due(s, month):
		return {}
	var p: Problem = _buildable_problem(s, w)
	if p == null:
		return {}
	var payload: Dictionary = _proposal_payload(id, p, w)
	if payload.is_empty():
		return {}
	var price: int = _proposal_price(id, p, w)
	var kind: String = "reward"
	if bribe:
		kind = "bribe"
		price = roundi(float(price) * BRIBE_DISCOUNT)
	var proposal: Dictionary = {
		"advisor": id,
		"what": str(p.tool),
		"where": _where_text(id, p.tile),
		"tile": p.tile,
		"price": price,
		"upkeep": _proposal_upkeep(id, p),
		"benefit": _benefit_text(id, p),
		"drawback": _drawback_text(kind, price),
		"kind": kind,
		"month_offered": month,
		"approved": false,
		"payload": payload,
	}
	s.proposal = proposal
	return s.proposal

func _benefit_text(id: int, p: Problem) -> String:
	match id:
		Id.UTILITIES: return "Power and water reach the homes that went without."
		Id.HEALTH: return "More homes covered by clinics and schools."
		Id.SAFETY: return "Crime and fire risk fall where the new station stands."
		Id.ENVIRONMENT: return "Cleaner air and higher land value around the park."
		Id.TRANSPORT: return "Faster journeys and fewer jammed roads."
		Id.PLANNING: return "Cleared derelict land where new homes can grow."
		Id.FINANCE: return "A leaner budget and breathing room for the city."
	return "A quieter city and a better rating."

func _drawback_text(kind: String, price: int) -> String:
	if kind == "bribe":
		return "Costs $%d now, and a quiet bribe can still become a scandal that hurts your rating." % [price]
	return "Costs $%d now, openly recorded, and lifts that adviser's loyalty." % [price]

## Approve the adviser's active proposal: nothing is built without approval, and the
## build runs through CommandBus so it can be undone. Returns true when it was built.
func approve(id: int, w: SimWorld) -> bool:
	var s: AdvisorState = advisor_state(id)
	if s == null or s.proposal.is_empty() or bool(s.proposal.get("approved", false)):
		return false
	var payload: Dictionary = s.proposal.get("payload", {}) as Dictionary
	if payload.is_empty():
		return false
	var price: int = int(s.proposal.get("price", 0))
	if w.funds < price:
		return false
	var op: String = str(payload.get("op", ""))
	var ok: bool = false
	if op == "place_service":
		var tile: Vector2i = payload.get("tile", NO_PLACE) as Vector2i
		var service_id: String = str(payload.get("service_id", ""))
		ok = w.command_bus.place_service(tile, service_id)
	elif op == "widen_full_roads":
		ok = w.command_bus.widen_full_roads()
	elif op == "bulldoze":
		var tile: Vector2i = payload.get("tile", NO_PLACE) as Vector2i
		ok = w.command_bus.bulldoze(Rect2i(tile, Vector2i(1, 1)))
	if not ok:
		return false
	s.proposal["approved"] = true
	if str(s.proposal.get("kind", "")) == "bribe":
		# a bribe risks a scandal that lowers the mayor's rating
		if w.rng.randf() < 0.35:
			w.civics.rating = clampf(w.civics.rating - BRIBE_SCANDAL_DROP, 0.0, 100.0)
	else:
		s.loyalty = clampf(s.loyalty + REWARD_LOYALTY_GAIN, 0.0, 100.0)
	s.last_proposal_month = int(w.month_count)
	s.proposal = {}
	return true

## Switch proposals on or off for every adviser.
func set_proposals_enabled(on: bool) -> void:
	for s: AdvisorState in states:
		s.proposals_enabled = on

## True when proposals are enabled for every adviser.
func all_proposals_enabled() -> bool:
	for s: AdvisorState in states:
		if not s.proposals_enabled:
			return false
	return true
