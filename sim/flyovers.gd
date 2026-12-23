class_name Flyovers
extends RefCounted
## Flyovers: two extra lanes on a deck above a road that is already there, over its junctions and signals. Straight traffic goes over, so
## the junctions below have less to do. Two may cross at one place, the second one higher. It follows the road round bends, and slip
## ramps can lead on and off anywhere along it. A tile keeps the level of the flyover running east-west in bits 0-1 and of the one
## running north-south in bits 2-3 (0 none, 1 low, 2 high). Where the deck turns, both hold its level, TURN is set and bits 5-8 say
## which two sides (RoadGraph.DIRS) it joins.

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
const TURN: int = 16
const SIDES_SHIFT: int = 5
const RAMP: int = 512 # a slip ramp starts here and comes down beside the deck
const RAMP_BACK: int = 1024 # ... toward the west or north
const RAMP_COST: int = 1500
const RAMP_ROOM: float = 300.0 # a stretch with a slip ramp puts this many more cars through


static func level_at(rg: RoadGraph, t: Vector2i, axis: int) -> int:
	return (int(rg.extras.flyover.get(t, 0)) >> (axis * 2)) & 3


static func step_of(axis: int) -> Vector2i:
	return Vector2i(1, 0) if axis == EAST_WEST else Vector2i(0, 1)


static func is_turn(rg: RoadGraph, t: Vector2i) -> bool:
	return (int(rg.extras.flyover.get(t, 0)) & TURN) != 0


static func _axis_of(dir: int) -> int:
	return EAST_WEST if dir % 2 == 1 else NORTH_SOUTH


## Whether the deck over a tile reaches its side toward RoadGraph.DIRS[dir].
static func _open(rg: RoadGraph, t: Vector2i, dir: int) -> bool:
	if is_turn(rg, t):
		return (int(rg.extras.flyover[t]) >> (SIDES_SHIFT + dir)) & 1 != 0
	return level_at(rg, t, _axis_of(dir)) > 0


## The tiles the deck goes on over, leaving `t` toward `dir` and following its bends, at most `limit` of them.
static func run_from(rg: RoadGraph, t: Vector2i, dir: int, limit: int = 100000, axes: Dictionary = {}) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at: Vector2i = t
	var d: int = dir
	var seen: Dictionary = {t: true}
	while out.size() < limit and _open(rg, at, d):
		var n: Vector2i = at + RoadGraph.DIRS[d]
		if seen.has(n) or not _open(rg, n, (d + 2) % 4):
			break
		out.append(n)
		axes[n] = _axis_of(d) # which way the deck was running as it reached this tile
		seen[n] = true
		at = n
		if is_turn(rg, n):
			for side: int in 4:
				if side != (d + 2) % 4 and _open(rg, n, side):
					d = side
					break
	return out


## How high the deck is above the road where it enters this tile (x) and where it leaves it (y), going east or south.
static func deck_heights(rg: RoadGraph, t: Vector2i, axis: int) -> Vector2:
	var level: int = level_at(rg, t, axis)
	if level == 0:
		return Vector2.ZERO
	var full: float = HEIGHT_M[level]
	if is_turn(rg, t):
		return Vector2(full, full) # ramps are kept clear of bends
	var forward: int = 1 if axis == EAST_WEST else 2
	var ramp: float = float(RAMP_TILES[level])
	var before: int = run_from(rg, t, (forward + 2) % 4, RAMP_TILES[level]).size()
	var after: int = run_from(rg, t, forward, RAMP_TILES[level]).size()
	return Vector2(full * minf(1.0, minf(float(before), float(after + 1)) / ramp), full * minf(1.0, minf(float(before + 1), float(after)) / ramp))


## The tiles a drag runs over: the straight line when it is road all the way, otherwise the way along the roads.
static func _way(rg: RoadGraph, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if from.x == to.x or from.y == to.y:
		var step: Vector2i = Vector2i(signi(to.x - from.x), signi(to.y - from.y))
		var at: Vector2i = from
		while rg.has_road(at) and at != to:
			out.append(at)
			at += step
		if at == to and rg.has_road(to):
			out.append(to)
			return out
		out.clear()
	if not rg.has_road(from) or not rg.has_road(to):
		return out
	var found: Dictionary = rg.find_shortest_path(from, to)
	if not bool(found["reachable"]):
		found = rg.find_shortest_path(to, from) # drawn against a one-way street
	for t_v: Variant in found.get("tiles", []) as Array:
		if out.is_empty() or out[out.size() - 1] != t_v:
			out.append(t_v as Vector2i)
	return out


static func _dir_to(a: Vector2i, b: Vector2i) -> int:
	return RoadGraph.DIRS.find(b - a)


## Where a slip ramp at this tile would come down: {"problem", "back", "axis"}.
static func _ramp_site(rg: RoadGraph, t: Vector2i) -> Dictionary:
	var axis: int = EAST_WEST if level_at(rg, t, EAST_WEST) > 0 else NORTH_SOUTH
	var level: int = level_at(rg, t, axis)
	var out: Dictionary = {"problem": "", "back": false, "axis": axis}
	if is_turn(rg, t) or level_at(rg, t, 1 - axis) > 0:
		out["problem"] = "A ramp needs a straight piece of one flyover"
		return out
	var rise: Vector2 = deck_heights(rg, t, axis)
	if minf(rise.x, rise.y) < HEIGHT_M[level]:
		out["problem"] = "The deck is still climbing here"
		return out
	var forward: int = 1 if axis == EAST_WEST else 2
	for dir: int in [forward, (forward + 2) % 4]:
		var along: Array[Vector2i] = run_from(rg, t, dir, RAMP_TILES[level])
		if along.size() < RAMP_TILES[level] or rg.is_junction(along[along.size() - 1]):
			continue
		var clear: bool = true
		for n: Vector2i in along:
			if is_turn(rg, n) or level_at(rg, n, 1 - axis) > 0 or (int(rg.extras.flyover.get(n, 0)) & RAMP) != 0:
				clear = false
		if clear:
			out["back"] = dir != forward
			return out
	out["problem"] = "No room for a ramp to come down here. It needs a straight stretch ending between junctions"
	return out


## What a drag from one tile to another would do: {"problem", "tiles", "values", "level", "cost", "add", "ramp"}. "values" is what each
## tile will hold afterwards. Dragging along a flyover takes the whole of it down; a click on one adds or removes a slip ramp.
static func plan(rg: RoadGraph, from: Vector2i, to: Vector2i) -> Dictionary:
	var tiles: Array[Vector2i] = []
	var values: Dictionary = {}
	var out: Dictionary = {"problem": "", "tiles": tiles, "values": values, "level": 0, "cost": 0, "add": true, "ramp": false}
	var axis: int = EAST_WEST if absi(to.x - from.x) >= absi(to.y - from.y) else NORTH_SOUTH
	if rg.extras.flyover.has(from) and level_at(rg, from, axis) == 0:
		axis = 1 - axis
	if from == to and rg.extras.flyover.has(from):
		var v: int = int(rg.extras.flyover[from])
		out["ramp"] = true
		tiles.append(from)
		if (v & RAMP) != 0:
			out["add"] = false
			values[from] = v & ~(RAMP | RAMP_BACK)
			return out
		var site: Dictionary = _ramp_site(rg, from)
		out["problem"] = site["problem"]
		out["cost"] = RAMP_COST
		values[from] = v | RAMP | (RAMP_BACK if bool(site["back"]) else 0)
		return out
	if level_at(rg, from, axis) > 0:
		out["add"] = false
		tiles.append(from)
		var forward: int = 1 if axis == EAST_WEST else 2
		var heading: Dictionary = {from: axis}
		if is_turn(rg, from):
			for side: int in 4:
				if _open(rg, from, side):
					tiles.append_array(run_from(rg, from, side, 100000, heading))
		else:
			tiles.append_array(run_from(rg, from, forward, 100000, heading))
			tiles.append_array(run_from(rg, from, (forward + 2) % 4, 100000, heading))
		for t: Vector2i in tiles:
			var v: int = int(rg.extras.flyover[t])
			if (v & TURN) != 0:
				values[t] = 0
				continue
			# Past a bend the same flyover runs the other way, so take the way the walk reached this tile.
			var own: int = int(heading.get(t, axis))
			var left: int = v & ~(3 << (own * 2))
			values[t] = 0 if (left & 15) == 0 else left & 15
		return out
	var way: Array[Vector2i] = _way(rg, from, to)
	if way.is_empty():
		out["problem"] = "A flyover follows a road that is already there, on the ground"
		return out
	tiles.append_array(way)
	var used: int = 0 # levels taken by flyovers crossing this one
	var turns: Array[bool] = []
	var sides: Array[int] = []
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		var back: int = _dir_to(t, tiles[i - 1]) if i > 0 else -1
		var on: int = _dir_to(t, tiles[i + 1]) if i < tiles.size() - 1 else -1
		var turn: bool = back >= 0 and on >= 0 and (back + 2) % 4 != on
		turns.append(turn)
		sides.append((1 << back) | (1 << on) if turn else (back if back >= 0 else on))
		if not rg.has_road(t) or rg.get_level(t) != RoadGraph.LEVEL_GROUND:
			out["problem"] = "A flyover follows a road that is already there, on the ground"
			return out
		var v: int = int(rg.extras.flyover.get(t, 0))
		if (v & RAMP) != 0:
			out["problem"] = "A ramp of another flyover is in the way"
			return out
		if turn:
			if v != 0:
				out["problem"] = "No room to cross another flyover on a bend"
				return out
			continue
		var line: int = _axis_of(sides[i])
		if level_at(rg, t, line) > 0 or (v & TURN) != 0:
			out["problem"] = "There is a flyover here already"
			return out
		used |= level_at(rg, t, 1 - line)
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
		for k: int in [i, tiles.size() - 1 - i]:
			if rg.is_junction(tiles[k]) or turns[k]:
				out["problem"] = "Its ramps need a clear straight stretch. Start and end it away from junctions and bends"
				return out
	for i: int in range(tiles.size()):
		if turns[i]:
			values[tiles[i]] = level | (level << 2) | TURN | (sides[i] << SIDES_SHIFT)
		else:
			values[tiles[i]] = int(rg.extras.flyover.get(tiles[i], 0)) | (level << (_axis_of(sides[i]) * 2))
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
	rg.set_flyover(todo["values"] as Dictionary)
	world.traffic.dirty = true
	world.road_tiles_changed.emit(tiles)
	world.last_action_error = ""
	return true
