class_name Travellers
extends RefCounted
## The people who cross the edge of the city, as car trips on its roads: commuters both ways, shoppers from next door and visitors
## to the sights. They load the roads like any other trip, show as cars, and take public transport where a line serves them.

const KIND: String = "visit"
const CARS_PER_COMMUTER: float = 0.6
## Some commute across the edge whether or not the mayor makes a deal of it: this share of residents out and of jobs filled in.
const OWN_ACCORD_OUT: float = 0.03
const OWN_ACCORD_IN: float = 0.05
## A few routes stand for many people, as with deliveries.
const ROUTES: int = 12


static func trips(world: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_visitors(world, out)
	if world.neighbours.connected.is_empty():
		return out
	var roads: Array[Vector2i] = _gates(world)
	if roads.is_empty():
		return out
	var homes: Array[Vector2i] = []
	var shops: Array[Vector2i] = []
	var works: Array[Vector2i] = []
	var ids: Array = world.buildings.keys()
	ids.sort()
	for bid_v: Variant in ids:
		var b: Dictionary = world.buildings[int(bid_v)] as Dictionary
		if bool(b.get("abandoned", false)):
			continue
		var cat: int = int(b["zone_cat"])
		if cat == Zones.Category.RESIDENTIAL and int(b.get("residents", 0)) > 0:
			homes.append(b["origin"] as Vector2i)
		elif int(b.get("jobs", 0)) > 0:
			works.append(b["origin"] as Vector2i)
			if cat == Zones.Category.COMMERCIAL:
				shops.append(b["origin"] as Vector2i)
	var people: float = float(world.demand_model.pop_total) * OWN_ACCORD_OUT
	if world.wide.neighbour_openings >= 0:
		people = minf(people, float(world.wide.neighbour_openings))
	var jobs: float = 0.0
	for v: Variant in world.demand_model.jobs_by_kind.values():
		jobs += float(v)
	var workers: float = jobs * OWN_ACCORD_IN
	if world.wide.neighbour_seekers >= 0:
		workers = minf(workers, float(world.wide.neighbour_seekers))
	_spread(world, out, homes, roads, maxf(going_out(world), people) * CARS_PER_COMMUTER, true)
	_spread(world, out, works, roads, maxf(coming_in(world), workers) * CARS_PER_COMMUTER, false)
	_spread(world, out, shops, roads, world.shoppers_next_door(), false)
	return out


## People who live here and work next door today: what was set in the World window, but no more than are free and wanted.
static func going_out(world: SimWorld) -> float:
	var n: int = mini(world.wide.commute_out * WideWorld.COMMUTE_UNIT, maxi(0, int(world.traffic.unemployed_workers)))
	return float(mini(n, world.wide.neighbour_openings) if world.wide.neighbour_openings >= 0 else n)


static func coming_in(world: SimWorld) -> float:
	var n: int = world.wide.commute_in * WideWorld.COMMUTE_UNIT
	return float(mini(n, world.wide.neighbour_seekers) if world.wide.neighbour_seekers >= 0 else n)


## Visitors drive in from the nearest road out, airport or harbour to each sight, the grander sights drawing more of them.
static func _visitors(world: SimWorld, out: Array[Dictionary]) -> void:
	var cars: float = float(world.specialisations.amounts.get("tourism", 0.0)) * float((world.tuning.get("traffic", {}) as Dictionary).get("cars_per_visitor", 0.25))
	var ways: Array[Vector2i] = Freight.ways_out(world)
	if cars <= 0.0 or ways.is_empty():
		return
	var sights: Array[Dictionary] = []
	var total: float = 0.0
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var pull: float = float(world.services.get_def(str(s["def_id"])).get("attraction", 0.0))
		if pull > 0.0 and not s.has("broken") and not s.has("unfinished"):
			sights.append(s)
			total += pull
	for s: Dictionary in sights:
		var at: Vector2i = world.traffic.road_beside(world, s["origin"] as Vector2i, s["size"] as Vector2i)
		if at.x >= 0:
			var share: float = float(world.services.get_def(str(s["def_id"])).get("attraction", 0.0)) / total
			out.append({"src": _nearest(ways, at), "dst": at, "trucks": cars * share, "kind": KIND})


static func _gates(world: SimWorld) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in world.neighbours.gate_tiles(world):
		out.append(Vector2i(i % world.width, i / world.width))
	return out


## `cars` shared over a few of the places, each by way of the road out nearest to it.
static func _spread(world: SimWorld, out: Array[Dictionary], places: Array[Vector2i], gates: Array[Vector2i], cars: float, leaving: bool) -> void:
	if cars <= 0.0 or places.is_empty():
		return
	var stride: int = maxi(1, ceili(float(places.size()) / float(ROUTES)))
	var used: int = ceili(float(places.size()) / float(stride))
	for k: int in range(0, places.size(), stride):
		var at: Vector2i = world.road_graph.nearest_road_tile(places[k])
		if at.x < 0:
			continue
		var gate: Vector2i = _nearest(gates, at)
		out.append({"src": at if leaving else gate, "dst": gate if leaving else at, "trucks": cars / float(used), "kind": KIND})


static func _nearest(list: Array[Vector2i], to: Vector2i) -> Vector2i:
	var best: Vector2i = list[0]
	for t: Vector2i in list:
		if (t - to).length_squared() < (best - to).length_squared():
			best = t
	return best
