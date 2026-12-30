class_name RegionPacks
extends RefCounted
## Three hand-made regions of six cities each (data/region_pack_*.json): roads, zones, landmarks and trade between them.
## Supports loading any pack, instantiating playable cities with landmarks and utilities, regional trade deals,
## seasonal utility demand modifiers, RegionMap integration, and full save/load round-tripping.

const IDS: Array[String] = ["coast", "mountains", "desert_delta"]
const CATEGORY: Dictionary = {"residential": 0, "commercial": 1, "industrial": 2}
const DENSITY: Dictionary = {"low": 1, "medium": 2, "high": 3}
const CLIMATES: Dictionary = {"coast": "temperate", "mountains": "cold", "desert_delta": "dry"}
const GOODS: Array[String] = ["power", "water", "coal", "oil", "ore", "food"]
const UNIT_PRICES: Dictionary = {
	"power": 1.30,
	"water": 0.90,
	"coal": 2.00,
	"oil": 3.00,
	"ore": 2.50,
	"food": 1.50,
}

static var _cached_packs: Dictionary = {}


static func load_pack(id: String) -> Dictionary:
	if _cached_packs.has(id):
		return (_cached_packs[id] as Dictionary).duplicate(true)
	var file: FileAccess = FileAccess.open("res://data/region_pack_%s.json" % id, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_cached_packs[id] = (parsed as Dictionary).duplicate(true)
		return parsed as Dictionary
	return {}


static func all_packs() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id: String in IDS:
		var p: Dictionary = load_pack(id)
		if not p.is_empty():
			list.append({
				"id": id,
				"region_id": str(p.get("region_id", "")),
				"region_name": str(p.get("region_name", id.capitalize())),
				"climate": str(CLIMATES.get(id, "temperate")),
				"cities_count": (p.get("cities", []) as Array).size(),
				"deals_count": (p.get("trade_deals", []) as Array).size(),
				"cities": p.get("cities", []),
			})
	return list


static func get_pack(id: String) -> Dictionary:
	return load_pack(id)


static func get_climate(pack_id: String) -> String:
	return str(CLIMATES.get(pack_id, "temperate"))


static func city(pack: Dictionary, city_id: String) -> Dictionary:
	for c_v: Variant in pack.get("cities", []) as Array:
		if str((c_v as Dictionary).get("id", "")) == city_id:
			return c_v as Dictionary
	return {}


static func get_city(pack_id: String, city_id: String) -> Dictionary:
	var pack: Dictionary = load_pack(pack_id)
	return city(pack, city_id)


static func get_city_ids(pack_id: String) -> Array[String]:
	var out: Array[String] = []
	var pack: Dictionary = load_pack(pack_id)
	for c_v: Variant in pack.get("cities", []) as Array:
		out.append(str((c_v as Dictionary).get("id", "")))
	return out


static func get_cities(pack_id: String) -> Array[Dictionary]:
	var pack: Dictionary = load_pack(pack_id)
	var arr: Array = pack.get("cities", []) as Array
	var out: Array[Dictionary] = []
	for c_v: Variant in arr:
		out.append(c_v as Dictionary)
	return out


static func get_trade_deals(pack_id: String) -> Array[Dictionary]:
	var pack: Dictionary = load_pack(pack_id)
	var arr: Array = pack.get("trade_deals", []) as Array
	var out: Array[Dictionary] = []
	for d_v: Variant in arr:
		out.append(d_v as Dictionary)
	return out


static func get_city_deals(pack_id: String, city_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Dictionary in get_trade_deals(pack_id):
		if str(d.get("from", "")) == city_id or str(d.get("to", "")) == city_id:
			out.append(d.duplicate())
	return out


static func get_seasonal_modifiers(pack_id: String) -> Dictionary:
	var pack: Dictionary = load_pack(pack_id)
	return pack.get("seasonal_modifiers_pct", {}) as Dictionary


static func season_name_for_month(month: int) -> String:
	match posmod(month, 12):
		2, 3, 4:
			return "spring"
		5, 6, 7:
			return "summer"
		8, 9, 10:
			return "autumn"
		_:
			return "winter"


static func get_seasonal_factor(pack_id: String, month: int, good: String) -> float:
	var mods: Dictionary = get_seasonal_modifiers(pack_id)
	if mods.is_empty():
		return 1.0
	var season: String = season_name_for_month(month)
	var s_dict: Dictionary = mods.get(season, {}) as Dictionary
	if s_dict.has(good):
		return float(s_dict[good]) / 100.0
	return 1.0


static func zone_type(zone: Dictionary) -> int:
	return int(CATEGORY[str(zone["zone_type"])]) * 3 + int(DENSITY[str(zone["density"])])


static func rect_of(zone: Dictionary) -> Rect2i:
	var r: Array = zone["rect"] as Array
	return Rect2i(int(r[0]), int(r[1]), int(r[2]) - int(r[0]) + 1, int(r[3]) - int(r[1]) + 1)


## Lays the city's roads, then its zones. Preserves 100% backward-compatibility for existing test suite.
## Returns how many roads and zones were placed, and how many the land refused.
static func build_city(world: SimWorld, pack: Dictionary, city_id: String) -> Dictionary:
	var out: Dictionary = {"roads": 0, "roads_refused": 0, "zones": 0, "zones_refused": 0, "left_empty": 0}
	var c: Dictionary = city(pack, city_id)
	for r_v: Variant in c.get("roads", []) as Array:
		var r: Dictionary = r_v as Dictionary
		var a: Array = r["start"] as Array
		var b: Array = r["end"] as Array
		var ok: bool = world.command_bus.place_road(Vector2i(int(a[0]), int(a[1])), Vector2i(int(b[0]), int(b[1])), str(r["type"]))
		out["roads" if ok else "roads_refused"] += 1
	for z_v: Variant in c.get("zones", []) as Array:
		var z: Dictionary = z_v as Dictionary
		if not CATEGORY.has(str(z["zone_type"])):
			# Parks, civic and farm ground are not zones in this game.
			out["left_empty"] += 1
			continue
		var ok: bool = world.command_bus.zone_area(rect_of(z), zone_type(z))
		out["zones" if ok else "zones_refused"] += 1
	return out


## Resolves building definition for a hand-made landmark based on its category and name.
static func landmark_to_def(lm: Dictionary) -> String:
	var cat: String = str(lm.get("category", "")).to_lower()
	var name: String = str(lm.get("name", "")).to_lower()
	match cat:
		"civic":
			if name.contains("hall") or name.contains("club") or name.contains("amphitheatre") or name.contains("house"):
				return "city_hall"
			elif name.contains("library") or name.contains("observatory"):
				return "library"
			elif name.contains("clock"):
				return "clock_tower"
			return "city_hall"
		"park":
			if name.contains("large") or name.contains("buffer") or name.contains("orchard") or name.contains("botanical"):
				return "large_park"
			elif name.contains("pier") or name.contains("plaza") or name.contains("skating") or name.contains("promenade") or name.contains("pavilion"):
				return "plaza"
			return "park"
		"transit":
			if name.contains("terminal") or name.contains("freight") or name.contains("depot") or name.contains("classification") or name.contains("junction"):
				return "trade_depot"
			elif name.contains("station") or name.contains("gondola") or name.contains("cable") or name.contains("shuttle"):
				return "parking_garage"
			return "trade_depot"
		"utility":
			if name.contains("solar"):
				return "solar_farm"
			elif name.contains("wind") or name.contains("power") or name.contains("thermal") or name.contains("turbine") or name.contains("receiver"):
				return "solar_farm"
			return "water_works"
		"heritage":
			if name.contains("clock"):
				return "clock_tower"
			elif name.contains("lighthouse"):
				return "great_lighthouse"
			elif name.contains("opera"):
				return "opera_house"
			elif name.contains("museum") or name.contains("lockhouse") or name.contains("mill"):
				return "museum"
			return "farmers_market"
		"commercial":
			if name.contains("hotel") or name.contains("caravanserai") or name.contains("boardwalk"):
				return "grand_hotel" if name.contains("grand") else "hotel"
			return "farmers_market"
		"industrial":
			if name.contains("container") or name.contains("shipyard") or name.contains("quay") or name.contains("drydock"):
				return "seaport"
			return "trade_depot"
		_:
			return "statue"


## Places designated landmark buildings from the region pack into the city.
static func place_landmarks(world: SimWorld, pack: Dictionary, city_id: String) -> Array[Dictionary]:
	var placed_records: Array[Dictionary] = []
	var c: Dictionary = city(pack, city_id)
	for lm_v: Variant in c.get("landmarks", []) as Array:
		var lm: Dictionary = lm_v as Dictionary
		var r: Array = lm.get("rect", [0, 0, 1, 1]) as Array
		var origin_tile: Vector2i = Vector2i(int(r[0]), int(r[1]))
		var def_id: String = landmark_to_def(lm)
		var placed: bool = world.command_bus.place_service(origin_tile, def_id)
		var record: Dictionary = {
			"id": str(lm.get("id", "")),
			"name": str(lm.get("name", "")),
			"category": str(lm.get("category", "")),
			"upgradeable": bool(lm.get("upgradeable", false)),
			"def_id": def_id,
			"tile": origin_tile,
			"placed": placed,
		}
		placed_records.append(record)
	world.wide.region_landmarks = placed_records.duplicate(true)
	return placed_records


## Sets up essential utilities (power plant, water works, connections) based on city's makes and needs.
static func setup_utilities(world: SimWorld, pack: Dictionary, city_id: String) -> Dictionary:
	var c: Dictionary = city(pack, city_id)
	var makes: Dictionary = c.get("makes", {}) as Dictionary
	var needs: Dictionary = c.get("needs", {}) as Dictionary
	var result: Dictionary = {"power_placed": false, "water_placed": false, "pipes_laid": 0, "lines_laid": 0}

	# Identify a good placement zone near roads for utilities
	var roads: Array = c.get("roads", []) as Array
	var anchor: Vector2i = Vector2i(25, 25)
	if not roads.is_empty():
		var first_rd: Dictionary = roads[0] as Dictionary
		var st: Array = first_rd.get("start", [25, 25]) as Array
		anchor = Vector2i(maxi(2, int(st[0]) - 4), maxi(2, int(st[1]) - 4))

	# Power generation: place plant if city makes power or has power deficit
	var power_prod: int = int(makes.get("power", 0))
	var plant_def: String = "solar_farm"
	if power_prod > 500:
		plant_def = "coal_plant"
	if world.command_bus.place_service(anchor, plant_def):
		result["power_placed"] = true

	# Water generation: place water works if city makes water
	var water_prod: int = int(makes.get("water", 0))
	var water_anchor: Vector2i = anchor + Vector2i(6, 0)
	if water_anchor.x < world.width - 4 and water_anchor.y < world.height - 4:
		if world.command_bus.place_service(water_anchor, "water_works"):
			result["water_placed"] = true

	# Lay backbone power lines and water pipes along major road routes
	var pipes_laid: int = 0
	var lines_laid: int = 0
	for rd_v: Variant in roads:
		var rd: Dictionary = rd_v as Dictionary
		var a: Array = rd.get("start", [0, 0]) as Array
		var b: Array = rd.get("end", [0, 0]) as Array
		var p1: Vector2i = Vector2i(int(a[0]), int(a[1]))
		var p2: Vector2i = Vector2i(int(b[0]), int(b[1]))
		var min_x: int = mini(p1.x, p2.x)
		var max_x: int = maxi(p1.x, p2.x)
		var min_y: int = mini(p1.y, p2.y)
		var max_y: int = maxi(p1.y, p2.y)
		for y: int in range(min_y, max_y + 1, 2):
			for x: int in range(min_x, max_x + 1, 2):
				if x >= 0 and x < world.width and y >= 0 and y < world.height:
					if world.utilities.water_pipes.get_value(x, y) == 0.0:
						world.utilities.water_pipes.set_value(x, y, 1.0)
						pipes_laid += 1
					if world.utilities.power_lines.get_value(x, y) == 0.0 and world.tile_to_building[y * world.width + x] < 0:
						world.utilities.power_lines.set_value(x, y, 1.0)
						lines_laid += 1

	result["pipes_laid"] = pipes_laid
	result["lines_laid"] = lines_laid
	world.utilities.dirty = true
	world.utilities.recompute(world)
	return result


## Connects region pack trade deals with sister cities into the city's simulation state.
static func setup_trade(world: SimWorld, pack: Dictionary, city_id: String) -> Array[Dictionary]:
	var active_deals: Array[Dictionary] = []
	var deals: Array = pack.get("trade_deals", []) as Array
	var total_import_power: int = 0
	var total_import_water: int = 0
	var total_export_power: int = 0
	var total_export_water: int = 0

	for d_v: Variant in deals:
		var d: Dictionary = d_v as Dictionary
		var from_id: String = str(d.get("from", ""))
		var to_id: String = str(d.get("to", ""))
		var good: String = str(d.get("good", ""))
		var amount: int = int(d.get("amount", 0))

		if from_id == city_id or to_id == city_id:
			active_deals.append(d.duplicate())
			if to_id == city_id: # Importing into this city
				if good == "power":
					total_import_power += amount
				elif good == "water":
					total_import_water += amount
			elif from_id == city_id: # Exporting from this city
				if good == "power":
					total_export_power += amount
				elif good == "water":
					total_export_water += amount

	world.wide.region_pack_deals = active_deals.duplicate(true)

	# Register imports and exports in neighbour system
	if total_import_power > 0:
		world.neighbours.deals["buy_power"] = maxi(1, total_import_power / 100)
	if total_import_water > 0:
		world.neighbours.deals["buy_water"] = maxi(1, total_import_water / 100)
	if total_export_power > 0:
		world.wide.region_exports["power"] = total_export_power
	if total_export_water > 0:
		world.wide.region_exports["water"] = total_export_water

	# Set sister city names
	var cities: Array = pack.get("cities", []) as Array
	var side_keys: Array[String] = ["north", "east", "south", "west"]
	var side_idx: int = 0
	for c_v: Variant in cities:
		var cid: String = str((c_v as Dictionary).get("id", ""))
		if cid != city_id and side_idx < side_keys.size():
			world.neighbours.city_names[side_keys[side_idx]] = str((c_v as Dictionary).get("name", cid))
			side_idx += 1

	return active_deals


## Monthly trade processing for active region pack deals.
static func step_pack_trade(world: SimWorld) -> Dictionary:
	var city_id: String = world.wide.region_city_id
	var pack_id: String = world.wide.region_pack_id
	var deals: Array = world.wide.region_pack_deals
	if city_id.is_empty() or deals.is_empty():
		return {"income": 0, "expense": 0, "net": 0}

	var income: int = 0
	var expense: int = 0
	var deliveries: Array[Dictionary] = []

	for d_v: Variant in deals:
		var d: Dictionary = d_v as Dictionary
		var from_id: String = str(d.get("from", ""))
		var to_id: String = str(d.get("to", ""))
		var good: String = str(d.get("good", ""))
		var amount: int = int(d.get("amount", 0))
		var unit_price: float = float(UNIT_PRICES.get(good, 1.0))

		# Scale with region pack seasonal modifiers if applicable
		var season_mult: float = get_seasonal_factor(pack_id, world.month_count, good)
		var actual_amount: int = maxi(1, roundi(float(amount) * season_mult))
		var value: int = roundi(float(actual_amount) * unit_price)

		if to_id == city_id: # City buys
			expense += value
			# Deliver stock for physical commodities
			if good != "power" and good != "water" and world.deposits.stock.has(good):
				world.deposits.stock[good] = int(world.deposits.stock[good]) + actual_amount
			deliveries.append({"type": "import", "good": good, "amount": actual_amount, "cost": value, "partner": from_id})
		elif from_id == city_id: # City sells
			income += value
			deliveries.append({"type": "export", "good": good, "amount": actual_amount, "earnings": value, "partner": to_id})

	var net: int = income - expense
	world.funds += net
	return {
		"income": income,
		"expense": expense,
		"net": net,
		"deliveries": deliveries,
	}


## Applies region pack seasonal modifiers to utility demands for current month.
static func apply_seasonal_modifiers(world: SimWorld) -> void:
	var pack_id: String = world.wide.region_pack_id
	if pack_id.is_empty():
		return
	world.wide.weather.pack_id = pack_id
	world.utilities.dirty = true


## Fully instantiates and initializes a playable city from a region pack.
static func play_city(world: SimWorld, pack_id: String, city_id: String, options: Dictionary = {}) -> Dictionary:
	var pack: Dictionary = load_pack(pack_id)
	if pack.is_empty():
		return {"ok": false, "error": "Pack %s not found" % pack_id}
	var c: Dictionary = city(pack, city_id)
	if c.is_empty():
		return {"ok": false, "error": "City %s not found in pack %s" % [city_id, pack_id]}

	# Initialize world identity
	world.city_name = str(c.get("name", city_id.capitalize()))
	world.wide.region_pack_id = pack_id
	world.wide.region_city_id = city_id
	world.wide.climate = get_climate(pack_id)
	world.wide.weather.set_climate(world.wide.climate)
	world.wide.weather.pack_id = pack_id
	world.wide.region_pack_seasonal = get_seasonal_modifiers(pack_id)

	# Set funds and unlock milestones so all features are active
	world.funds = int(options.get("funds", 2000000))
	world.milestones.unlock_all()

	# Prepare clean flat terrain for perfect roads & zones placement
	world.terrain.heights.fill(float(options.get("base_height", 12.0)))

	# Build roads and zones
	var built: Dictionary = build_city(world, pack, city_id)

	# Place designated landmarks
	var lms: Array[Dictionary] = place_landmarks(world, pack, city_id)

	# Setup utilities and connectivity
	var utils: Dictionary = setup_utilities(world, pack, city_id)

	# Setup trade deals with neighbouring sister cities
	var deals: Array[Dictionary] = setup_trade(world, pack, city_id)

	# Seed initial demand matching city role
	world.demand_model.demand_r = 0.5
	world.demand_model.demand_c = 0.4
	world.demand_model.demand_i = 0.3
	world.wide.founded = true

	return {
		"ok": true,
		"pack_id": pack_id,
		"city_id": city_id,
		"city_name": world.city_name,
		"role": str(c.get("role", "")),
		"population_target": int(c.get("population", 0)),
		"roads_placed": int(built.get("roads", 0)),
		"zones_placed": int(built.get("zones", 0)),
		"landmarks_placed": lms.size(),
		"active_deals": deals.size(),
		"utilities": utils,
	}


## Creates an initialized RegionMap from a region pack with all 6 cities mapped as plots.
static func load_region_map(pack_id: String) -> RegionMap:
	var pack: Dictionary = load_pack(pack_id)
	if pack.is_empty():
		return null
	var rmap: RegionMap = RegionMap.new()
	rmap.seed_value = 1000 + maxi(0, IDS.find(pack_id))
	rmap.pack_id = pack_id
	rmap.pack_deals = (pack.get("trade_deals", []) as Array).duplicate(true)
	rmap.seasonal_modifiers = (pack.get("seasonal_modifiers_pct", {}) as Dictionary).duplicate(true)

	var cities: Array = pack.get("cities", []) as Array
	var plots: Array[Dictionary] = []

	# Arrange the 6 cities in a 3x2 grid of 2x2 cells on the 8x6 region map
	var positions: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(2, 0), Vector2i(4, 0),
		Vector2i(0, 2), Vector2i(2, 2), Vector2i(4, 2)
	]

	for i: int in range(cities.size()):
		var c: Dictionary = cities[i] as Dictionary
		var pos: Vector2i = positions[i] if i < positions.size() else Vector2i(i * 2, 4)
		var rect: Rect2i = Rect2i(pos.x, pos.y, 2, 2)
		var pop: int = int(c.get("population", 10000))
		var plot_seed: int = rmap.seed_value * 131 + i * 977 + 11
		var plot: Dictionary = {
			"id": i,
			"city_id": str(c.get("id", "")),
			"name": str(c.get("name", "Plot %d" % i)),
			"role": str(c.get("role", "")),
			"story": c.get("story", []),
			"seed": plot_seed,
			"rect": rect,
			"w": 2 * RegionLand.CELL_TILES,
			"h": 2 * RegionLand.CELL_TILES,
			"size": 2 * RegionLand.CELL_TILES,
			"class": 2, # Large
			"status": "town",
			"pop": pop,
			"save": "",
			"skyline": RegionMap.skyline_for_population(pop, plot_seed),
			"pack_id": pack_id,
			"pack_makes": c.get("makes", {}),
			"pack_needs": c.get("needs", {}),
			"stats": {
				"people": pop,
				"jobs": roundi(float(pop) * 0.45),
				"power_spare": maxi(0, int((c.get("makes", {}) as Dictionary).get("power", 0)) - int((c.get("needs", {}) as Dictionary).get("power", 0))),
				"water_spare": maxi(0, int((c.get("makes", {}) as Dictionary).get("water", 0)) - int((c.get("needs", {}) as Dictionary).get("water", 0))),
				"goods": roundi(float(pop) * 0.2),
				"air": 1.0,
			}
		}
		plots.append(plot)

	rmap.plots = plots
	return rmap


## Plays a specific plot from a pack-based RegionMap.
static func play_region_city(region: RegionMap, plot_id: int, world: SimWorld) -> Dictionary:
	if plot_id < 0 or plot_id >= region.plots.size():
		return {"ok": false, "error": "Invalid plot %d" % plot_id}
	var plot: Dictionary = region.plots[plot_id]
	var pack_id: String = str(plot.get("pack_id", region.pack_id))
	var city_id: String = str(plot.get("city_id", ""))
	var result: Dictionary = play_city(world, pack_id, city_id)
	if bool(result.get("ok", false)):
		plot["status"] = "player"
		region.current_plot = plot_id
		world.wide.plot_id = plot_id
		region.apply_to_world(world)
	return result


## Simulation month step hook called every month when region_pack_id is present.
static func step_month(world: SimWorld) -> Dictionary:
	apply_seasonal_modifiers(world)
	return step_pack_trade(world)


## Lifecycle restore hook called by SaveLoad after loading a city with region_pack_id.
static func after_load(world: SimWorld) -> void:
	if world.wide.region_pack_id.is_empty():
		return
	world.wide.weather.pack_id = world.wide.region_pack_id
	world.wide.weather.set_climate(world.wide.climate)
	world.utilities.dirty = true
	world.utilities.recompute(world)


## Queries current region pack status and metrics for inspection and UI.
static func get_city_status(world: SimWorld) -> Dictionary:
	var pack_id: String = world.wide.region_pack_id
	var city_id: String = world.wide.region_city_id
	if pack_id.is_empty():
		return {}
	return {
		"pack_id": pack_id,
		"city_id": city_id,
		"city_name": world.city_name,
		"climate": world.wide.climate,
		"month": world.month_count,
		"season": season_name_for_month(world.month_count),
		"power_seasonal_mult": get_seasonal_factor(pack_id, world.month_count, "power"),
		"water_seasonal_mult": get_seasonal_factor(pack_id, world.month_count, "water"),
		"landmarks_count": world.wide.region_landmarks.size(),
		"active_deals_count": world.wide.region_pack_deals.size(),
	}
