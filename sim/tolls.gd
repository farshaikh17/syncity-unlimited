class_name Tolls
extends RefCounted
## Tolls on highways. A booth makes cars stop, so they queue. An automatic toll charges them as they drive past.
## One toll per stretch of highway between two junctions. The price is the same for the whole city, and a dearer one
## sends more drivers another way. The tolled tiles live in RoadExtras, so they are saved and leave with their road.

const BOOTH: String = "booth"
const AUTO: String = "auto"
const BOOTH_COST: int = 2000
const AUTO_COST: int = 5000 # the upgrade from a booth
const PRICES: Array[int] = [1, 2, 4, 6]
const UPKEEP: Dictionary = {"booth": 100, "auto": 60}
const BOOTH_MINUTES: float = 1.5 # queuing and paying
const BOOTH_ROOM: float = 0.6 # share of the road's room that is left beside a booth
const MINUTES_PER_DOLLAR: float = 0.5 # how long a way round a driver takes to save a dollar
const INCOME_PER_CAR: float = 2.0 # a month, for each car a day and each dollar of the price


## The tolled tile on the stretch through `tile`, or (-1, -1).
static func on_stretch(rg: RoadGraph, tile: Vector2i) -> Vector2i:
	var eid: int = rg.get_edge_for_tile(tile)
	if eid >= 0:
		for t: Vector2i in rg.edges[eid]["tiles"] as Array[Vector2i]:
			if rg.extras.toll.has(t) and rg.get_edge_for_tile(t) == eid:
				return t
	return tile if rg.extras.toll.has(tile) else Vector2i(-1, -1)


static func problem(rg: RoadGraph, tile: Vector2i) -> String:
	if rg.extras.historic.has(tile):
		return CityStart.HISTORIC_HIGHWAY_MSG
	if not rg.has_road(tile) or not RoadGraph.is_highway(rg.get_road_type(tile)) or rg.get_edge_for_tile(tile) < 0:
		return "Tolls go on highways. Click a highway"
	return ""


## What a click here would cost: a new booth, its upgrade, or nothing to take an automatic toll away.
static func click_cost(rg: RoadGraph, tile: Vector2i) -> int:
	var at: Vector2i = on_stretch(rg, tile)
	if at.x < 0:
		return BOOTH_COST
	return AUTO_COST if str(rg.extras.toll[at]) == BOOTH else 0


## {"tile"} adds a booth, then upgrades it, then removes it. {"price"} sets the price.
static func handle(world: SimWorld, payload: Dictionary) -> bool:
	var rg: RoadGraph = world.road_graph
	if payload.has("price"):
		if not PRICES.has(int(payload["price"])):
			return false
		rg.extras.toll_price = int(payload["price"])
	else:
		var tile: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
		var why: String = problem(rg, tile)
		if not why.is_empty():
			return world._fail_action(why)
		var cost: int = click_cost(rg, tile)
		if cost > world.funds and not world.cheats.unlimited_money:
			return world._fail_action("Not enough money for this toll")
		var at: Vector2i = on_stretch(rg, tile)
		if at.x < 0:
			rg.extras.toll[tile] = BOOTH
		elif str(rg.extras.toll[at]) == BOOTH:
			rg.extras.toll[at] = AUTO
		else:
			rg.extras.toll.erase(at)
		if not world.cheats.unlimited_money:
			world.funds -= cost
	apply(rg)
	world.traffic.dirty = true
	world.last_action_error = ""
	return true


## Tells the roads about the tolls. Roads are rebuilt when they change, so this runs again before cars are counted.
static func apply(rg: RoadGraph) -> void:
	for edge: Dictionary in rg.edges:
		if edge.has("toll_minutes"):
			edge.erase("toll_minutes")
			rg._set_room(edge)
	for tile_v: Variant in rg.extras.toll:
		var eid: int = rg.get_edge_for_tile(tile_v as Vector2i)
		if eid < 0 or rg.edges[eid].has("toll_minutes"):
			continue
		var edge: Dictionary = rg.edges[eid]
		var booth: bool = str(rg.extras.toll[tile_v]) == BOOTH
		edge["toll_minutes"] = float(rg.extras.toll_price) * MINUTES_PER_DOLLAR + (BOOTH_MINUTES if booth else 0.0)
		if booth:
			rg._set_room(edge)
			edge["capacity"] = float(edge["capacity"]) * BOOTH_ROOM


## What the tolls take in a month, less their running costs, from the cars counted on their roads.
static func month_income(world: SimWorld) -> int:
	var rg: RoadGraph = world.road_graph
	if rg.extras.toll.is_empty():
		return 0
	var total: float = 0.0
	var charged: Dictionary = {}
	for tile_v: Variant in rg.extras.toll:
		total -= float(UPKEEP[str(rg.extras.toll[tile_v])])
		var eid: int = rg.get_edge_for_tile(tile_v as Vector2i)
		if eid >= 0 and not charged.has(eid):
			charged[eid] = true
			total += float(world.traffic.edge_volumes.get(eid, 0.0)) * float(rg.extras.toll_price) * INCOME_PER_CAR
	return roundi(total)
