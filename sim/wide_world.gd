class_name WideWorld
extends RefCounted
## Everything about the wider world of one city, in one place so the big shared files only need a few lines: districts, terrain
## changes, forest, weather and seasons, disasters, scenario, achievements, the place of the city in its region and deals with
## commuters. Pure simulation: no rendering.

signal terrain_changed(rect: Rect2i)
signal forest_changed(rect: Rect2i)

const COMMUTE_UNIT: int = 100
const COMMUTE_PAY: int = 18
const MAX_COMMUTE: int = 5
const TREE_NONE: int = 0
const TREE_FOREST: int = 1
const TREE_SINGLE: int = 2

var founded: bool = false
var terrain_edits: int = 0
var districts: DistrictsSystem
var weather: WeatherSystem
var disasters: DisasterSystem
var scenario: ScenarioSystem
var scenario_def: Dictionary = {}
var achievements: AchievementSystem
var forest: GridLayer
var forest_count: int = 0
var region_seed: int = 0
var plot_id: int = -1
var region_bonus: int = 0
## The climate of this city's plot: temperate, cold, hot, wet or dry.
var climate: String = "temperate"
## A plain warning about a coming power or water shortage, set two months ahead, or "" when none.
var season_warning: String = ""
## What the plots next door can really sell, per side (power, water). Empty when the city is not part of a region.
var neighbour_supply: Dictionary = {}
## What the player's other cities in the region buy from this one: "power" and "water" -> units a month.
var region_exports: Dictionary = {}
## Sides where nobody lives because the computer's towns are switched off (see RegionMap.empty_sides).
var empty_sides: Array[String] = []
## What the plots next door can take in per month, kind -> units. Empty when the city is not part of a region.
var market_capacity: Dictionary = {}
## Dirty air from the plots around, added to the city's own average air.
var air_drift: float = 0.0
## Jobs open next door for people from here, and people next door who look for work (-1: no limit, not part of a region).
## The airport the whole region paid for is open: every city of the region profits from it.
var regional_airport: bool = false
## Towns of the region the computer runs, and shared mega projects other cities have finished.
var region_towns: int = 0
var region_projects: Array = []
## People next door who could come as visitors, -1 when not part of a region.
var visitor_pool: int = -1
## Goods next door's shops can take per month, -1 when not part of a region.
var goods_demand: int = -1
var neighbour_openings: int = -1
var neighbour_seekers: int = -1
var commute_out: int = 0
var commute_in: int = 0
var last_commute_net: int = 0
var scenarios_won_total: int = 0
var region_cities: int = 1
## The region pack this city was founded from (coast, mountains, desert_delta), or "" when generic.
var region_pack_id: String = ""
## The city ID within the region pack (e.g. bayview, ironhaven).
var region_city_id: String = ""
## Placed landmarks from the region pack with their categories and metadata.
var region_landmarks: Array[Dictionary] = []
## Active trade deals with sister cities in the region pack.
var region_pack_deals: Array[Dictionary] = []
## Seasonal percentage modifiers for utility demands.
var region_pack_seasonal: Dictionary = {}
var resources: ResourceSystem
## Crossings from the neighbouring plots that were already laid (once each), so a road the player removes stays removed.
var border_stubs: Dictionary = {}
## True when the land was cut from the region's one landscape (cities made before that keep their own land).
var land_from_region: bool = false
## Which version of the region's landscape the land was cut from (1: the flat one of old saves).
var region_land_version: int = 1
## For land made by LandGen (or the Mumbai map): {"type", "seed", "size", "origin"}. Empty for other land.
var land_gen: Dictionary = {}
## The cells of the region this city covers, once it has bought land; empty before that.
var land_rect: Rect2i = Rect2i()
## kind -> price factor from the neighbouring plots: partners without the resource pay more.
var region_demand: Dictionary = {}
## Zones painted before any road reached them (see ZoneStreets.wait_for_road).
var waiting_zones: Array[Dictionary] = []
## The look of the city: "default", one theme id, or "mixed" (then theme_mix holds the shares).
var city_theme: String = CityThemes.CLASSIC
var theme_mix: Dictionary = {}
var mono_colour: String = ""


func setup(world: SimWorld) -> void:
	districts = DistrictsSystem.new(world.width, world.height)
	weather = WeatherSystem.new(world.seed_value)
	weather.set_climate(climate)
	disasters = DisasterSystem.new()
	disasters.setup(world.seed_value)
	scenario = ScenarioSystem.new()
	achievements = AchievementSystem.new(ModLoader.achievements())
	resources = ResourceSystem.new()
	resources.setup(world)
	forest = GridLayer.new(world.width, world.height, GridLayer.DataType.BYTE, 0.0)
	world.command_bus.command_dispatched.connect(func(_cmd: Dictionary) -> void: founded = true)
	world.building_added.connect(func(bid: int) -> void: _style_new_building(world, bid))
	world.road_tiles_changed.connect(func(tiles: Array[Vector2i]) -> void: clear_trees_on_tiles(tiles))
	districts.districts_changed.connect(func() -> void: _restyle_all(world))


func set_climate(id: String) -> void:
	climate = id
	if weather:
		weather.set_climate(id)


func set_forest(tile: Vector2i, on: bool) -> void:
	set_tree_kind(tile, TREE_FOREST if on else TREE_NONE)


func set_tree_kind(tile: Vector2i, kind: int) -> void:
	if not forest.in_bounds(tile.x, tile.y):
		return
	var clamped: int = clampi(kind, TREE_NONE, TREE_SINGLE)
	var old_val: int = int(forest.get_value(tile.x, tile.y))
	if old_val == clamped:
		return
	forest.set_value(tile.x, tile.y, float(clamped))
	if old_val == TREE_NONE and clamped > TREE_NONE:
		forest_count += 1
	elif old_val > TREE_NONE and clamped == TREE_NONE:
		forest_count = maxi(0, forest_count - 1)


func tree_kind(tile: Vector2i) -> int:
	if not forest.in_bounds(tile.x, tile.y):
		return TREE_NONE
	return int(forest.get_value(tile.x, tile.y))


func is_forest(tile: Vector2i) -> bool:
	return tree_kind(tile) > TREE_NONE


func clear_trees_in_rect(rect: Rect2i) -> void:
	var changed: bool = false
	var area: Rect2i = rect.intersection(Rect2i(0, 0, forest.width, forest.height))
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var t: Vector2i = Vector2i(x, y)
			if tree_kind(t) > TREE_NONE:
				set_tree_kind(t, TREE_NONE)
				changed = true
	if changed:
		forest_changed.emit(area)


func clear_trees_on_tiles(tiles: Array[Vector2i]) -> void:
	if tiles.is_empty():
		return
	var lo: Vector2i = Vector2i(forest.width, forest.height)
	var hi: Vector2i = Vector2i(-1, -1)
	for t: Vector2i in tiles:
		if tree_kind(t) > TREE_NONE:
			set_tree_kind(t, TREE_NONE)
			lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
			hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	if hi.x >= lo.x:
		forest_changed.emit(Rect2i(lo, hi - lo + Vector2i.ONE))


func _style_new_building(world: SimWorld, bid: int) -> void:
	if not world.buildings.has(bid):
		return
	var b: Dictionary = world.buildings[bid] as Dictionary
	var s: String = districts.style_at(b["origin"] as Vector2i)
	if s != "default":
		b["district_style"] = s
	_theme_building(b, s)


## After painting or changing styles, existing buildings get the look of their district.
func _restyle_all(world: SimWorld) -> void:
	for bid_v: Variant in world.buildings.keys():
		var b: Dictionary = world.buildings[bid_v] as Dictionary
		var s: String = districts.style_at(b["origin"] as Vector2i)
		var old: String = str(b.get("district_style", "default"))
		var old_theme: String = str(b.get("theme", ""))
		if s != old:
			if s == "default":
				b.erase("district_style")
			else:
				b["district_style"] = s
		_theme_building(b, s)
		if s != old or old_theme != str(b.get("theme", "")):
			world.building_state_changed.emit(int(bid_v))


## Sets or clears the theme of one building from the city theme, the mix and its district.
func _theme_building(b: Dictionary, district_style: String) -> void:
	var t: String = CityThemes.resolve(city_theme, mono_colour, theme_mix, district_style, int(b.get("id", 0)))
	if t.is_empty():
		b.erase("theme")
	else:
		b["theme"] = t


## Changes the look of the whole city. Buildings are repainted; who lives and works in them stays as it was.
func set_city_theme(world: SimWorld, theme: String, mix: Dictionary = {}, colour: String = "") -> void:
	if theme != CityThemes.CLASSIC and theme != CityThemes.MIXED and not CityThemes.is_theme(theme):
		return
	city_theme = theme
	theme_mix = mix.duplicate()
	if not colour.is_empty():
		mono_colour = colour.trim_prefix("#")
	_restyle_all(world)


func step_day(world: SimWorld) -> void:
	var sun: float = weather.solar_factor()
	var breeze: float = weather.wind_factor()
	weather.step_day(world)
	if not is_equal_approx(sun, weather.solar_factor()) or not is_equal_approx(breeze, weather.wind_factor()):
		world.utilities.weather_changed(world)
	disasters.step_day(world)


func step_month(world: SimWorld) -> void:
	districts.apply_policies(world)
	disasters.step_month(world)
	_settle_commuters(world)
	region_bonus = region_bonus # set by the game when it opens the city
	if not scenario.active_id.is_empty():
		scenario.step_month(world)
	achievements.evaluate(world)
	season_warning = world.utilities.season_demand_warning(world)
	if not region_pack_id.is_empty():
		RegionPacks.step_month(world)


func _settle_commuters(world: SimWorld) -> void:
	last_commute_net = 0
	if world.neighbours.connected.is_empty():
		commute_out = 0
		commute_in = 0
		return
	var unemployed: float = maxf(0.0, float(world.traffic.unemployed_workers))
	var out_paid: int = mini(commute_out * COMMUTE_UNIT, int(unemployed))
	if neighbour_openings >= 0:
		out_paid = mini(out_paid, neighbour_openings)
	# People can only come to work here when companies want more workers.
	var wanted: float = maxf(world.demand_model.bar_c, world.demand_model.bar_i)
	var in_paid: int = mini(commute_in * COMMUTE_UNIT, roundi(wanted * 400.0))
	if neighbour_seekers >= 0:
		in_paid = mini(in_paid, neighbour_seekers)
	last_commute_net = (out_paid + in_paid) * COMMUTE_PAY / 4 - (commute_out + commute_in) * 25
	world.funds += last_commute_net


## Plain sentences about who trades with whom this month, for the Region tab: what comes in, what goes out, and with which cities.
func trade_lines(world: SimWorld) -> Array[String]:
	var out: Array[String] = []
	var n: NeighbourSystem = world.neighbours
	if n.connected.is_empty():
		return out
	var names: PackedStringArray = PackedStringArray()
	for side: String in n.connected:
		names.append(str(n.city_names.get(side, side)))
	var who: String = " and ".join(names)
	for what: String in ["power", "water"]:
		if n.units("buy_" + what) > 0:
			out.append("%s sells you %d %s" % [who, n.units("buy_" + what), what])
		if n.units("sell_" + what) > 0:
			out.append("You sell %s %d %s" % [who, n.units("sell_" + what), what])
	if n.count("export_garbage") > 0:
		out.append("%s takes %d loads of your garbage" % [who, n.units("export_garbage")])
	if commute_out > 0:
		out.append("%d of your workers go to jobs in %s" % [commute_out * COMMUTE_UNIT, who])
	if commute_in > 0:
		out.append("%d people from %s work here" % [commute_in * COMMUTE_UNIT, who])
	for k: String in ResourceSystem.STOCKS:
		var sold: int = int(world.deposits.sold_last.get(k, 0))
		if sold > 0:
			out.append("%s buys %d %s from you" % [who, sold, String(ResourceSystem.PRODUCT[k]).to_lower()])
	var shoppers: int = roundi(world.shoppers_next_door())
	if shoppers > 0:
		out.append("People from %s shop here (about %d shop jobs)" % [who, shoppers])
	if world.specialisations.amounts.get("tourism", 0.0) > 0.0:
		out.append("%d visitors a month come to see your sights" % roundi(float(world.specialisations.amounts["tourism"])))
		if world.specialisations.guests(world) >= 1.0:
			out.append("%d of them stay the night in your hotels" % roundi(world.specialisations.guests(world)))
	return out


func set_commuters(world: SimWorld, out_count: int, in_count: int) -> bool:
	if world.neighbours.connected.is_empty():
		return false
	commute_out = clampi(out_count, 0, MAX_COMMUTE)
	commute_in = clampi(in_count, 0, MAX_COMMUTE)
	return true


## Numbers that scenario goals and achievements look at.
func stat(world: SimWorld, name: String) -> float:
	var pop: float = float(world.demand_model.pop_total)
	match name:
		"population":
			return pop
		"homeless":
			return float(world.housing.homeless)
		"slum":
			return float(world.slums.people())
		"funds":
			return float(world.funds)
		"net":
			return float(world.budget.last_net)
		"rating":
			return world.civics.rating
		"education":
			return world.civics.education
		"health":
			return world.civics.health
		"crime":
			return world.civics.avg_crime
		"air":
			return world.civics.avg_air
		"buildings":
			return float(world.buildings.size())
		"tourists":
			return float(world.specialisations.amounts.get("tourism", 0.0))
		"riders":
			return world.transit.total_daily_riders
		"wonders":
			return float(MegaProjects.ids(world).filter(func(id: String) -> bool: return MegaProjects.finished(world, id)).size())
		"years":
			return float(world.month_count / 12)
		"neighbours":
			return float(world.neighbours.connected.size())
		"deals":
			var n: int = 0
			for v: Variant in world.neighbours.deals.values():
				n += int(v)
			return float(n)
		"districts":
			return float(districts.districts.size())
		"terrain_edits":
			return float(terrain_edits)
		"forest":
			return float(forest_count)
		"fires_saved":
			return float(world.fires.saved_total)
		"disasters_survived":
			return float(disasters.history.size())
		"clean_pop":
			return pop if world.civics.avg_air <= 10.0 else 0.0
		"safe_pop":
			return pop if world.civics.avg_crime <= 15.0 else 0.0
		"scenarios_won":
			return float(scenarios_won_total + (1 if scenario.status == "won" else 0))
		"region_cities":
			return float(region_cities)
		"months":
			return float(world.month_count)
		"loans":
			return float(world.budget.loans.size())
		"upkeep":
			return float(world.budget.last_road_upkeep + world.budget.last_utility_upkeep + world.budget.last_service_upkeep)
		"life_expectancy":
			return world.civics.life_expectancy()
		"policies":
			return float(world.policies.active.size())
		"max_tax":
			var highest: float = 0.0
			for cat: int in [Zones.Category.RESIDENTIAL, Zones.Category.COMMERCIAL, Zones.Category.INDUSTRIAL]:
				for tier: int in [1, 2, 3]:
					highest = maxf(highest, world.demand_model.get_tax_rate(cat, tier))
			return highest
		"abandoned", "poor_towers", "rich_villas", "taller_homes", "heavy_industry":
			return float(_count_buildings(world, name))
	if name.begins_with("service:"):
		return float(world.services.count_built(name.trim_prefix("service:")))
	return 0.0


func _count_buildings(world: SimWorld, kind: String) -> int:
	var n: int = 0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var cat: int = int(b.get("zone_cat", 0))
		var density: int = int(b.get("density", 1))
		var tier: int = int(b.get("tier", 1))
		var home: bool = cat == Zones.Category.RESIDENTIAL
		match kind:
			"abandoned":
				n += int(bool(b.get("abandoned", false)))
			"poor_towers":
				n += int(home and density == 3 and tier == 1)
			"rich_villas":
				n += int(home and density == 1 and tier == 3)
			"taller_homes":
				n += int(home and density >= 2)
			"heavy_industry":
				n += int(cat == Zones.Category.INDUSTRIAL and density == 3)
	return n


func to_dict() -> Dictionary:
	return {
		"founded": founded, "terrain_edits": terrain_edits, "districts": districts.to_dict(), "weather": weather.to_dict(),
		"disasters": disasters.to_dict(), "resources": resources.to_dict(), "land_from_region": land_from_region, "region_land_version": region_land_version, "land_gen": land_gen.duplicate(), "land_rect": land_rect, "border_stubs": border_stubs.duplicate(), "region_demand": region_demand.duplicate(), "forest": forest.to_bytes(), "forest_count": forest_count,
		"scenario": {"id": scenario.active_id, "status": scenario.status, "start": scenario.start_month, "progress": scenario.progress.duplicate()},
		"scenario_def": scenario_def.duplicate(true), "achievements": achievements.unlocked.duplicate(),
		"region_seed": region_seed, "plot_id": plot_id, "region_bonus": region_bonus, "neighbour_supply": neighbour_supply.duplicate(true), "region_exports": region_exports.duplicate(), "empty_sides": empty_sides.duplicate(), "market_capacity": market_capacity.duplicate(), "air_drift": air_drift, "regional_airport": regional_airport, "region_towns": region_towns, "region_projects": region_projects.duplicate(), "visitor_pool": visitor_pool, "goods_demand": goods_demand, "neighbour_openings": neighbour_openings, "neighbour_seekers": neighbour_seekers,
		"commute_out": commute_out, "commute_in": commute_in,
		"region_pack_id": region_pack_id, "region_city_id": region_city_id,
		"region_landmarks": region_landmarks.duplicate(true), "region_pack_deals": region_pack_deals.duplicate(true),
		"region_pack_seasonal": region_pack_seasonal.duplicate(true),
		"city_theme": city_theme, "waiting_zones": waiting_zones.duplicate(true), "theme_mix": theme_mix.duplicate(), "mono_colour": mono_colour,
		"climate": climate, "season_warning": season_warning,
	}


func from_dict(d: Dictionary) -> void:
	founded = bool(d.get("founded", false))
	waiting_zones.assign(d.get("waiting_zones", []) as Array)
	city_theme = str(d.get("city_theme", CityThemes.CLASSIC))
	theme_mix = (d.get("theme_mix", {}) as Dictionary).duplicate()
	mono_colour = str(d.get("mono_colour", ""))
	terrain_edits = int(d.get("terrain_edits", 0))
	districts.from_dict(d.get("districts", {}) as Dictionary)
	weather.from_dict(d.get("weather", {}) as Dictionary)
	climate = str(d.get("climate", "temperate"))
	weather.set_climate(climate)
	season_warning = str(d.get("season_warning", ""))
	disasters.from_dict(d.get("disasters", {}) as Dictionary)
	resources.from_dict(d.get("resources", {}) as Dictionary)
	land_from_region = bool(d.get("land_from_region", false))
	region_land_version = int(d.get("region_land_version", 1))
	land_gen = (d.get("land_gen", {}) as Dictionary).duplicate()
	land_rect = d.get("land_rect", Rect2i()) as Rect2i
	border_stubs = (d.get("border_stubs", {}) as Dictionary).duplicate()
	region_demand = (d.get("region_demand", {}) as Dictionary).duplicate()
	var fb: Variant = d.get("forest")
	if fb is PackedByteArray:
		forest.from_bytes(fb as PackedByteArray)
	forest_count = int(d.get("forest_count", 0))
	var sc: Dictionary = d.get("scenario", {}) as Dictionary
	scenario.active_id = str(sc.get("id", ""))
	scenario.status = str(sc.get("status", ""))
	scenario.start_month = int(sc.get("start", 0))
	scenario.progress.assign(sc.get("progress", []) as Array)
	scenario_def = (d.get("scenario_def", {}) as Dictionary).duplicate(true)
	achievements.unlocked.assign(d.get("achievements", []) as Array)
	region_seed = int(d.get("region_seed", 0))
	plot_id = int(d.get("plot_id", -1))
	region_bonus = int(d.get("region_bonus", 0))
	neighbour_supply = (d.get("neighbour_supply", {}) as Dictionary).duplicate(true)
	region_exports = (d.get("region_exports", {}) as Dictionary).duplicate()
	empty_sides.assign(d.get("empty_sides", []) as Array)
	market_capacity = (d.get("market_capacity", {}) as Dictionary).duplicate()
	air_drift = float(d.get("air_drift", 0.0))
	regional_airport = bool(d.get("regional_airport", false))
	region_towns = int(d.get("region_towns", 0))
	region_projects = (d.get("region_projects", []) as Array).duplicate()
	visitor_pool = int(d.get("visitor_pool", -1))
	goods_demand = int(d.get("goods_demand", -1))
	neighbour_openings = int(d.get("neighbour_openings", -1))
	neighbour_seekers = int(d.get("neighbour_seekers", -1))
	commute_out = int(d.get("commute_out", 0))
	commute_in = int(d.get("commute_in", 0))
	region_pack_id = str(d.get("region_pack_id", ""))
	region_city_id = str(d.get("region_city_id", ""))
	region_landmarks.assign(d.get("region_landmarks", []) as Array)
	region_pack_deals.assign(d.get("region_pack_deals", []) as Array)
	region_pack_seasonal = (d.get("region_pack_seasonal", {}) as Dictionary).duplicate(true)
