class_name TransportCarry
extends RefCounted
## How dense homes and shops may get at one spot: only as dense as the roads and public transport there can carry.
##  - Low density (houses) can always be built.
##  - Medium density needs a street that is not jammed, or a stop within walking distance.
##  - High density (towers) needs an avenue (or wider) close by or a stop within walking distance, and, without a stop,
##    a street that is not nearly full.
## Buildings already standing stay as they are. Switch off with tuning growth.density_needs_transport.

const JAM_MEDIUM: float = 1.05
const JAM_HIGH: float = 0.95


static func max_density(world: SimWorld, lot: Dictionary) -> int:
	if not bool((world.tuning.get("growth", {}) as Dictionary).get("density_needs_transport", true)):
		return 3
	var origin: Vector2i = lot["origin"] as Vector2i
	var size: Vector2i = Vector2i.ONE
	var sz_v: Variant = lot.get("size", Vector2i.ONE)
	if sz_v is Vector2i:
		size = sz_v
	elif sz_v is Array and (sz_v as Array).size() >= 2:
		size = Vector2i(int((sz_v as Array)[0]), int((sz_v as Array)[1]))
	if not world.transit.nearby(world, origin).is_empty():
		return 3
	var full: float = fullness(world, origin, size)
	if full > JAM_MEDIUM:
		return 1
	var wide_reach: int = int((world.tuning.get("growth", {}) as Dictionary).get("avenue_reach_tiles", 4))
	if full > JAM_HIGH or not wide_road_near(world, origin, size, wide_reach):
		return 2
	return 3


## How full the fullest road touching the plot is: 1 means as many cars as it can carry.
static func fullness(world: SimWorld, origin: Vector2i, size: Vector2i) -> float:
	var roads: RoadGraph = world.road_graph
	var worst: float = 0.0
	for tile: Vector2i in _around(origin, size, 1):
		var eid: int = int(roads._tile_to_edge.get(tile, -1))
		if eid < 0 or eid >= roads.edges.size():
			continue
		var cap: float = float((roads.edges[eid] as Dictionary).get("capacity", 0.0)) * roads.capacity_mult
		if cap > 0.0:
			worst = maxf(worst, float(world.traffic.edge_volumes.get(eid, 0.0)) / cap)
	return worst


static func wide_road_near(world: SimWorld, origin: Vector2i, size: Vector2i, reach: int) -> bool:
	for tile: Vector2i in _around(origin, size, reach):
		if world.road_graph.road_tiles.has(tile) and RoadGraph.AVENUE_TYPES.has(str(world.road_graph.road_tiles[tile])):
			return true
	return false


## The tiles within "reach" of the plot, the plot itself left out.
static func _around(origin: Vector2i, size: Vector2i, reach: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var plot: Rect2i = Rect2i(origin, size)
	for y: int in range(origin.y - reach, origin.y + size.y + reach):
		for x: int in range(origin.x - reach, origin.x + size.x + reach):
			var t: Vector2i = Vector2i(x, y)
			if not plot.has_point(t):
				out.append(t)
	return out
