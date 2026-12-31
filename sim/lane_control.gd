class_name LaneControl
extends RefCounted
## Which way each lane may turn at a junction. Without the player's choice the game picks the usual lanes. A turn that no lane allows is not
## driven at all, and lanes that match the traffic let a junction pass more cars. Junction arms are direction indexes into RoadGraph.DIRS.

const LEFT: int = 1
const AHEAD: int = 2
const RIGHT: int = 4
const ALL: int = 7
const MAX_LANES: int = 4
## What a lane is worth by the number of ways its cars go: one waiting to turn holds up those behind it.
const WORTH: Array[float] = [0.0, 1.0, 0.85, 0.75]
const LANES_OF: Dictionary = {"street": 1, "road": 1, "avenue": 2, "highway": 3, "boulevard": 3, "grand_boulevard": 4, "expressway": 4}


static func can_control(rg: RoadGraph, node: Vector2i) -> bool:
	return rg.is_junction(node) and not rg.is_roundabout(node)


## Roads that meet at a junction: arm -> road id.
static func arms(rg: RoadGraph, node: Vector2i) -> Dictionary:
	var out: Dictionary = {}
	for eid_v: Variant in rg.adjacency.get(node, []) as Array:
		out[rg.arm_of(int(eid_v), node)] = int(eid_v)
	return out


static func arms_mask(at: Dictionary) -> int:
	var mask: int = 0
	for arm_v: Variant in at:
		mask |= 1 << int(arm_v)
	return mask


## Where a car that comes in by `arm` goes for each movement. People drive on the left, but left is left on either side.
static func out_arm(arm: int, movement: int) -> int:
	return (arm + (1 if movement == LEFT else (2 if movement == AHEAD else 3))) % 4


## Whether cars can come into the junction by this arm.
static func comes_in(rg: RoadGraph, node: Vector2i, eid: int) -> bool:
	var edge: Dictionary = rg.edges[eid]
	var flow: int = int(edge["flow"])
	return flow == 0 or node == ((edge["to"] if flow > 0 else edge["from"]) as Vector2i)


## Movements that lead somewhere for cars coming in by this arm.
static func movements(rg: RoadGraph, node: Vector2i, at: Dictionary, arm: int) -> int:
	var out: int = 0
	for m: int in [LEFT, AHEAD, RIGHT]:
		var to: int = out_arm(arm, m)
		if at.has(to) and rg.edge_enterable(rg.edges[int(at[to])], node):
			out |= m
	return out


static func lane_count(rg: RoadGraph, eid: int) -> int:
	var edge: Dictionary = rg.edges[eid]
	var n: int = int(LANES_OF.get(str(edge["road_type"]), 1))
	if int(edge["flow"]) != 0:
		n *= 2
	return clampi(n - int(bool(edge["bus_lane"])), 1, MAX_LANES)


## The usual lanes, from the left: turners on the outside, cars going ahead in all but the turning lanes.
static func usual(count: int, ways: int) -> Array:
	var base: Array = [ALL] if count == 1 else ([LEFT | AHEAD, AHEAD | RIGHT] if count == 2 else [LEFT, AHEAD, AHEAD | RIGHT] if count == 3 else [LEFT, AHEAD, AHEAD, AHEAD | RIGHT])
	var out: Array = []
	for mask_v: Variant in base:
		var mask: int = int(mask_v) & ways
		out.append(mask if mask != 0 else ways)
	return out


## The lanes in use for one arm, from the left: the player's if they still fit the junction, otherwise the auto-optimized ones, otherwise usual.
static func lanes(rg: RoadGraph, node: Vector2i, at: Dictionary, arm: int) -> Array:
	var ways: int = movements(rg, node, at, arm)
	var count: int = lane_count(rg, int(at[arm]))
	var saved: Array = rg.extras.lanes.get(node, []) as Array
	if saved.size() == 5 and int(saved[4]) == arms_mask(at) and (saved[arm] as Array).size() == count:
		var kept: Array = []
		for mask_v: Variant in saved[arm] as Array:
			kept.append(int(mask_v) & ways)
		if not kept.has(0):
			return kept
	var auto_saved: Array = rg.extras.auto_lanes.get(node, []) as Array
	if auto_saved.size() == 5 and int(auto_saved[4]) == arms_mask(at) and (auto_saved[arm] as Array).size() == count:
		var kept_auto: Array = []
		for mask_v: Variant in auto_saved[arm] as Array:
			kept_auto.append(int(mask_v) & ways)
		if not kept_auto.has(0):
			return kept_auto
	return usual(count, ways)


static func allowed(lanes_in: Array) -> int:
	var out: int = 0
	for mask_v: Variant in lanes_in:
		out |= int(mask_v)
	return out


## Turns that nobody may make here: arm -> bits of the arms that can still be driven to. Empty when every turn is allowed.
static func bans(rg: RoadGraph, node: Vector2i) -> Dictionary:
	var at: Dictionary = arms(rg, node)
	var out: Dictionary = {}
	var any: bool = false
	for arm_v: Variant in at:
		var arm: int = int(arm_v)
		var bits: int = 0
		var ways: int = movements(rg, node, at, arm)
		var ok: int = allowed(lanes(rg, node, at, arm))
		for m: int in [LEFT, AHEAD, RIGHT]:
			if (ok & m) != 0:
				bits |= 1 << out_arm(arm, m)
		out[arm] = bits
		any = any or ok != ways
	return out if any else {}


## Cars a day for every way through a junction, as 16 numbers: from arm * 4 + to arm. Everyone also drives home the other way.
static func count_turns(world: SimWorld, node: Vector2i) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(16)
	for path: Dictionary in world.traffic.trip_paths:
		var tiles: Array[Vector2i] = path["tiles"] as Array[Vector2i]
		var i: int = tiles.find(node)
		if i <= 0 or i >= tiles.size() - 1:
			continue
		var from: int = RoadGraph.dir_between(node, tiles[i - 1])
		var to: int = RoadGraph.dir_between(node, tiles[i + 1])
		out[from * 4 + to] += float(path["trips"]) * 0.5
		out[to * 4 + from] += float(path["trips"]) * 0.5
	return out


## How hard the busiest lanes of one arm have to work.
static func need(turns: PackedFloat32Array, arm: int, lanes_in: Array) -> float:
	var ok: int = allowed(lanes_in)
	var worst: float = 0.0
	for group: int in range(1, 8):
		if (group & ok) != group:
			continue
		var cars: float = 0.0
		for m: int in [LEFT, AHEAD, RIGHT]:
			if (group & m) != 0:
				cars += turns[arm * 4 + out_arm(arm, m)]
		var room: float = 0.0
		for mask_v: Variant in lanes_in:
			if (int(mask_v) & group) != 0:
				room += WORTH[_bits(int(mask_v))]
		worst = maxf(worst, cars / room)
	return worst


static func _bits(mask: int) -> int:
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)


## How much more the junction passes with its lanes than with the usual ones: 1.2 is a fifth more.
static func fit(rg: RoadGraph, node: Vector2i, turns: PackedFloat32Array) -> float:
	var at: Dictionary = arms(rg, node)
	var before: float = 0.0
	var now: float = 0.0
	for arm_v: Variant in at:
		var arm: int = int(arm_v)
		if not comes_in(rg, node, int(at[arm])) or movements(rg, node, at, arm) == 0:
			continue
		before += need(turns, arm, usual(lane_count(rg, int(at[arm])), movements(rg, node, at, arm)))
		now += need(turns, arm, lanes(rg, node, at, arm))
	return clampf(before / now, 0.4, 1.35) if now > 0.0 and before > 0.0 else 1.0


## Cars a day that want a turn no lane allows.
static func count_banned(rg: RoadGraph, node: Vector2i, turns: PackedFloat32Array) -> float:
	var out: float = 0.0
	var open: Dictionary = bans(rg, node)
	for arm_v: Variant in open:
		for to: int in range(4):
			if to != int(arm_v) and (int(open[arm_v]) & (1 << to)) == 0:
				out += turns[int(arm_v) * 4 + to]
	return out


## The lanes that suit today's traffic best with every turn still allowed. Lanes never cross each other.
static func best(world: SimWorld, node: Vector2i) -> Array:
	var rg: RoadGraph = world.road_graph
	var turns: PackedFloat32Array = count_turns(world, node)
	var at: Dictionary = arms(rg, node)
	var out: Array = [[], [], [], []]
	for arm_v: Variant in at:
		var arm: int = int(arm_v)
		var ways: int = movements(rg, node, at, arm)
		if ways == 0 or not comes_in(rg, node, int(at[arm])):
			continue
		var count: int = lane_count(rg, int(at[arm]))
		var choice: Array = usual(count, ways)
		var least: float = need(turns, arm, choice)
		for tried_v: Variant in _layouts(count, ways):
			var tried: Array = tried_v as Array
			var work: float = need(turns, arm, tried)
			if allowed(tried) == ways and work < least * 0.999:
				least = work
				choice = tried
		out[arm] = choice
	return out


static func _layouts(count: int, ways: int) -> Array:
	var done: Array = [[]]
	for _i: int in range(count):
		var longer: Array = []
		for start_v: Variant in done:
			for mask: int in range(1, 8):
				if (mask & ways) != mask:
					continue
				var start: Array = start_v as Array
				# The rightmost way of one lane may at most equal the leftmost way of the next.
				if not start.is_empty() and _highest(int(start[start.size() - 1])) > (mask & -mask):
					continue
				longer.append(start + [mask])
		done = longer
	return done


static func _highest(mask: int) -> int:
	return RIGHT if (mask & RIGHT) != 0 else (AHEAD if (mask & AHEAD) != 0 else LEFT)


## Sets every lane of a junction ("lanes": four lists, one per arm) or gives them back to the game (an empty list).
static func apply(world: SimWorld, payload: Dictionary) -> bool:
	var node: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	var rg: RoadGraph = world.road_graph
	if not can_control(rg, node):
		return world._fail_action("Click a junction, where three or more roads meet")
	var layout: Array = payload.get("lanes", []) as Array
	if layout.is_empty():
		rg.extras.lanes.erase(node)
		rg.extras.lane_fit.erase(node)
		rg.extras.turned_away.erase(node)
	else:
		var at: Dictionary = arms(rg, node)
		var saved: Array = [[], [], [], [], arms_mask(at)]
		for arm_v: Variant in at:
			var arm: int = int(arm_v)
			var wanted: Array = layout[arm] as Array if arm < layout.size() else []
			saved[arm] = wanted.duplicate() if wanted.size() == lane_count(rg, int(at[arm])) else lanes(rg, node, at, arm)
		var same: bool = true
		for arm_v: Variant in at:
			same = same and saved[int(arm_v)] == usual(lane_count(rg, int(at[arm_v])), movements(rg, node, at, int(arm_v)))
		if same:
			return apply(world, {"tile": node})
		rg.extras.lanes[node] = saved
		var turns: PackedFloat32Array = count_turns(world, node)
		rg.extras.lane_fit[node] = fit(rg, node, turns)
		# Once the cars have found another way they are no longer counted here, so the number from before stays while turns are forbidden.
		var away: float = count_banned(rg, node, turns)
		if bans(rg, node).is_empty():
			rg.extras.turned_away.erase(node)
		else:
			rg.extras.turned_away[node] = maxf(away, float(rg.extras.turned_away.get(node, 0.0)) if away < 1.0 else 0.0)
	rg.refresh_lanes()
	rg.refresh_junction(node)
	world.transit.on_roads_changed(world)
	world.traffic.dirty = true
	world.road_tiles_changed.emit([node] as Array[Vector2i])
	world.last_action_error = ""
	return true


## Traffic changes, so every day junctions are counted and auto-optimized to set lanes and turns well by itself.
static func step_day(world: SimWorld) -> void:
	var rg: RoadGraph = world.road_graph
	if world.traffic.is_stepping():
		return
	# 1. Update player's custom junctions:
	if not rg.extras.lanes.is_empty():
		var nodes: Array = rg.extras.lanes.keys()
		nodes.sort()
		var node: Vector2i = nodes[world.tick_count % nodes.size()] as Vector2i
		if can_control(rg, node):
			rg.extras.lane_fit[node] = fit(rg, node, count_turns(world, node))
			rg.refresh_junction(node)
	# 2. Automatically tune unmanaged junctions so the game sets lanes and turns well by itself:
	var all_nodes: Array = rg.nodes.keys()
	if not all_nodes.is_empty():
		all_nodes.sort()
		var auto_node: Vector2i = all_nodes[(world.tick_count * 3) % all_nodes.size()] as Vector2i
		if can_control(rg, auto_node) and not rg.extras.lanes.has(auto_node):
			auto_optimize_junction(world, auto_node)


## Automatically tunes lanes and turns at a junction to pass maximum traffic smoothly without player intervention.
static func auto_optimize_junction(world: SimWorld, node: Vector2i) -> bool:
	var rg: RoadGraph = world.road_graph
	if not can_control(rg, node) or rg.extras.lanes.has(node):
		return false
	var at: Dictionary = arms(rg, node)
	var turns: PackedFloat32Array = count_turns(world, node)
	var total_turns: float = 0.0
	for t_val: float in turns:
		total_turns += t_val
	if total_turns <= 0.0:
		if rg.extras.auto_lanes.has(node):
			rg.extras.auto_lanes.erase(node)
			rg.extras.lane_fit.erase(node)
			rg.refresh_junction(node)
		return false
	var best_lanes: Array = best(world, node)
	var saved: Array = [[], [], [], [], arms_mask(at)]
	for arm_v: Variant in at:
		var arm: int = int(arm_v)
		saved[arm] = best_lanes[arm] if arm < best_lanes.size() else []
	rg.extras.auto_lanes[node] = saved
	var f: float = fit(rg, node, turns)
	rg.extras.lane_fit[node] = f
	rg.refresh_lanes()
	rg.refresh_junction(node)
	return true


## Auto-optimizes all automatic junctions in the city.
static func auto_optimize_all(world: SimWorld) -> int:
	var rg: RoadGraph = world.road_graph
	var count: int = 0
	for node_v: Variant in rg.nodes.keys():
		var node: Vector2i = node_v as Vector2i
		if can_control(rg, node) and not rg.extras.lanes.has(node):
			if auto_optimize_junction(world, node):
				count += 1
	return count
