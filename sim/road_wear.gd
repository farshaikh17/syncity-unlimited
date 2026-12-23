class_name RoadWear
extends RefCounted
## Busy roads wear out and crews repair them; now and then there is an accident that holds up a road for a few days.
## Both slow the drivers, so some go another way. A lower roads budget means more worn roads and fewer crews.
## One switch turns it all off (CityOptions "road_wear"). Police and ambulances read `accidents`.

const FROM_PEOPLE: int = 1000 # a young town is left alone
const WEAR_CHANCE: float = 0.02 # a month, for a stretch of ten tiles as full as it can be
const ACCIDENT_CHANCE: float = 0.008 # a month, for a stretch as full as it can be
const MAX_NEW_ACCIDENTS: int = 3 # a month
const STRETCHES_PER_CREW: int = 80 # one crew, one repair a month, for every so many stretches of road
const REPAIR_COST_PER_TILE: int = 8
const WORN_MINUTES_PER_TILE: float = 0.04
const ACCIDENT_MINUTES: float = 3.0

var worn: Dictionary = {} # Vector2i, a tile in the middle of the stretch -> months it has waited
var accidents: Dictionary = {} # Vector2i tile -> days left
var last_repair_cost: int = 0


## Returns what the month's repairs cost.
func step_month(world: SimWorld) -> int:
	last_repair_cost = 0
	var rg: RoadGraph = world.road_graph
	if not world.options.road_wear:
		return 0
	var changed: bool = false
	# The longest wait is repaired first.
	var waiting: Array = worn.keys()
	waiting.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return int(worn[a]) > int(worn[b]))
	var funding: float = world.budget.get_funding("roads")
	var crews: int = maxi(1, roundi(float(rg.edges.size()) / STRETCHES_PER_CREW * funding * funding))
	for tile: Vector2i in waiting:
		var eid: int = rg.get_edge_for_tile(tile)
		if eid < 0:
			worn.erase(tile)
			changed = true
		elif crews > 0:
			crews -= 1
			last_repair_cost += (rg.edges[eid]["tiles"] as Array).size() * REPAIR_COST_PER_TILE
			worn.erase(tile)
			changed = true
		else:
			worn[tile] = int(worn[tile]) + 1
	if world.demand_model.pop_total >= FROM_PEOPLE:
		var new_accidents: int = 0
		for eid: int in range(rg.edges.size()):
			var edge: Dictionary = rg.edges[eid]
			var full: float = clampf(float(world.traffic.edge_volumes.get(eid, 0.0)) / maxf(1.0, float(edge["capacity"])), 0.0, 1.5)
			if full <= 0.0:
				continue
			var tiles: Array = edge["tiles"] as Array
			var tile: Vector2i = tiles[tiles.size() / 2] as Vector2i
			if _roll(world, tile, 1) < WEAR_CHANCE * full * float(tiles.size()) / 10.0 * (2.0 - funding) and not worn.has(tile):
				worn[tile] = 0
				changed = true
			if new_accidents < MAX_NEW_ACCIDENTS and _roll(world, tile, 2) < ACCIDENT_CHANCE * full:
				accidents[tile] = 3 + int(_roll(world, tile, 3) * 5.0)
				new_accidents += 1
				changed = true
	if changed:
		apply(rg)
		world.traffic.dirty = true
	return last_repair_cost


## One day: accidents are cleared away.
func step_day(world: SimWorld) -> void:
	if accidents.is_empty():
		return
	var cleared: bool = false
	for tile: Vector2i in accidents.keys():
		accidents[tile] = int(accidents[tile]) - 1
		if int(accidents[tile]) <= 0 or not world.road_graph.has_road(tile):
			accidents.erase(tile)
			cleared = true
	if cleared:
		apply(world.road_graph)


func clear(world: SimWorld) -> void:
	worn.clear()
	accidents.clear()
	apply(world.road_graph)
	world.traffic.dirty = true


## Tells the roads where drivers are held up. Roads are rebuilt when they change, so this runs again before cars are counted.
func apply(rg: RoadGraph) -> void:
	for edge: Dictionary in rg.edges:
		edge.erase("wear_minutes")
	for tile: Vector2i in worn:
		var eid: int = rg.get_edge_for_tile(tile)
		if eid >= 0:
			rg.edges[eid]["wear_minutes"] = (rg.edges[eid]["tiles"] as Array).size() * WORN_MINUTES_PER_TILE
	for tile: Vector2i in accidents:
		var eid: int = rg.get_edge_for_tile(tile)
		if eid >= 0:
			rg.edges[eid]["wear_minutes"] = float(rg.edges[eid].get("wear_minutes", 0.0)) + ACCIDENT_MINUTES


## The same city in the same month gets the same answer.
static func _roll(world: SimWorld, tile: Vector2i, what: int) -> float:
	return float(posmod(hash([world.seed_value, world.month_count, tile, what]), 100000)) / 100000.0
