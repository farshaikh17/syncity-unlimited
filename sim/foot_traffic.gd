class_name FootTraffic
extends RefCounted
## How many people walk along each road tile a day: from homes to the nearest shops, schools and parks,
## and to the nearest transit stop. Worked out from the city when asked for, never on a simulation day.
## A picture of the city for the pavements and the map view; it changes nothing in the simulation.

const TO_PLACES: float = 0.25 # share of residents who walk to a shop, school or park in a day
const TO_STOPS: float = 0.2 # share who walk to a stop
const MAX_TILES: int = 30 # further than this nobody walks

static var _cache: Dictionary = {}
static var _key: Array = []


## Road tile -> walkers a day, kept for up to a season, or until roads, services or lines change.
static func of(world: SimWorld) -> Dictionary:
	var key: Array = [world.get_instance_id(), world.month_count / 3, world.road_graph.road_tiles.size(), world.services.service_buildings.size(), world.transit.revision()]
	if key != _key:
		_key = key
		_cache = compute(world)
	return _cache


static func compute(world: SimWorld) -> Dictionary:
	var places: Array[Vector2i] = []
	var stops: Array[Vector2i] = []
	var homes: Dictionary = {} # road tile -> residents
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)):
			continue
		var cat: int = int(b.get("zone_cat", -1))
		if cat != Zones.Category.RESIDENTIAL and cat != Zones.Category.COMMERCIAL:
			continue
		var road: Vector2i = world.traffic.building_road_tile(b, world)
		if road.x < 0:
			continue
		if cat == Zones.Category.COMMERCIAL:
			places.append(road)
		elif int(b.get("residents", 0)) > 0:
			homes[road] = int(homes.get(road, 0)) + int(b["residents"])
	for s_v: Variant in world.services.service_buildings.values():
		var near: Vector2i = world.road_graph.nearest_road_tile((s_v as Dictionary)["origin"] as Vector2i)
		if near.x >= 0:
			places.append(near)
	for line_v: Variant in world.transit.lines.values():
		for t_v: Variant in (line_v as Dictionary)["stops"] as Array:
			var near: Vector2i = world.road_graph.nearest_road_tile(t_v as Vector2i)
			if near.x >= 0:
				stops.append(near)
	var flow: Dictionary = {}
	_walk(world, homes, places, TO_PLACES, flow)
	_walk(world, homes, stops, TO_STOPS, flow)
	return flow


## Spreads out from every destination at once, then sends each home's walkers back down the shortest way.
static func _walk(world: SimWorld, homes: Dictionary, goals: Array[Vector2i], share: float, flow: Dictionary) -> void:
	var rg: RoadGraph = world.road_graph
	var order: Array[Vector2i] = []
	var toward: Dictionary = {} # tile -> next tile on the way to the nearest goal
	var steps: Dictionary = {}
	for goal: Vector2i in goals:
		if not steps.has(goal) and _walkable(rg, goal):
			steps[goal] = 0
			toward[goal] = goal
			order.append(goal)
	var head: int = 0
	while head < order.size():
		var t: Vector2i = order[head]
		head += 1
		if int(steps[t]) >= MAX_TILES:
			continue
		var mask: int = rg.get_neighbor_mask(t)
		for bit: int in 4:
			if (mask & (1 << bit)) == 0:
				continue
			var n: Vector2i = t + RoadGraph.DIRS[bit]
			if not steps.has(n) and _walkable(rg, n):
				steps[n] = int(steps[t]) + 1
				toward[n] = t
				order.append(n)
	var carried: Dictionary = {}
	for i: int in range(order.size() - 1, -1, -1):
		var t: Vector2i = order[i]
		var walkers: float = float(carried.get(t, 0.0)) + float(homes.get(t, 0)) * share
		if walkers <= 0.0:
			continue
		flow[t] = float(flow.get(t, 0.0)) + walkers
		var next: Vector2i = toward[t]
		if next != t:
			carried[next] = float(carried.get(next, 0.0)) + walkers


static func _walkable(rg: RoadGraph, t: Vector2i) -> bool:
	return rg.has_road(t) and not RoadGraph.is_highway(rg.get_road_type(t))
