class_name Specialisations
extends RefCounted
## What the city is known for: tourism, food, high technology, trade and learning (P5-6). Once a month the supply chains run,
## each track gets a level from what it really produced, and what was sold is paid into the city's account.
## Extended for JOB 21 (Tourism): landmarks, hotels, airport, and cruise port bring visitors who spend money and use transit.

const DEFAULT_PATH: String = "res://data/specialisations.json"
const TRACKS: Array[String] = ["tourism", "food", "high_tech", "trade", "learning"]
const MAX_LEVEL: int = 3

static var _cfg: Dictionary = {}
static var _cfg_read: bool = false

## track -> what it made last month, its level 0..3 and what it earned.
var amounts: Dictionary = {}
var levels: Dictionary = {}
var incomes: Dictionary = {}
## Steps of the chains last month: "crops", "packed", "food_local", "food_out", "crops_out", "chips", "chips_out", "goods_out".
var chain: Dictionary = {}
## Detailed breakdown of the last month's tourism sources, hotel occupancy, transit riders, and revenue streams.
## Auto-saved by SaveLoad._dump_object; defaults to empty on old saves.
var tourism_breakdown: Dictionary = {}
## The one track the city pays to promote, or empty.
var promoted: String = ""
var last_shoppers: int = 0 # shop jobs the neighbours' shoppers ask for, set by the world
var last_income: int = 0
var last_promote_cost: int = 0
var _beds_month: int = -1
var _beds: float = 0.0


const CFG_SHAPE: Dictionary = {"promote_cost": TYPE_FLOAT, "promote_boost": TYPE_FLOAT,
	"prices": TYPE_DICTIONARY, "crops_per_job": TYPE_FLOAT, "goods_per_job": TYPE_FLOAT,
	"goods_kept": TYPE_FLOAT, "chips_per_job": TYPE_FLOAT, "food_per_person": TYPE_FLOAT,
	"visitors_per_attraction": TYPE_FLOAT, "tracks": TYPE_ARRAY}
const TRACK_SHAPE: Dictionary = {"id": TYPE_STRING, "name": TYPE_STRING, "unit": TYPE_STRING,
	"levels": TYPE_ARRAY, "pull": TYPE_DICTIONARY, "buildings": TYPE_ARRAY, "text": TYPE_STRING}


static func read_config(path: String) -> Dictionary:
	var raw: Variant = DefinitionJson.read(path)
	if not DefinitionJson.fields(raw, CFG_SHAPE):
		return {}
	var prices: Dictionary = raw["prices"]
	if not DefinitionJson.numeric_values(prices):
		return {}
	if raw.has("tourism_gateways") and (not raw["tourism_gateways"] is Dictionary or not DefinitionJson.numeric_values(raw["tourism_gateways"])):
		return {}
	if raw.has("commerce_per_visitor") and not (raw["commerce_per_visitor"] is int or raw["commerce_per_visitor"] is float):
		return {}
	for key: String in ["visitor", "food", "crops", "chips", "goods", "student", "guest"]:
		if not prices.has(key) or not (prices[key] is float or prices[key] is int):
			return {}
	var valid: Dictionary = {}
	for t: Dictionary in DefinitionJson.rows(raw["tracks"], TRACK_SHAPE):
		if (t["levels"] as Array).size() >= MAX_LEVEL and (t["levels"] as Array).all(func(v: Variant) -> bool: return v is int or v is float) and DefinitionJson.numeric_values(t["pull"]):
			valid[str(t["id"])] = t
	for id: String in TRACKS:
		if not valid.has(id):
			return {}
	raw["tracks"] = valid.values()
	return raw as Dictionary


static func cfg() -> Dictionary:
	if not _cfg_read:
		_cfg = read_config(DEFAULT_PATH)
		_cfg_read = true
	return _cfg


static func track(id: String) -> Dictionary:
	for t_v: Variant in cfg().get("tracks", []) as Array:
		if str((t_v as Dictionary)["id"]) == id:
			return t_v as Dictionary
	# Existing callers can render this unavailable row without dereferencing
	# missing keys. No simulation rewards or thresholds are applied.
	return {"id": id, "name": id.capitalize(), "unit": "— data unavailable", "levels": [0, 0, 0], "pull": {}, "buildings": [], "text": "Speciality data unavailable"}


func level(id: String) -> int:
	return int(levels.get(id, 0))


func promote(id: String) -> bool:
	if not id.is_empty() and (not TRACKS.has(id) or cfg().is_empty()):
		return false
	promoted = id
	return true


## What promoting one track costs each month: more in a bigger city.
static func promote_cost(population: int) -> int:
	return 0 if cfg().is_empty() else int(cfg()["promote_cost"]) + roundi(float(population) * 0.15)


## How strongly each kind of work is drawn to the city because of what it is known for (1 = normal).
func pull() -> Dictionary:
	var out: Dictionary = {}
	for id: String in TRACKS:
		if level(id) == 0:
			continue
		var pulls: Dictionary = track(id)["pull"] as Dictionary
		for kind_v: Variant in pulls.keys():
			out[kind_v] = float(out.get(kind_v, 1.0)) + float(pulls[kind_v]) * float(level(id))
	return out


## The last month's chain numbers ("linked" says whether the city can trade at all).
func supply_chains() -> Dictionary:
	return chain


## Runs the chains for one month and returns the money earned, after paying for promotion.
func step_month(world: SimWorld) -> int:
	var c: Dictionary = cfg()
	if c.is_empty():
		# Stop only this optional system; do not charge money or retain stale production.
		amounts.clear()
		levels.clear()
		incomes.clear()
		chain.clear()
		tourism_breakdown.clear()
		last_income = 0
		last_promote_cost = 0
		return 0
	var prices: Dictionary = c["prices"] as Dictionary
	var sv: ServicesSystem = world.services
	var jobs: Dictionary = world.demand_model.jobs_by_kind
	var pop: float = float(world.demand_model.pop_total)
	chain.clear()

	var has_port: bool = sv.count_built("seaport") > 0 or sv.count_built("sc104_automated_logistics_megaport") > 0 or sv.count_built("sc105_deep_water_salvage_yard") > 0 or sv.count_built("trade_depot") > 0
	var has_airport: bool = sv.count_built("airport") > 0 or world.wide.regional_airport
	var has_rail_link: bool = not world.transit.lines_next_door(world).is_empty() or sv.count_built("b16_rail_l3_grand_station") > 0 or sv.count_built("freight_station") > 0
	var linked: bool = world.neighbours.roads_out > 0 or has_port or has_airport or has_rail_link
	var ships: float = sv.sum_bonus("trade_capacity") if linked else 0.0
	if linked and not world.transit.lines_next_door(world).is_empty():
		ships += 250.0
	chain["room"] = ships
	chain["linked"] = linked

	# Technology first: machines are worth most, so they get the first lorries.
	var minds: float = float(jobs.get("high_tech", 0)) * float(c["chips_per_job"]) + sv.sum_bonus("research") * 0.5
	var smart: float = clampf(world.civics.education / 60.0, 0.2, 1.4)
	chain["chips"] = minf(sv.sum_bonus("chip_capacity"), minds * smart) * _boost("high_tech")
	chain["chips_out"] = minf(minf(ships, float(chain["chips"])), _market(world, "chips"))
	ships -= float(chain["chips_out"])

	# Food: field, factory, shop counter, and what is left goes out.
	var crops: float = float(jobs.get("farming", 0)) * float(c["crops_per_job"]) * _boost("food")
	var harvest_dict: Dictionary = LivingFarms.monthly_harvest(world)
	var seasonal_harvest: float = float(harvest_dict.get("total", 0)) * 0.1
	crops += seasonal_harvest
	chain["harvest"] = seasonal_harvest
	chain["crops"] = crops
	chain["packed"] = minf(crops, sv.sum_bonus("food_capacity"))
	var stalls: float = sv.sum_bonus("food_sales")
	chain["food_local"] = minf(float(chain["packed"]), pop * float(c["food_per_person"]) + stalls)
	chain["crops_local"] = minf(crops - float(chain["packed"]), stalls)
	chain["food_out"] = minf(minf(ships, float(chain["packed"]) - float(chain["food_local"])), _market(world, "food"))
	ships -= float(chain["food_out"])

	# Everything else the factories make beyond what the city uses.
	var spare: float = (float(jobs.get("manufacturing", 0)) + float(jobs.get("heavy", 0))) * float(c["goods_per_job"]) * float(c["goods_kept"]) * _boost("trade")
	chain["goods"] = spare
	chain["goods_out"] = minf(ships, spare)
	if world.wide.goods_demand >= 0:
		chain["goods_out"] = minf(float(chain["goods_out"]), float(world.wide.goods_demand))

	# Breakdown of exported goods by transport hub
	var total_out: float = float(chain["goods_out"])
	var port_cap: float = sv.sum_bonus("trade_capacity") if has_port else 0.0
	var airport_cap: float = 250.0 if has_airport else 0.0
	var rail_cap: float = 250.0 if has_rail_link else 0.0
	var total_cap: float = port_cap + airport_cap + rail_cap + (300.0 if world.neighbours.roads_out > 0 else 0.0)
	if total_cap > 0.0 and total_out > 0.0:
		chain["port_goods"] = total_out * (port_cap / total_cap)
		chain["airport_goods"] = total_out * (airport_cap / total_cap)
		chain["station_goods"] = total_out * (rail_cap / total_cap)
		chain["border_goods"] = total_out - float(chain["port_goods"]) - float(chain["airport_goods"]) - float(chain["station_goods"])
	else:
		chain["port_goods"] = 0.0
		chain["airport_goods"] = 0.0
		chain["station_goods"] = 0.0
		chain["border_goods"] = total_out

	amounts["tourism"] = _visitors(world, float(c["visitors_per_attraction"])) * _boost("tourism")
	amounts["food"] = float(chain["food_local"]) + float(chain["food_out"]) + float(chain["crops_local"])
	amounts["high_tech"] = float(chain["chips"])
	amounts["trade"] = float(chain["chips_out"]) + float(chain["food_out"]) + float(chain["goods_out"])
	amounts["learning"] = minf(sv.sum_bonus("college_places"), pop * 0.12 * clampf(world.civics.education / 50.0, 0.3, 1.5)) * _boost("learning")

	# Visitors spend on sights/shops, overnight guests spend in hotels, and visitors riding transit buy day passes.
	var total_visitors: float = float(amounts["tourism"])
	var overnight: float = guests(world)
	var transit_riders: float = visitor_transit_riders(world)
	var visitor_income: float = total_visitors * float(prices["visitor"])
	var hotel_income: float = overnight * float(prices["guest"])
	var transit_income: float = transit_riders * float(prices.get("transit_pass", 0.45))
	var beds_total: float = sv.sum_bonus("hotel_beds") + zoned_beds(world)
	incomes["tourism"] = visitor_income + hotel_income + transit_income
	tourism_breakdown["total_visitors"] = total_visitors
	tourism_breakdown["guests"] = overnight
	tourism_breakdown["day_visitors"] = maxf(0.0, total_visitors - overnight)
	tourism_breakdown["beds_total"] = beds_total
	tourism_breakdown["occupancy"] = clampf(overnight / beds_total, 0.0, 1.0) if beds_total > 0.0 else 0.0
	tourism_breakdown["transit_riders"] = transit_riders
	tourism_breakdown["visitor_income"] = visitor_income
	tourism_breakdown["hotel_income"] = hotel_income
	tourism_breakdown["transit_income"] = transit_income

	incomes["food"] = (float(chain["food_local"]) + float(chain["food_out"])) * float(prices["food"]) + float(chain["crops_local"]) * float(prices["crops"])
	incomes["high_tech"] = float(chain["chips_out"]) * float(prices["chips"])
	incomes["trade"] = float(chain["goods_out"]) * float(prices["goods"])
	incomes["trade_port"] = float(chain.get("port_goods", 0.0)) * float(prices["goods"])
	incomes["trade_airport"] = float(chain.get("airport_goods", 0.0)) * float(prices["goods"])
	incomes["trade_station"] = float(chain.get("station_goods", 0.0)) * float(prices["goods"])
	incomes["trade_road"] = float(chain.get("border_goods", 0.0)) * float(prices["goods"])
	incomes["learning"] = float(amounts["learning"]) * float(prices["student"])

	var total: float = 0.0
	for id: String in TRACKS:
		total += float(incomes[id])
		levels[id] = _level_for(id, float(amounts[id]))
	last_promote_cost = promote_cost(world.demand_model.pop_total) if not promoted.is_empty() else 0
	last_income = roundi(total)
	return last_income - last_promote_cost


## What the towns next door can buy of this a month, by their size. Falls back to the data-driven cap
## from data/tuning.json when no neighbour town has a computed capacity, so selling is never unlimited.
static func _market(world: SimWorld, what: String) -> float:
	var tuning: Dictionary = world.tuning.get("market_capacity", {}) as Dictionary
	return float(world.wide.market_capacity.get(what, int(tuning.get(what, 0))))


## Visitors who sleep in the city's hotels this month: never more than 6 in 10 of them, and never more than there are beds.
func guests(world: SimWorld) -> float:
	return minf(float(amounts.get("tourism", 0.0)) * 0.6, world.services.sum_bonus("hotel_beds") + zoned_beds(world))


## Monthly visitors who use the city's public transport network (0 when no transit lines exist).
func visitor_transit_riders(world: SimWorld) -> float:
	if not world.transit.has_lines():
		return 0.0
	var gw: Dictionary = cfg().get("tourism_gateways", {}) as Dictionary
	var base_share: float = float(gw.get("transit_base_share", 0.25))
	var per_side: float = float(gw.get("transit_per_side_share", 0.12))
	var max_share: float = float(gw.get("transit_max_share", 0.65))
	var share: float = clampf(base_share + per_side * float(world.transit.sides_reached(world)), 0.0, max_share)
	return float(amounts.get("tourism", 0.0)) * share


## Beds in the hotels that opened on shop zones.
func zoned_beds(world: SimWorld) -> float:
	if world.month_count != _beds_month:
		count_beds(world, world.month_count)
	return _beds


## Adds up the beds for the given month. The sliced month calls this a few days early (for month_count + 1) so that the
## month-end budget day does not have to walk every building.
func count_beds(world: SimWorld, for_month: int) -> void:
	_beds_month = for_month
	_beds = 0.0
	var bed_defs: Dictionary = {}
	for def: Dictionary in world.building_registry.ordered_defs:
		var beds: float = float(def.get("hotel_beds", 0.0))
		if beds > 0.0:
			bed_defs[str(def["id"])] = beds
	if bed_defs.is_empty():
		return
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("zone_cat", 0)) == Zones.Category.COMMERCIAL and not bool(b.get("abandoned", false)):
			_beds += float(bed_defs.get(str(b["def_id"]), 0.0))


## A hotel has just opened: counted at once, the rest is added up again next month.
func add_beds(beds: float) -> void:
	_beds += beds


## Shop and hotel jobs the visitors of last month ask for: they sleep, eat and shop in the city.
func tourist_commerce() -> float:
	return float(amounts.get("tourism", 0.0)) * float(cfg().get("commerce_per_visitor", 0.3))


func _boost(id: String) -> float:
	return float(cfg().get("promote_boost", 1.0)) if promoted == id else 1.0


static func _level_for(id: String, amount: float) -> int:
	if cfg().is_empty():
		return 0
	var steps: Array = track(id)["levels"] as Array
	var out: int = 0
	for s_v: Variant in steps:
		out += 1 if amount >= float(s_v) else 0
	return out


## Seasonal tourism modifier derived from WeatherSystem.season_for_month: peak in summer, quieter in winter.
static func tourism_season_mult(month_count: int) -> float:
	match WeatherSystem.season_for_month(month_count):
		WeatherSystem.Season.SPRING:
			return 1.05
		WeatherSystem.Season.SUMMER:
			return 1.20
		WeatherSystem.Season.AUTUMN:
			return 1.00
		_:
			return 0.80


## Sights, airport flights, and cruise ships bring people, provided they can get in and like what they find.
func _visitors(world: SimWorld, per_point: float) -> float:
	var gw: Dictionary = cfg().get("tourism_gateways", {}) as Dictionary
	var sv: ServicesSystem = world.services
	var landmarks_attr: float = sv.sum_bonus("attraction") + MegaProjects.shared_attraction(world) + world.sanctuary.attraction(world.sanctuary_layer) + world.wide.districts.park_attraction()
	var event_attr: float = world.events.sights
	var sights: float = landmarks_attr + event_attr
	var old_town: float = float(world.heritage.get_city_totals(world.month_count)["total_monthly_tourists"])
	var has_airport: bool = sv.count_built("airport") > 0 or world.wide.regional_airport
	var has_cruise: bool = sv.count_built("cruise_port") > 0
	var air_arrivals: float = float(gw.get("airport_visitors", 280.0)) if has_airport else 0.0
	var cruise_arrivals: float = float(gw.get("cruise_port_visitors", 340.0)) if has_cruise else 0.0
	if sights <= 0.0 and old_town <= 0.0 and air_arrivals <= 0.0 and cruise_arrivals <= 0.0:
		tourism_breakdown = {
			"landmarks": 0.0, "events": 0.0, "heritage": 0.0,
			"airport": 0.0, "cruise_port": 0.0, "season_mult": tourism_season_mult(world.month_count),
		}
		return 0.0
	var acc: float = access(world)
	var comf: float = comfort(world)
	var season_m: float = tourism_season_mult(world.month_count)
	var from_landmarks: float = maxf(0.0, landmarks_attr) * per_point * acc * comf * season_m
	var from_events: float = maxf(0.0, event_attr) * per_point * acc * comf
	var from_heritage: float = old_town * acc * comf * season_m
	var from_airport: float = air_arrivals * comf * season_m
	var from_cruise: float = cruise_arrivals * comf * season_m
	var visitors: float = from_landmarks + from_events + from_heritage + from_airport + from_cruise
	# Visitors come from the people next door (1 in 100 each month) and, with an airport or cruise port, from further away.
	if world.wide.visitor_pool >= 0 and world.wide.empty_sides.is_empty():
		var cap: float = float(world.wide.visitor_pool) * 0.01
		cap += 400.0 if has_airport else 0.0
		cap += 450.0 if has_cruise else 0.0
		cap += 300.0 * MegaProjects.wonders(world).size()
		cap += (sv.sum_bonus("hotel_beds") + zoned_beds(world)) * 0.5
		visitors = minf(visitors, cap)
	tourism_breakdown = {
		"landmarks": from_landmarks,
		"events": from_events,
		"heritage": from_heritage,
		"airport": from_airport,
		"cruise_port": from_cruise,
		"season_mult": season_m,
	}
	return visitors


## How easily visitors reach the city: road links first, then ways to get around, a port, a cruise port or an airport.
static func access(world: SimWorld) -> float:
	var ways: float = 0.15 + 0.35 * minf(2.0, float(world.neighbours.roads_out))
	if world.transit.has_lines():
		ways += 0.15 + 0.2 * minf(2.0, float(world.transit.sides_reached(world)))
	if world.services.count_built("airport") > 0 or world.wide.regional_airport:
		ways += 0.5
	if world.services.count_built("cruise_port") > 0:
		var gw: Dictionary = cfg().get("tourism_gateways", {}) as Dictionary
		ways += float(gw.get("cruise_access_bonus", 0.45))
	if world.services.count_built("seaport") > 0:
		ways += 0.2
	return ways


## How pleasant the city is for a visitor: air, safety and clean streets.
static func comfort(world: SimWorld) -> float:
	var bad: float = clampf(world.civics.avg_air / 80.0, 0.0, 0.5) + clampf(world.civics.avg_crime / 120.0, 0.0, 0.4) + world.civics.garbage_stress * 0.4
	return clampf(1.15 - bad, 0.25, 1.15)


## Food packing and selling room that the buildings give (see FarmReport).
func sv_food_capacity(world: SimWorld) -> float:
	return world.services.sum_bonus("food_capacity") + world.services.sum_bonus("food_sales")


## The most useful next step for a track, in plain words.
func advice(world: SimWorld, id: String) -> String:
	if cfg().is_empty():
		return "Speciality data is unavailable."
	var sv: ServicesSystem = world.services
	var jobs: Dictionary = world.demand_model.jobs_by_kind
	var linked: bool = world.neighbours.roads_out > 0
	match id:
		"tourism":
			if sv.sum_bonus("attraction") < 5.0:
				return "Build something worth a visit: a statue, a large park or a visitor centre."
			if not linked and sv.count_built("airport") == 0 and sv.count_built("cruise_port") == 0:
				return "Build a road to the edge of the map, an airport, or a cruise port so visitors can reach the city."
			if comfort(world) < 0.8:
				return "Visitors complain about smoke, crime or garbage. Clean up first."
			if sv.sum_bonus("hotel_beds") + zoned_beds(world) < float(amounts.get("tourism", 0.0)) * 0.3:
				return "Build a hotel, so visitors can stay the night and spend more."
			if not world.transit.has_lines():
				return "Add public transport between your airport, cruise port, hotels and sights to boost visitor spending."
			return "Add more sights, an airport or a cruise port to bring more visitors in."
		"food":
			if int(jobs.get("farming", 0)) < 20:
				return "Zone Workshops (low industry) on open land. Farms come when land is cheap and few people live nearby."
			if sv.sum_bonus("food_capacity") + sv.sum_bonus("food_sales") <= 0.0:
				return "Crops rot in the fields. Build a Farmers' Market or a Food Factory."
			if float(chain.get("crops", 0.0)) > sv.sum_bonus("food_capacity") + sv.sum_bonus("food_sales"):
				return "Farms grow more than you can pack. Build another Food Factory."
			if float(chain.get("packed", 0.0)) > amounts.get("food", 0.0) + 1.0:
				return "Packed food is left over. A Trade Depot can sell it next door."
			return "Your packers have room. More farms mean more food."
		"high_tech":
			if world.civics.education < 45.0:
				return "People need more schooling first. Build a high school, a library or a college."
			if sv.sum_bonus("research") <= 0.0:
				return "Build a Research Institute."
			if sv.sum_bonus("chip_capacity") <= 0.0:
				return "Build an Electronics Factory to turn research into machines."
			if float(chain.get("chips", 0.0)) > float(chain.get("chips_out", 0.0)) + 1.0:
				return "Machines pile up. A Trade Depot and a road to a neighbour will sell them."
			return "More high-tech companies and better schools mean more machines."
		"trade":
			if not linked:
				return "Build a road to the edge of the map first."
			if sv.sum_bonus("trade_capacity") <= 0.0:
				return "Build a Trade Depot."
			if float(chain.get("goods", 0.0)) > float(chain.get("goods_out", 0.0)) + 1.0:
				return "Factories make more than your depots can ship. Build another one, or a port."
			return "Your depots have room. More factories mean more to sell."
		_:
			if sv.sum_bonus("college_places") <= 0.0:
				return "Build a College, and later a University."
			if float(amounts.get("learning", 0.0)) >= sv.sum_bonus("college_places") * 0.95:
				return "Every place is taken. Add a Classroom Wing or a University."
			return "There are free places. Better schools for children bring more students later."
