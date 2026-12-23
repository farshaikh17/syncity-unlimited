extends SceneTree
## Plays 10 years (or YEARS=30, and another city with SEED=7) the way a careful new player would (only player commands, default money and locked milestones) and
## prints a yearly table. Run: godot --headless --path . --script res://tools/playtest.gd [-- <path to save the city to>]
## The player follows the hints of the game: it adds what is missing, answers what holds growth back, and spends what it earns.

const BLOCK_W: int = 13
const BLOCK_H: int = 5
const ORIGIN: Vector2i = Vector2i(20, 20)
const COLUMNS: int = 17
const FAR_ROW: int = 28 # industry starts here, south of the homes
## What to build when the game says one part of the city can't grow further, best first.
const ANSWERS: Dictionary = {
	"homes": ["stadium", "opera_house", "museum", "large_park", "sports_field", "plaza"],
	"shops": ["clock_tower", "museum", "stadium", "visitor_centre"],
	"offices": ["city_hall", "university", "college", "high_school", "library"],
	"industry": ["trade_depot"],
}
const ONE_EACH: Array[String] = ["stadium", "opera_house", "museum", "clock_tower", "city_hall", "university"]

var world: SimWorld
var blocks: int = 0
var service_blocks: int = 0
var built: Dictionary = {}
var _widened: int = 0
var _used: Dictionary = {}
var _where: Dictionary = {} # service id -> where they stand
var _low: Dictionary = {} # zone category -> blocks of low density that can be zoned denser later
## TOWN=coal, oil or trade plays a town that lives off that speciality; empty plays the ordinary town.
var town: String = OS.get_environment("TOWN")
var _sites: Array[Vector2i] = []
var _depots: int = 0
var _civic_free: Array[Vector2i] = [] # empty 5x4 sites in blocks kept for public buildings


func _init() -> void:
	var years: int = maxi(1, int(OS.get_environment("YEARS"))) if OS.has_environment("YEARS") else 10
	world = SimWorld.new(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 42, 256, 256)
	world.terrain.heights.fill(2.0)
	if OS.has_environment("THEME"):
		world.wide.set_city_theme(world, OS.get_environment("THEME"))
	if town == "coal":
		world.deposits.richness = {"coal": 3, "oil": 0, "ore": 1, "farmland": 1}
	elif town == "oil":
		world.deposits.richness = {"coal": 0, "oil": 3, "ore": 1, "farmland": 1}
	print("| Year | Pop | Jobs | R C I bars | Funds | Net/mo | Power | Water | Abandoned | Milestone | Unemployed, problems |")
	print("|---:|---:|---:|---|---:|---:|---|---|---:|---|---|")
	_add_block(Zones.Type.RESIDENTIAL_LOW)
	_add_block(Zones.Type.INDUSTRIAL_LOW, true)
	_add_block(Zones.Type.COMMERCIAL_LOW)
	world.command_bus.place_service(ORIGIN + Vector2i(-2, 1), "coal_plant")
	world.command_bus.place_service(ORIGIN + Vector2i(-1, 3), "water_tower")
	for month: int in range(1, 12 * years + 1):
		world.tick(30)
		if OS.get_environment("MONTHLY") != "" and month <= 24:
			_print_row("m%d" % month)
		# A richer city gets more done in a month.
		for step: int in range(1 + clampi(world.funds / 30000, 0, 5)):
			_manage()
		_town_step()
		if month % 12 == 0:
			_print_row(str(month / 12))
			if town != "":
				_print_town()
	_print_lots()
	if OS.get_environment("SAVE_TO") != "":
		SaveLoad.save_to_file(world, OS.get_environment("SAVE_TO"))
	quit(0)


## One decision a month: utilities first, then services, then a new block where demand is highest.
func _manage() -> void:
	var utilities: UtilitiesSystem = world.utilities
	var power: Dictionary = utilities.get_balance(world, "power_plant")
	if float(power["use"]) > float(power["supply"]) * 0.8:
		if world.funds > 200000 and world.milestones.is_unlocked("nuclear_plant") and _place_civic("nuclear_plant"):
			return
		if _place_in_service_block("gas_plant") or _place_in_service_block("coal_plant"):
			return
	var water: Dictionary = utilities.get_balance(world, "water_source")
	if float(water["use"]) > float(water["supply"]) * 0.8:
		if world.funds > 60000 and world.milestones.is_unlocked("deep_wells") and _place_civic("deep_wells"):
			return
		if _place_in_service_block("water_tower"):
			return
	if world.civics.dirty_water > 0.2 and world.funds > 60000 and world.milestones.is_unlocked("water_treatment") and int(built.get("water_treatment", 0)) < 8 and _place_civic("water_treatment"):
		return
	if world.funds > 25000 and world.neighbours.connected.size() < 1 + int(world.funds > 90000):
		var edge: Vector2i = Vector2i(0, ORIGIN.y) if world.neighbours.connected.is_empty() else Vector2i(ORIGIN.x, 0)
		if world.command_bus.place_road(ORIGIN, edge, "road"):
			return
	if _widen_roads():
		return
	if world.funds > 12000 and _answer_limits():
		return
	if world.budget.last_net > 150:
		if world.funds > 20000 and _place_large_service():
			return
		if world.civics.garbage_stress > 0.15:
			var big: bool = world.milestones.is_unlocked("waste_plant") and world.funds > 60000
			if _place_far("waste_plant" if big else "landfill"):
				return
		for id: String in _services_wanted():
			if _place_service_near_homes(id):
				built[id] = int(built.get(id, 0)) + 1
				return
	if world.funds > 80000 and world.milestones.is_unlocked("zone_high") and world.demand_model.pop_total > 5000 and _rezone_taller():
		return
	if world.funds < 4000:
		return
	var demand: DemandModel = world.demand_model
	var best: float = maxf(demand.bar_r, maxf(demand.bar_c, demand.bar_i))
	if best < 0.1:
		return
	var density: String = "LOW"
	if world.milestones.is_unlocked("zone_medium") and blocks % 2 == 0:
		density = "MEDIUM"
	if world.milestones.is_unlocked("zone_high") and blocks % 3 == 0:
		density = "HIGH"
	var category: String = "RESIDENTIAL"
	if best == demand.bar_i:
		category = "INDUSTRIAL"
	elif best == demand.bar_c:
		category = "COMMERCIAL"
	_add_block(int(Zones.Type["%s_%s" % [category, density]]), category == "INDUSTRIAL")


## Builds what the game asks for when homes, shops, offices or factories have reached their limit.
func _answer_limits() -> bool:
	for key: String in world.demand_model.held_back:
		for id: String in (ANSWERS[key] as Array):
			var cost: int = int((world.services.get_def(id)).get("cost", 0))
			if cost * 2 > world.funds or (ONE_EACH.has(id) and int(built.get(id, 0)) > 0) or not world.milestones.is_unlocked(id):
				continue
			if _place_civic(id):
				return true
	return false


## Large public buildings stand in blocks of their own, next to the homes.
func _place_civic(id: String) -> bool:
	if _civic_free.is_empty():
		var o: Vector2i = _open_block(false)
		if o.x < 0:
			return false
		_civic_free = [o + Vector2i(1, 1), o + Vector2i(6, 1)]
	if not world.command_bus.place_service(_civic_free[0], id):
		return false
	_civic_free.remove_at(0)
	built[id] = int(built.get(id, 0)) + 1
	return true


## What people are missing most: one building for every so many people, in the order a mayor would add them. Large ones come once
## the city can pay for them.
func _services_wanted() -> Array[String]:
	var out: Array[String] = []
	var pop: int = world.demand_model.pop_total
	for pair: Array in [["park", 120], ["elementary_school", 700], ["health_clinic", 900], ["police_station", 1200], ["fire_station", 1200], ["plaza", 800], ["library", 2500]]:
		if int(built.get(pair[0], 0)) < 1 + pop / int(pair[1]):
			out.append(str(pair[0]))
	return out


## Hospitals, high schools and headquarters need a site of their own.
func _place_large_service() -> bool:
	var pop: int = world.demand_model.pop_total
	for pair: Array in [["high_school", 3000], ["hospital", 6000], ["police_hq", 6000], ["fire_hq", 6000], ["college", 12000], ["large_park", 2500]]:
		var id: String = str(pair[0])
		if pop / int(pair[1]) > int(built.get(id, 0)) and world.milestones.is_unlocked(id) and world.funds > int(world.services.get_def(id).get("cost", 0)) * 2:
			if _place_civic(id):
				return true
	return false


## When a rich city is popular and its low streets have become good places, they may be built taller.
func _rezone_taller() -> bool:
	var d: DemandModel = world.demand_model
	var bars: Dictionary = {"RESIDENTIAL": d.bar_r, "COMMERCIAL": d.bar_c, "INDUSTRIAL": d.bar_i}
	for category: String in ["COMMERCIAL", "INDUSTRIAL", "RESIDENTIAL"]:
		var rects: Array = _low.get(category, []) as Array
		if rects.is_empty() or float(bars[category]) < 0.05:
			continue
		if category == "RESIDENTIAL" and world.traffic.unemployed_workers * 12 > world.traffic.total_workers:
			continue # work first, then more people
		var rect: Rect2i = rects.pop_front() as Rect2i
		return world.command_bus.zone_area(rect, int(Zones.Type[category + "_HIGH"]))
	return false


## Rubbish goes to the empty east side, away from everyone.
func _place_far(id: String) -> bool:
	var o: Vector2i = Vector2i(world.width - 8, 4 + (int(built.get("landfill", 0)) + int(built.get("waste_plant", 0))) * 5)
	if not world.command_bus.place_service(o, id):
		return false
	built[id] = int(built.get(id, 0)) + 1
	return true


var _next_col: Array[int] = [0, 0]


## Homes and shops fill the north, industry the far south so its smoke stays away.
func _add_block(zone: int, far: bool = false) -> void:
	var o: Vector2i = _open_block(far)
	if o.x < 0:
		return
	var rect: Rect2i = Rect2i(o + Vector2i(1, 1), Vector2i(BLOCK_W - 3, BLOCK_H - 1))
	world.command_bus.zone_area(rect, zone)
	var label: String = str(Zones.Type.keys()[zone])
	if not label.ends_with("HIGH"):
		var category: String = label.get_slice("_", 0)
		var list: Array = _low.get(category, []) as Array
		list.append(rect)
		_low[category] = list
	blocks += 1


## Lays the streets of the next block and returns its corner, or (-1, -1) when the land is full.
func _open_block(far: bool) -> Vector2i:
	var half: int = 1 if far else 0
	var slot: int = _next_col[half]
	var row: int = slot / COLUMNS + (FAR_ROW if far else 0)
	var o: Vector2i = ORIGIN + Vector2i((slot % COLUMNS) * BLOCK_W, row * BLOCK_H)
	if o.y + BLOCK_H >= world.height or (not far and row >= FAR_ROW - 2):
		return Vector2i(-1, -1)
	_next_col[half] += 1
	var kind: String = "road" if world.funds > 40000 else "street"
	world.command_bus.place_road(ORIGIN, Vector2i(ORIGIN.x, o.y), kind)
	world.command_bus.place_road(Vector2i(ORIGIN.x, o.y), o + Vector2i(BLOCK_W, 0), kind)
	# Every fourth block joins the row above it, so traffic has more than one way through the city.
	if slot % 4 == 3 and row > 0:
		world.command_bus.place_road(o + Vector2i(BLOCK_W, 0), Vector2i(o.x + BLOCK_W, maxi(ORIGIN.y, o.y - BLOCK_H)), kind)
	return o


## A jammed city gets wider main roads, one long street a month.
func _widen_roads() -> bool:
	if world.funds < 60000 or world.traffic.unemployed_workers * 12 < world.traffic.total_workers:
		return false
	var bottom: int = ORIGIN.y + (_next_col[1] / COLUMNS + FAR_ROW) * BLOCK_H
	while _widened < 3 + COLUMNS / 4:
		var x: int = ORIGIN.x if _widened == 0 else ORIGIN.x + _widened * 4 * BLOCK_W
		_widened += 1
		if x < world.width - 4 and world.command_bus.place_road(Vector2i(x, ORIGIN.y), Vector2i(x, mini(bottom, world.height - 2)), "avenue"):
			return true
	return false


func _place_in_service_block(id: String) -> bool:
	var o: Vector2i = Vector2i(ORIGIN.x - 2 - 3 * (service_blocks / 30), ORIGIN.y + 5 + (service_blocks % 30) * 2)
	if not world.command_bus.place_service(o, id):
		return false
	service_blocks += 1
	return true


## Services go in the strip kept free at the end of each block, as far as possible from the last one of the same kind.
func _place_service_near_homes(id: String) -> bool:
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: int = -1
	var same: Array = _where.get(id, []) as Array
	for row: int in range(FAR_ROW - 2):
		for col: int in range(COLUMNS):
			var key: Vector2i = Vector2i(col, row)
			var o: Vector2i = ORIGIN + Vector2i((col + 1) * BLOCK_W - 2, row * BLOCK_H + 1)
			if _used.has(key) or not world.road_graph.has_road(o + Vector2i(0, -1)):
				continue
			var d: int = 1000 - row # the first one goes to the oldest streets
			for t: Vector2i in same:
				d = mini(d, absi(t.x - o.x) + absi(t.y - o.y))
			if d > best_d:
				best_d = d
				best = key
	if best.x < 0:
		return false
	_used[best] = true
	var spot: Vector2i = ORIGIN + Vector2i((best.x + 1) * BLOCK_W - 2, best.y * BLOCK_H + 1)
	if not world.command_bus.place_service(spot, id) and not world.command_bus.place_service(spot + Vector2i(0, 2), id):
		return false
	same.append(spot)
	_where[id] = same
	return true


func _print_row(label: String) -> void:
	var abandoned: int = 0
	var problems: Dictionary = {}
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var o: Vector2i = b["origin"] as Vector2i
		if bool(b.get("abandoned", false)):
			abandoned += 1
		for p: String in (world.get_building_inspection(o.x, o.y).get("problems", []) as Array):
			problems[p] = int(problems.get(p, 0)) + 1
	var d: DemandModel = world.demand_model
	var power: Dictionary = world.utilities.get_balance(world, "power_plant")
	var water: Dictionary = world.utilities.get_balance(world, "water_source")
	print("| %s | %d | %d | %.1f %.1f %.1f | $%d | $%d | %d/%d | %d/%d | %d of %d | %s | %s |" % [
		label, d.pop_total, d.jobs_c + d.jobs_i, d.bar_r, d.bar_c, d.bar_i, world.funds, world.budget.last_net,
		int(power["use"]), int(power["supply"]), int(water["use"]), int(water["supply"]),
		abandoned, world.buildings.size(), world.milestones.current_name, ("%d%% " % roundi(100.0 * float(world.traffic.unemployed_workers) / maxf(1.0, float(world.traffic.total_workers)))) + (str(problems) if not problems.is_empty() else "None")])


## Why plots are still empty at the end, and how large the buildings got.
func _print_lots() -> void:
	var stats: Dictionary = {}
	var sizes: Dictionary = {}
	for l_v: Variant in world.lot_subdivider.lots.values():
		var l: Dictionary = l_v as Dictionary
		var o: Vector2i = l["origin"] as Vector2i
		var bid: int = int(l["building_id"])
		var why: String = "built"
		if bid < 0:
			why = "no power" if not world.lot_has_power(o) else ("no water" if not world.lot_has_water(o) else "value %d" % (int(world.desirability_r_layer.get_value(o.x, o.y)) / 20 * 20))
		else:
			var b: Dictionary = world.buildings[bid] as Dictionary
			sizes["stage %d" % int(b["stage"])] = int(sizes.get("stage %d" % int(b["stage"]), 0)) + 1
			sizes[str(b["kind"])] = int(sizes.get(str(b["kind"]), 0)) + 1
		var key: String = "%s %s" % [Zones.Type.keys()[int(l["zone_type"])], why]
		stats[key] = int(stats.get(key, 0)) + 1
	sizes.sort()
	stats.sort()
	print("Buildings: ", sizes, "\nPlots: ", stats)
	print("Limits: ", world.demand_model.limits, " held back: ", world.demand_model.held_back, " wishes: ", world.demand_model.demand_by_kind)
	var truck_paths: int = 0
	for p: Dictionary in world.traffic.trip_paths:
		if bool(p.get("truck", false)):
			truck_paths += 1
	var save_args: PackedStringArray = OS.get_cmdline_user_args()
	if save_args.size() > 0:
		SaveLoad.save_to_file(world, save_args[0])
		print("Saved the played city to ", save_args[0])
	print("Trucks: %d truck trips a day on %d routes" % [roundi(world.traffic.truck_trips), truck_paths])
	print("Education %d, health %d, rating %d, blocks %d" % [world.civics.education, world.civics.health, world.civics.rating, blocks])


## What a mayor of a coal, oil or trade town adds each month, on top of the ordinary town: mines or wells on the richest land and
## the sale of what they dig, or depots, a seaport and an airport and the promotion of trade.
func _town_step() -> void:
	if town == "":
		return
	var pop: int = world.demand_model.pop_total
	if town == "coal" or town == "oil":
		var kind: String = town
		var id: String = "coal_mine" if town == "coal" else "oil_well"
		world.deposits.set_sell_mode(kind, "all")
		var want: int = clampi(1 + pop / 1500, 1, int(OS.get_environment("MINES")) if OS.has_environment("MINES") else 8)
		var def: Dictionary = world.utilities.get_def(id)
		if _sites.size() < want and world.funds > int(def["cost"]) * 3:
			var size: Vector2i = Vector2i((def["size"] as Array)[0], (def["size"] as Array)[1])
			var best: Vector2i = Vector2i(-1, -1)
			var best_n: int = ResourceSystem.MIN_CATCH_TOTAL
			for y: int in range(2, world.height - 4, 2):
				for x: int in range(2, world.width - 4, 2):
					var o: Vector2i = Vector2i(x, y)
					if _near_used(o) or (o.x >= ORIGIN.x - 6 and o.y >= ORIGIN.y - 4 and o.x < ORIGIN.x + COLUMNS * BLOCK_W and o.y < ORIGIN.y + (FAR_ROW + 8) * BLOCK_H):
						continue
					var n: int = world.deposits.catchment_total(kind, o, size)
					if n > best_n:
						best_n = n
						best = o
			if best.x >= 0 and world.command_bus.place_service(best, id):
				_sites.append(best)
		if town == "coal" and int(built.get("coal_plant", 0)) < 1 + pop / 8000 and _place_in_service_block("coal_plant"):
			built["coal_plant"] = int(built.get("coal_plant", 0)) + 1
	elif town == "trade":
		world.specialisations.promote("trade") if world.funds > 60000 else null
		if _depots < 1 + pop / 6000 and world.funds > 30000 and world.neighbours.connected.size() > 0 and _place_civic("trade_depot"):
			_depots += 1
		for id: String in ["seaport", "airport"]:
			if int(built.get(id, 0)) < 1 and world.milestones.is_unlocked(id) and world.funds > int(world.services.get_def(id).get("cost", 0)) * 2 and pop > int(world.services.get_def(id).get("population", 0)):
				if id == "seaport":
					continue # needs a shore: the test map is flat land
				if _place_far(id):
					built[id] = 1


func _near_used(o: Vector2i) -> bool:
	for t: Vector2i in _sites:
		if absi(t.x - o.x) < 8 and absi(t.y - o.y) < 8:
			return true
	return false


func _print_town() -> void:
	var dep: ResourceSystem = world.deposits
	var sp: Specialisations = world.specialisations
	print("  town %s: sites %d | resource income %d/mo, upkeep %d, stock coal %d oil %d gas %d | made coal %d oil %d | trade level %d (%d/mo), tourism %d | total trade income %d/mo" % [
		town, _sites.size(), dep.income_last, dep.upkeep_last, int(dep.stock["coal"]), int(dep.stock["oil"]), int(dep.stock["gas"]), int(dep.made_last["coal"]), int(dep.made_last["oil"]),
		sp.level("trade"), int(sp.incomes.get("trade", 0)), sp.level("tourism"), sp.last_income])
