class_name Flyovers
extends RefCounted
## Flyovers: two extra lanes on a deck above a road that is already there, over its junctions and signals. Straight traffic goes over, so
## the junctions below have less to do. Two may cross at one place, the second one higher. A tile keeps the level of the flyover running
## east-west in bits 0-1 and of the one running north-south in bits 2-3 (0 none, 1 low, 2 high).

const EAST_WEST: int = 0
const NORTH_SOUTH: int = 1
const MIN_TILES: int = 7
const COST: Array[int] = [0, 400, 650] # per tile, by level
const HEIGHT_M: Array[float] = [0.0, 5.0, 9.5]
const RAMP_TILES: Array[int] = [0, 2, 3] # tiles each end takes to climb
## A junction under one passes this many times the cars, and costs this share of the quiet delay, for each flyover over it.
const RELIEF: float = 1.7
const DELAY_KEPT: float = 0.6
const ROOM: float = 1200.0


static func level_at(rg: RoadGraph, t: Vector2i, axis: int) -> int:
	return (int(rg.extras.flyover.get(t, 0)) >> (axis * 2)) & 3


static func step_of(axis: int) -> Vector2i:
	return Vector2i(1, 0) if axis == EAST_WEST else Vector2i(0, 1)


## How high the deck is above the road where it enters this tile (x) and where it leaves it (y), going east or south.
static func deck_heights(rg: RoadGraph, t: Vector2i, axis: int) -> Vector2:
	var level: int = level_at(rg, t, axis)
	if level == 0:
		return Vector2.ZERO
	var step: Vector2i = step_of(axis)
	var before: int = 0
	while before < RAMP_TILES[level] and level_at(rg, t - step * (before + 1), axis) == level:
		before += 1
	var after: int = 0
	while after < RAMP_TILES[level] and level_at(rg, t + step * (after + 1), axis) == level:
		after += 1
	var full: float = HEIGHT_M[level]
	var ramp: float = float(RAMP_TILES[level])
	return Vector2(full * minf(1.0, minf(float(before), float(after + 1)) / ramp), full * minf(1.0, minf(float(before + 1), float(after)) / ramp))


## What a drag from one tile to another would do: {"problem", "tiles", "axis", "level", "cost", "add"}. Dragging along a flyover that
## is there takes the whole of it down.
static func plan(rg: RoadGraph, from: Vector2i, to: Vector2i) -> Dictionary:
	var axis: int = EAST_WEST if absi(to.x - from.x) >= absi(to.y - from.y) else NORTH_SOUTH
	var step: Vector2i = step_of(axis)
	var tiles: Array[Vector2i] = []
	var out: Dictionary = {"problem": "", "tiles": tiles, "axis": axis, "level": 0, "cost": 0, "add": true}
	if level_at(rg, from, axis) > 0:
		var a: Vector2i = from
		while level_at(rg, a - step, axis) > 0:
			a -= step
		while level_at(rg, a, axis) > 0:
			tiles.append(a)
			a += step
		out["add"] = false
		return out
	var first: int = mini(from.x, to.x) if axis == EAST_WEST else mini(from.y, to.y)
	var last: int = maxi(from.x, to.x) if axis == EAST_WEST else maxi(from.y, to.y)
	for k: int in range(first, last + 1):
		tiles.append(Vector2i(k, from.y) if axis == EAST_WEST else Vector2i(from.x, k))
	var used: int = 0 # levels taken by flyovers crossing this one
	for t: Vector2i in tiles:
		if not rg.has_road(t) or rg.get_level(t) != RoadGraph.LEVEL_GROUND:
			out["problem"] = "A flyover follows a straight road that is already there, on the ground"
			return out
		if level_at(rg, t, axis) > 0:
			out["problem"] = "There is a flyover here already"
			return out
		used |= level_at(rg, t, 1 - axis)
	if tiles.size() < MIN_TILES:
		out["problem"] = "Too short. A flyover needs %d tiles to climb over and come down" % MIN_TILES
		return out
	var level: int = 1 if used & 1 == 0 else (2 if used & 2 == 0 else 0)
	if level == 0:
		out["problem"] = "Two flyovers cross here already. There is no room for a third"
		return out
	if tiles.size() < RAMP_TILES[level] * 2 + 3:
		out["problem"] = "Too short. Going over another flyover needs %d tiles" % (RAMP_TILES[level] * 2 + 3)
		return out
	for i: int in range(RAMP_TILES[level]):
		if rg.is_junction(tiles[i]) or rg.is_junction(tiles[tiles.size() - 1 - i]):
			out["problem"] = "Its ramps need a clear stretch. Start and end it away from junctions"
			return out
	out["level"] = level
	out["cost"] = tiles.size() * COST[level]
	return out


static func apply(world: SimWorld, payload: Dictionary) -> bool:
	var rg: RoadGraph = world.road_graph
	var todo: Dictionary = plan(rg, payload.get("from", Vector2i(-1, -1)) as Vector2i, payload.get("to", Vector2i(-1, -1)) as Vector2i)
	if not str(todo["problem"]).is_empty():
		return world._fail_action(str(todo["problem"]))
	var cost: int = int(todo["cost"])
	if world.funds < cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
	world.funds -= cost
	var tiles: Array[Vector2i] = todo["tiles"] as Array[Vector2i]
	rg.set_flyover(tiles, int(todo["axis"]), int(todo["level"]))
	world.traffic.dirty = true
	world.road_tiles_changed.emit(tiles)
	world.last_action_error = ""
	return true
