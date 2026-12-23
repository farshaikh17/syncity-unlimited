class_name CityPlayer
extends RefCounted
## A careful new player, as code: it follows the hints of the game, adds what is missing, answers what holds growth back, and
## spends what it earns. Only player commands. tools/playtest.gd plays one city with the same moves; tools/long_play.gd plays four.

const BLOCK_W: int = 13
const BLOCK_H: int = 5
const ORIGIN: Vector2i = Vector2i(20, 20)
## What to build when the game says one part of the city can't grow further, best first.
const ANSWERS: Dictionary = {
	"homes": ["stadium", "opera_house", "museum", "large_park", "sports_field", "plaza"],
	"shops": ["clock_tower", "museum", "stadium", "visitor_centre"],
	"offices": ["city_hall", "university", "college", "high_school", "library"],
	"industry": ["trade_depot"],
}
const ONE_EACH: Array[String] = ["stadium", "opera_house", "museum", "clock_tower", "city_hall", "university"]

var world: SimWorld
var columns: int = 12 # blocks across
var far_row: int = 28 # industry starts this many block rows down, south of the homes
## Sides of the city where a plot lies next door, the roads to them come first.
var sides: Array[String] = ["west", "north"]
var blocks: int = 0
var service_blocks: int = 0
var built: Dictionary = {}
var _widened: int = 0
var _used: Dictionary = {}
var _where: Dictionary = {} # service id -> where they stand
var _low: Dictionary = {} # zone category -> blocks of low density that can be zoned denser later
var _civic_free: Array[Vector2i] = [] # empty 5x4 sites in blocks kept for public buildings


func _init(p_world: SimWorld) -> void:
	world = p_world
	columns = clampi((world.width - 2 * ORIGIN.x) / BLOCK_W, 3, 12)
	far_row = clampi((world.height - 2 * ORIGIN.y) / BLOCK_H * 2 / 3, 6, 28)


## One decision a month: utilities first, then services, then a new block where demand is highest.
func manage() -> void:
	var utilities: UtilitiesSystem = world.utilities
	var power: Dictionary = utilities.get_balance(world, "power_plant")
	if float(power["use"]) > float(power["supply"]) * 0.8:
		if _place_in_service_block("gas_plant") or _place_in_service_block("coal_plant"):
			return
	var water: Dictionary = utilities.get_balance(world, "water_source")
	if float(water["use"]) > float(water["supply"]) * 0.8 and _place_in_service_block("water_tower"):
		return
	if world.funds > 25000 and world.neighbours.connected.size() < mini(sides.size(), 1 + int(world.funds > 90000)):
		for side: String in sides:
			if not world.neighbours.connected.has(side) and world.command_bus.place_road(ORIGIN, _edge_for(side), "road"):
				return
	if _widen_roads():
		return
	if world.funds > 12000 and _answer_limits():
		return
	if world.budget.last_net > 150:
		if world.funds > 20000 and _place_large_service():
			return
		if world.civics.garbage_stress > 0.15 and _place_far("landfill"):
			return
		for id: String in _services_wanted():
			if _place_service_near_homes(id):
				built[id] = int(built.get(id, 0)) + 1
				return
	if world.funds > 80000 and world.milestones.is_unlocked("zone_high") and world.demand_model.pop_total > 5000 and _rezone_taller():
		return
	if world.funds < 4000 or blocks >= 330:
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
	var o: Vector2i = Vector2i(world.width - 8, 4 + int(built.get(id, 0)) * 5)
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
	var row: int = slot / columns + (far_row if far else 0)
	var o: Vector2i = ORIGIN + Vector2i((slot % columns) * BLOCK_W, row * BLOCK_H)
	if o.y + BLOCK_H >= world.height or (not far and row >= far_row - 2):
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
	var bottom: int = ORIGIN.y + (_next_col[1] / columns + far_row) * BLOCK_H
	while _widened < 3 + columns / 4:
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
	for row: int in range(far_row - 2):
		for col: int in range(columns):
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


## Lays the first streets, the first plants and the road the city needs.
func start() -> void:
	_add_block(Zones.Type.RESIDENTIAL_LOW)
	_add_block(Zones.Type.INDUSTRIAL_LOW, true)
	_add_block(Zones.Type.COMMERCIAL_LOW)
	world.command_bus.place_service(ORIGIN + Vector2i(-2, 0), "coal_plant")
	world.command_bus.place_service(ORIGIN + Vector2i(-1, 3), "water_tower")


func _edge_for(side: String) -> Vector2i:
	match side:
		"west":
			return Vector2i(0, ORIGIN.y)
		"east":
			return Vector2i(world.width - 1, ORIGIN.y)
		"south":
			return Vector2i(ORIGIN.x, world.height - 1)
		_:
			return Vector2i(ORIGIN.x, 0)
