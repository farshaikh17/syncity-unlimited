class_name RoadBuilder
extends RefCounted
## The commands that build roads: what is checked, what it costs, and what has to be refreshed afterwards. Handles every road shape.

const PROBLEM_OCCUPIED: String = "Cross roads straight on, with two free tiles before and after them. A bridge over a bridge needs four"
const PROBLEM_RAISED: String = "Something stands in the way here. Cross a bridge or tunnel straight on, away from its ends"
const CARRIERS: Array[String] = ["power_line", "water_pipe"]
const PROBLEM_BUILDING: String = "A public building is in the way. Go round it, or bulldoze it first"
const PROBLEM_RING: String = "A roundabout is in the way. End the road at its edge"
const ROUNDABOUT_RADII: Array[int] = [1, 2, 3, 4] ## 1 is the small one the tool builds; the wider ones remain for old cities


static func place(world: SimWorld, payload: Dictionary) -> bool:
	var start: Vector2i = payload.get("start", Vector2i(-1, -1)) as Vector2i
	var end: Vector2i = payload.get("end", Vector2i(-1, -1)) as Vector2i
	var road_type: String = str(payload.get("road_type", "street"))
	var level_name: String = str(payload.get("level", "ground"))
	var bounds: Rect2i = Rect2i(0, 0, world.width, world.height)
	var shape: RoadShapes.Shape = RoadShapes.shape_from_name(str(payload.get("shape", "straight")))
	var via: Vector2i = payload.get("via", Vector2i(-1, -1)) as Vector2i
	var line: Array[Vector2i] = RoadShapes.tiles_for(shape, start, end, bounds, via)
	# Only roads on the ground join what they run beside.
	if (shape == RoadShapes.Shape.FREE or shape == RoadShapes.Shape.BEND) and level_name != "bridge" and level_name != "tunnel":
		line = RoadShapes.meet(line, world.road_graph)
	var level: int = resolve_level(world, line, road_type, level_name)
	var locked: String = _locked_feature(world, road_type, level, bool(payload.get("one_way", false)))
	if not locked.is_empty():
		return world._fail_action("Locked: reach the next milestone to unlock %s" % locked)
	var bridge_style: String = str(payload.get("bridge_style", BridgeTypes.DEFAULT))
	if not BridgeTypes.valid(bridge_style):
		return world._fail_action("Unknown bridge type")
	var offsets: Dictionary = RoadShapes.true_offsets(shape, start, end, via, line) if level == RoadGraph.LEVEL_GROUND else {}
	return _build(world, line, road_type, {"line": offsets, "bridge_style": bridge_style, "level": level, "one_way": bool(payload.get("one_way", false)), "upgrade": bool(payload.get("upgrade", false))})


static func place_roundabout(world: SimWorld, payload: Dictionary) -> bool:
	var center: Vector2i = payload.get("center", Vector2i(-1, -1)) as Vector2i
	var radius: int = clampi(int(payload.get("radius", 1)), 1, 4)
	var road_type: String = str(payload.get("road_type", "road"))
	if not world.milestones.is_unlocked("roundabout"):
		return world._fail_action("Locked: reach the next milestone to unlock Roundabout")
	var line: Array[Vector2i] = RoadShapes.ring(center, radius, Rect2i(0, 0, world.width, world.height))
	if line.size() < 8:
		return world._fail_action("A roundabout does not fit here")
	var centers: Array = world.road_graph.extras.centers
	if centers.any(func(e: Dictionary) -> bool: return e["c"] == center and int(e["r"]) == radius):
		return world._fail_action("There is already a roundabout here")
	if not _build(world, line, road_type, {"roundabout": true}):
		return false
	centers.append({"c": center, "r": radius})
	_clear_island(world, center, radius)
	return true


## A roundabout on a crossroads: the old roads and zones inside the ring go, so traffic has to drive round.
static func _clear_island(world: SimWorld, center: Vector2i, radius: int) -> void:
	var rg: RoadGraph = world.road_graph
	var inside: Array[Vector2i] = []
	for y: int in range(center.y - radius, center.y + radius + 1):
		for x: int in range(center.x - radius, center.x + radius + 1):
			var t: Vector2i = Vector2i(x, y)
			if rg.extras.inside_roundabout(t) and rg.get_level(t) == RoadGraph.LEVEL_GROUND:
				inside.append(t)
				rg.remove_rect(Rect2i(t, Vector2i.ONE))
	if not inside.is_empty():
		refresh_after(inside, world)


static func place_ramp(world: SimWorld, payload: Dictionary) -> bool:
	var tile: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	if not world.milestones.is_unlocked("ramp"):
		return world._fail_action("Locked: reach the next milestone to unlock Ramp")
	if not world.road_graph.has_road(tile):
		return world._fail_action("A ramp goes on an existing road tile")
	if CityStart.is_historic_highway(world, tile):
		return world._fail_action(CityStart.HISTORIC_HIGHWAY_MSG)
	if world.road_graph.get_level(tile) == RoadGraph.LEVEL_RAMP:
		return world._fail_action("This is already a ramp")
	if world.funds < RoadGraph.RAMP_COST:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [RoadGraph.RAMP_COST, world.funds])
	if not world.road_graph.place_ramp(tile):
		return world._fail_action("Cannot build a ramp there")
	world.funds -= RoadGraph.RAMP_COST
	refresh_after([tile] as Array[Vector2i], world)
	return true


## The pieces of a diamond interchange around the crossing tile c: a highway on a bridge running along rotation (0 = east-west,
## 1 = north-south) over the existing road, a ramp on the bridge two tiles either side, and a slip street from each ramp down to the
## road on both sides of the highway.
static func interchange_plan(c: Vector2i, rotation: int) -> Dictionary:
	var d: Vector2i = Vector2i(1, 0) if rotation % 2 == 0 else Vector2i(0, 1)
	var p: Vector2i = Vector2i(d.y, d.x)
	var deck: Array[Vector2i] = []
	for k: int in range(-4, 5):
		deck.append(c + d * k)
	var ramps: Array[Vector2i] = [c + d * 2, c - d * 2]
	var slips: Array[Array] = []
	for sd: int in [1, -1]:
		for sp: int in [1, -1]:
			var r: Vector2i = c + d * (2 * sd)
			slips.append([r + p * sp, r + p * (2 * sp), r + p * (2 * sp) - d * sd])
	return {"deck": deck, "ramps": ramps, "slips": slips, "d": d, "p": p}


## A cloverleaf: the highway runs on a short bridge over the road, with a four-loop ramp in each corner (the loops are one-way and
## curl around 270 degrees) and a direct one-way ramp outside each loop. Tiles are given as (along the highway, along the road) from c.
## Loops carry traffic that turns left, the outer ramps the right turns, so every turn between the highway and the road is possible.
static func cloverleaf_plan(c: Vector2i, rotation: int) -> Dictionary:
	var d: Vector2i = Vector2i(1, 0) if rotation % 2 == 0 else Vector2i(0, 1)
	var p: Vector2i = Vector2i(d.y, d.x)
	var deck: Array[Vector2i] = []
	for k: int in range(-2, 3):
		deck.append(c + d * k)
	var highway: Array[Array] = []
	for sd: int in [1, -1]:
		var line: Array[Vector2i] = []
		for k: int in range(3, 9):
			line.append(c + d * (k * sd))
		highway.append(line)
	var ramps: Array[Vector2i] = []
	for k: int in [4, 6]:
		ramps.append(c + d * k)
		ramps.append(c - d * k)
	var loop0: Array = [Vector2i(4, -1), Vector2i(4, -2), Vector2i(4, -3), Vector2i(4, -4), Vector2i(3, -4), Vector2i(2, -4), Vector2i(2, -3), Vector2i(2, -2), Vector2i(1, -2)]
	var outer0: Array = [Vector2i(-6, -1), Vector2i(-6, -2), Vector2i(-6, -3), Vector2i(-6, -4), Vector2i(-6, -5), Vector2i(-6, -6), Vector2i(-5, -6), Vector2i(-4, -6), Vector2i(-3, -6), Vector2i(-2, -6), Vector2i(-1, -6)]
	var slips: Array[Array] = []
	var one_way: Array[bool] = []
	for line_v: Variant in highway:
		slips.append(line_v as Array)
		one_way.append(false)
	for base: Array in [loop0, outer0]:
		for turn: int in range(4):
			var out: Array[Vector2i] = []
			for t_v: Variant in base:
				var t: Vector2i = t_v as Vector2i
				for _i: int in range(turn):
					t = Vector2i(-t.y, t.x)
				out.append(c + d * t.x + p * t.y)
			slips.append(out)
			one_way.append(true)
	return {"deck": deck, "ramps": ramps, "slips": slips, "slip_one_way": one_way, "highway_lines": 2, "ramp_road": "road", "d": d, "p": p, "reach": 6}


## Which of the interchange designs to use: "diamond" (the default) or "cloverleaf".
static func plan_for(kind: String, c: Vector2i, rotation: int) -> Dictionary:
	if kind == "trumpet":
		return trumpet_plan(c, rotation)
	return cloverleaf_plan(c, rotation) if kind == "cloverleaf" else interchange_plan(c, rotation)


## A trumpet: a highway ends at another highway. The road being clicked must be a dead end (its last tile is c) coming from the
## minus side of the road axis. The through highway runs across 5 tiles beyond the end. Right turns have direct one-way ramps;
## the two left turns use a loop that crosses over the through highway on a bridge. Tiles are (along the highway, along the stem).
static func trumpet_plan(c: Vector2i, rotation: int) -> Dictionary:
	var d: Vector2i = Vector2i(1, 0) if rotation % 2 == 0 else Vector2i(0, 1)
	var p: Vector2i = Vector2i(d.y, d.x)
	# c is the end of the stem; the through highway is 5 tiles beyond it along +p.
	var origin: Vector2i = c + p * 5
	var slips: Array[Array] = []
	var one_way: Array[bool] = []
	var bridge: Array[bool] = []
	var through: Array[Vector2i] = []
	for k: int in range(-12, 13):
		through.append(origin + d * k)
	slips.append(through)
	one_way.append(false)
	bridge.append(false)
	var lines: Array[Array] = []
	var r1: Array[Vector2i] = []
	for k: int in range(1, 6):
		r1.append(Vector2i(-8, -k))
	for k: int in range(-7, 0):
		r1.append(Vector2i(k, -5))
	var r2: Array[Vector2i] = []
	for k: int in range(1, 9):
		r2.append(Vector2i(k, -5))
	for k: int in range(4, 0, -1):
		r2.append(Vector2i(8, -k))
	var r3_ground: Array[Vector2i] = []
	for k: int in range(1, 5):
		r3_ground.append(Vector2i(10, k))
	for k: int in range(9, -4, -1):
		r3_ground.append(Vector2i(k, 4))
	var r3_deck: Array[Vector2i] = []
	for k: int in range(4, -5, -1):
		r3_deck.append(Vector2i(-4, k))
	var r4_deck: Array[Vector2i] = []
	for k: int in range(-4, 3):
		r4_deck.append(Vector2i(4, k))
	var r4_ground: Array[Vector2i] = [Vector2i(5, 2), Vector2i(6, 2), Vector2i(7, 2), Vector2i(7, 1)]
	var order: Array = [[r1, false], [r2, false], [r3_ground, false], [r3_deck, true], [r4_deck, true], [r4_ground, false]]
	for entry_v: Variant in order:
		var entry: Array = entry_v as Array
		var out: Array[Vector2i] = []
		for t_v: Variant in (entry[0] as Array):
			var t: Vector2i = t_v as Vector2i
			out.append(origin + d * t.x + p * t.y)
		slips.append(out)
		one_way.append(true)
		bridge.append(bool(entry[1]))
	var ramps: Array[Vector2i] = []
	ramps.append(c)
	for u: int in [-8, 7, 8, 10]:
		ramps.append(origin + d * u)
	return {"deck": [] as Array[Vector2i], "ramps": ramps, "slips": slips, "slip_one_way": one_way, "slip_bridge": bridge, "highway_lines": 1, "ramp_road": "road", "d": d, "p": p, "origin": origin, "stem": true}


## Whether an interchange fits here, and what it costs. The tile must be a straight ground road going across the highway, with a
## little straight road either side, and the rest of the ground must be clear.
static func check_interchange(world: SimWorld, c: Vector2i, rotation: int, kind: String = "diamond") -> Dictionary:
	var rg: RoadGraph = world.road_graph
	var plan: Dictionary = plan_for(kind, c, rotation)
	var reach: int = int(plan.get("reach", 3))
	var d: Vector2i = plan["d"] as Vector2i
	var p: Vector2i = plan["p"] as Vector2i
	var is_trumpet: bool = bool(plan.get("stem", false))
	if not rg.has_road(c) or rg.get_level(c) != RoadGraph.LEVEL_GROUND or rg.extras.roundabout.has(c):
		return {"ok": false, "reason": "Click a plain road tile for the interchange", "cost": 0}
	if is_trumpet:
		for k: int in range(0, 5):
			var st: Vector2i = c - p * k
			if not rg.has_road(st) or rg.get_level(st) != RoadGraph.LEVEL_GROUND:
				return {"ok": false, "reason": "Click the end of a road that runs straight for 5 tiles", "cost": 0}
		if rg.has_road(c + p):
			return {"ok": false, "reason": "A trumpet goes at the end of a road, with nothing beyond it", "cost": 0}
	else:
		for k: int in range(-reach, reach + 1):
			var t: Vector2i = c + p * k
			if not rg.has_road(t) or rg.get_level(t) != RoadGraph.LEVEL_GROUND:
				return {"ok": false, "reason": "The road needs %d straight tiles on each side of the highway" % reach, "cost": 0}
	var deck: Array[Vector2i] = plan["deck"] as Array[Vector2i]
	for dt: Vector2i in deck:
		if not world.sanctuary.can_build(world.sanctuary_layer, "", dt):
			return {"ok": false, "reason": SanctuarySystem.PROTECTED, "cost": 0}
		if dt != c and not world.terrain.in_tile_bounds(dt.x, dt.y):
			return {"ok": false, "reason": "The highway would run off the map", "cost": 0}
	var cost: int = 0
	if not deck.is_empty():
		cost = rg.estimate_cost(deck, "highway", world.terrain, RoadGraph.LEVEL_BRIDGE)
		if cost < 0:
			return {"ok": false, "reason": "The highway cannot cross here (something is in the way)", "cost": 0}
	var slip_index: int = -1
	var plan_ramps: int = (plan["ramps"] as Array).size()
	var highway_lines: int = int(plan.get("highway_lines", 0))
	var bridge_flags: Array = plan.get("slip_bridge", []) as Array
	var highway_tiles: Dictionary = {}
	for hv: Variant in (plan["slips"] as Array).slice(0, highway_lines):
		for ht: Variant in (hv as Array):
			highway_tiles[ht as Vector2i] = true
	for slip_v: Variant in (plan["slips"] as Array):
		slip_index += 1
		var slip: Array[Vector2i] = []
		slip.assign(slip_v as Array)
		var on_bridge: bool = slip_index < bridge_flags.size() and bool(bridge_flags[slip_index])
		for t: Vector2i in slip:
			if not world.sanctuary.can_build(world.sanctuary_layer, "", t):
				return {"ok": false, "reason": SanctuarySystem.PROTECTED, "cost": 0}
			if world.terrain != null and (not world.terrain.in_tile_bounds(t.x, t.y) or world.terrain.is_water_tile(t.x, t.y)):
				return {"ok": false, "reason": "There is not enough room for the slip roads", "cost": 0}
			if rg.has_road(t):
				var reuse: bool = (slip_index < highway_lines and RoadGraph.is_highway(rg.get_road_type(t)) and rg.get_level(t) == RoadGraph.LEVEL_GROUND) or (on_bridge and highway_tiles.has(t))
				if not reuse:
					return {"ok": false, "reason": "There is not enough room for the slip roads", "cost": 0}
			var ti: int = t.y * world.width + t.x
			if world.get_building_at(t.x, t.y).size() > 0 or world.services.tile_to_service[ti] >= 0 or world.utilities.tile_to_utility[ti] >= 0:
				return {"ok": false, "reason": "A building, service or park is in the way of a slip road", "cost": 0}
		var slip_cost: int = rg.estimate_cost(slip, "highway" if slip_index < highway_lines else str(plan.get("ramp_road", ZoneStreets.STREET)), world.terrain, RoadGraph.LEVEL_BRIDGE if on_bridge else RoadGraph.LEVEL_GROUND)
		if slip_cost < 0:
			return {"ok": false, "reason": "A slip road cannot be built here (something is in the way)", "cost": 0}
		cost += slip_cost
	cost += plan_ramps * RoadGraph.RAMP_COST
	return {"ok": true, "reason": "", "cost": cost}


static func place_interchange(world: SimWorld, payload: Dictionary) -> bool:
	var c: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	var rotation: int = int(payload.get("rotation", 0))
	if not world.milestones.is_unlocked("ramp") or not world.milestones.is_unlocked("bridge") or not world.milestones.is_unlocked("highway"):
		return world._fail_action("Locked: reach the next milestone to unlock highway interchanges")
	var kind: String = str(payload.get("kind", "diamond"))
	var info: Dictionary = check_interchange(world, c, rotation, kind)
	if not bool(info["ok"]):
		return world._fail_action(str(info["reason"]))
	var cost: int = int(info["cost"])
	if world.funds < cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
	var rg: RoadGraph = world.road_graph
	var plan: Dictionary = plan_for(kind, c, rotation)
	var changed: Array[Vector2i] = []
	if not (plan["deck"] as Array).is_empty():
		var res: Dictionary = rg.place_tiles(plan["deck"] as Array[Vector2i], "highway", world.terrain, {"level": RoadGraph.LEVEL_BRIDGE})
		if not bool(res.get("valid", false)):
			return world._fail_action("The highway cannot cross here")
		changed.append_array(res["changed"] as Array[Vector2i])
	var n: int = -1
	var plan_highway_lines: int = int(plan.get("highway_lines", 0))
	var one_way_flags: Array = plan.get("slip_one_way", []) as Array
	var bridge_flags: Array = plan.get("slip_bridge", []) as Array
	for slip_v: Variant in (plan["slips"] as Array):
		n += 1
		var slip: Array[Vector2i] = []
		slip.assign(slip_v as Array)
		var is_one_way: bool = n < one_way_flags.size() and bool(one_way_flags[n])
		var sres: Dictionary = rg.place_tiles(slip, "highway" if n < plan_highway_lines else str(plan.get("ramp_road", ZoneStreets.STREET)), world.terrain, {"one_way": is_one_way, "level": RoadGraph.LEVEL_BRIDGE if (n < bridge_flags.size() and bool(bridge_flags[n])) else RoadGraph.LEVEL_GROUND})
		changed.append_array(sres.get("changed", []) as Array[Vector2i])
	# When the road underneath is a highway too, the slip roads need ramps on it as well.
	var axis: Vector2i = plan["d"] as Vector2i
	for k: int in range(-int(plan.get("reach", 3)), int(plan.get("reach", 3)) + 1):
		var t: Vector2i = c + (plan["p"] as Vector2i) * k
		if bool(plan.get("stem", false)) or not RoadGraph.is_highway(rg.get_road_type(t)) or rg.get_level(t) != RoadGraph.LEVEL_GROUND:
			continue
		for side: Vector2i in [t + axis, t - axis]:
			if rg.has_road(side) and rg.get_level(side) == RoadGraph.LEVEL_GROUND and not RoadGraph.is_highway(rg.get_road_type(side)) and rg.place_ramp(t):
				changed.append(t)
	# Ramps go last: some of them sit on highway tiles laid just above.
	for ramp: Vector2i in (plan["ramps"] as Array[Vector2i]):
		if rg.place_ramp(ramp):
			changed.append(ramp)
	world.last_action_error = ""
	world.funds -= cost
	refresh_after(changed, world)
	return true


## Bans trucks from the stretch of road between two junctions, or lets them back on.
static func toggle_truck_ban(world: SimWorld, payload: Dictionary) -> bool:
	var tile: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	var rg: RoadGraph = world.road_graph
	var eid: int = rg.get_edge_for_tile(tile)
	if not rg.has_road(tile) or eid < 0:
		return world._fail_action("Click a road between two junctions to ban or allow trucks")
	if CityStart.is_historic_highway(world, tile):
		return world._fail_action(CityStart.HISTORIC_HIGHWAY_MSG)
	var tiles: Array[Vector2i] = rg.edges[eid]["tiles"] as Array[Vector2i]
	var ban: bool = not rg.extras.no_trucks.has(tile)
	for t: Vector2i in tiles:
		if ban:
			rg.extras.no_trucks[t] = true
		else:
			rg.extras.no_trucks.erase(t)
	world.traffic.dirty = true
	world.last_action_error = ""
	return true


const JUNCTION_COST: Dictionary = {"auto": 0, "stop": 100, "lights": 800}
const FLIP_COST: int = 50


## Sets stop signs, traffic lights or the automatic choice at a junction.
static func set_junction(world: SimWorld, payload: Dictionary) -> bool:
	var tile: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	var control: String = str(payload.get("control", "auto"))
	var rg: RoadGraph = world.road_graph
	if not rg.is_junction(tile):
		return world._fail_action("Click a junction, where three or more roads meet")
	if CityStart.is_historic_highway(world, tile):
		return world._fail_action(CityStart.HISTORIC_HIGHWAY_MSG)
	if rg.extras.roundabout.has(tile):
		return world._fail_action("A roundabout controls its own traffic")
	if not JUNCTION_COST.has(control):
		return false
	if rg.junction_control(tile) == control and rg.extras.junction.has(tile) == (control != "auto"):
		return world._fail_action("This junction already has that")
	var cost: int = int(JUNCTION_COST[control])
	if world.funds < cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
	if not rg.set_junction_control(tile, control):
		return false
	world.funds -= cost
	world.traffic.dirty = true
	world.road_tiles_changed.emit([tile] as Array[Vector2i])
	return true


## Turns a one-way street around, from one junction to the next.
static func flip_one_way(world: SimWorld, payload: Dictionary) -> bool:
	var tile: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	var rg: RoadGraph = world.road_graph
	if CityStart.is_historic_highway(world, tile):
		return world._fail_action(CityStart.HISTORIC_HIGHWAY_MSG)
	if not rg.extras.one_way.has(tile):
		return world._fail_action("Click a one-way street to turn it around")
	var eid: int = rg.get_edge_for_tile(tile)
	var path: Array[Vector2i] = [tile]
	if eid >= 0:
		path = rg.edges[eid]["tiles"] as Array[Vector2i]
	if world.funds < FLIP_COST:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [FLIP_COST, world.funds])
	var changed: Array[Vector2i] = []
	for t: Vector2i in path:
		if rg.extras.one_way.has(t) and not rg.is_junction(t):
			rg.extras.one_way[t] = (int(rg.extras.one_way[t]) + 2) % 4
			changed.append(t)
	if changed.is_empty():
		return false
	rg.update_local(changed)
	world.funds -= FLIP_COST
	world.traffic.dirty = true
	world.road_tiles_changed.emit(changed)
	return true


## Whether a line would run through a public building or a park. Homes, shops and factories make way for a
## road, and power and water infrastructure can share a tile with one.
static func building_in_way(world: SimWorld, line: Array[Vector2i]) -> bool:
	for t: Vector2i in line:
		var i: int = t.y * world.width + t.x
		if world.services.tile_to_service[i] >= 0:
			return true
	return false


## Cost and problem of a drawn chain, for the hint beside the mouse. Returns {"problem": String, "cost": int}.
static func check(world: SimWorld, line: Array[Vector2i], road_type: String, level: int, ring: bool = false) -> Dictionary:
	for i: int in range(line.size()):
		var tile: Vector2i = line[i]
		if CityStart.is_historic_rail(world, tile) and not (level == RoadGraph.LEVEL_BRIDGE and _crosses_rail(world, line, i)):
			return {"problem": "historic_rail", "cost": 0}
		if not world.sanctuary.can_build(world.sanctuary_layer, "", tile):
			return {"problem": SanctuarySystem.PROTECTED, "cost": 0}
	# A ground road over rough land is judged on the land as it will be once shaped.
	var earth: Dictionary = Earthworks.plan(world, line) if level == RoadGraph.LEVEL_GROUND and not ring else {"heights": {}, "cost": 0}
	var before: Dictionary = Earthworks.apply(world, earth["heights"] as Dictionary)
	var result: Dictionary = _check_as_it_is(world, line, road_type, level, ring)
	Earthworks.apply(world, before)
	if str(result["problem"]).is_empty():
		result["cost"] = int(result["cost"]) + int(earth["cost"])
		result["earth"] = earth
	return result


static func _check_as_it_is(world: SimWorld, line: Array[Vector2i], road_type: String, level: int, ring: bool) -> Dictionary:
	var problem: String = world.road_graph.validate_road_line(line, road_type, world.terrain, level, ring)
	if problem.is_empty() and building_in_way(world, line):
		problem = "building"
	if not problem.is_empty():
		return {"problem": problem, "cost": -1}
	return {"problem": "", "cost": world.road_graph.estimate_cost(line, road_type, world.terrain, level, ring)}


static func _build(world: SimWorld, line: Array[Vector2i], road_type: String, opts: Dictionary) -> bool:
	var level: int = int(opts.get("level", RoadGraph.LEVEL_GROUND))
	var info: Dictionary = check(world, line, road_type, level, bool(opts.get("roundabout", false)))
	match str(info["problem"]):
		"":
			pass
		"water":
			return world._fail_action("Cannot build road on water")
		"slope":
			return world._fail_action("Cannot build road: terrain is too steep")
		"short":
			return world._fail_action("A bridge or tunnel needs at least three tiles")
		"occupied":
			return world._fail_action(PROBLEM_OCCUPIED)
		"building":
			return world._fail_action(PROBLEM_BUILDING)
		"raised":
			return world._fail_action(PROBLEM_RAISED)
		"ring":
			return world._fail_action(PROBLEM_RING)
		"historic_highway":
			return world._fail_action(CityStart.HISTORIC_HIGHWAY_MSG)
		"historic_rail":
			return world._fail_action(CityStart.HISTORIC_RAIL_MSG)
		SanctuarySystem.PROTECTED:
			return world._fail_action(SanctuarySystem.PROTECTED)
		_:
			return world._fail_action("Cannot build road there")
	var style: String = str(opts.get("bridge_style", BridgeTypes.DEFAULT))
	var extra: int = BridgeTypes.build_extra(world.road_graph, line, road_type, level, style)
	var cost: int = int(info["cost"]) + extra
	if world.funds < cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
	var earth: Dictionary = info["earth"] as Dictionary
	var land: Dictionary = Earthworks.apply(world, earth["heights"] as Dictionary)
	var res: Dictionary = world.road_graph.place_tiles(line, road_type, world.terrain, opts)
	if not bool(res.get("valid", false)):
		Earthworks.apply(world, land)
		return world._fail_action("Cannot build road there")
	var changed: Array[Vector2i] = res.get("changed", []) as Array[Vector2i]
	if changed.is_empty():
		Earthworks.apply(world, land)
		return world._fail_action("Road already exists there")
	world.last_action_error = ""
	world.funds -= int(res.get("cost", 0)) + int(earth["cost"]) + extra
	if level == RoadGraph.LEVEL_BRIDGE:
		for t: Vector2i in changed:
			if world.road_graph.get_level(t) == RoadGraph.LEVEL_BRIDGE or world.road_graph.extras.span.has(t):
				world.road_graph.extras.bridge_style[t] = style
	if not land.is_empty():
		world.last_land_change = land
		TerrainTools.commit_change(world, land)
	# Before the refresh, so the road is drawn along its true line at once. Roads that were there already keep their shape.
	var offsets: Dictionary = opts.get("line", {}) as Dictionary
	for t: Vector2i in changed:
		if offsets.has(t):
			world.road_graph.extras.line[t] = offsets[t]
	refresh_after(changed, world)
	return true


## Lays the small streets of a new zone in one go, so the city is refreshed once and not for every row.
static func place_zone_streets(world: SimWorld, lines: Array[Array]) -> void:
	var changed: Array[Vector2i] = []
	for line: Array in lines:
		var tiles: Array[Vector2i] = []
		tiles.assign(line)
		var res: Dictionary = world.road_graph.place_tiles(tiles, ZoneStreets.STREET, world.terrain)
		if bool(res.get("valid", false)):
			world.funds -= int(res.get("cost", 0))
			changed.append_array(res["changed"] as Array[Vector2i])
	if not changed.is_empty():
		refresh_after(changed, world)


## Brings everything that depends on roads up to date after these tiles changed.
static func refresh_after(changed: Array[Vector2i], world: SimWorld) -> void:
	for t: Vector2i in changed:
		if int(world.zone_layer.get_value(t.x, t.y)) != Zones.Type.NONE:
			world.zone_layer.set_value(t.x, t.y, float(Zones.Type.NONE))
	var lo: Vector2i = changed[0]
	var hi: Vector2i = changed[0]
	for t: Vector2i in changed:
		lo = Vector2i(mini(lo.x, t.x), mini(lo.y, t.y))
		hi = Vector2i(maxi(hi.x, t.x), maxi(hi.y, t.y))
	world._refresh_lots_in_rect(TilePicking.rect_between(lo, hi, Rect2i(0, 0, world.width, world.height)))
	world.services.refresh_soon(world)
	world.neighbours.refresh_connections(world)
	world.utilities.recompute(world)
	world.road_tiles_changed.emit(changed)
	world.utilities_changed.emit()
	world.services_changed.emit()
	world.traffic.dirty = true
	if world.options.small_streets and not world.wide.waiting_zones.is_empty():
		ZoneStreets.serve_waiting(world)


## The level a drawn road is built at. "auto" (the default tool setting) lays it on the ground and only turns it into a bridge over water
## or a tunnel through a hill when the ground cannot carry it, so the player never has to pick. Anything else is taken as chosen.
static func resolve_level(world: SimWorld, line: Array[Vector2i], road_type: String, level_name: String) -> int:
	if level_name != "auto":
		return _level_from(level_name)
	var ground: Dictionary = check(world, line, road_type, RoadGraph.LEVEL_GROUND)
	var why: String = str(ground["problem"])
	if why.is_empty() or (why != "water" and why != "slope" and why != "historic_rail") or line.size() < 3:
		return RoadGraph.LEVEL_GROUND
	var order: Array[int] = []
	order.assign([RoadGraph.LEVEL_BRIDGE] if why == "historic_rail" else [RoadGraph.LEVEL_BRIDGE, RoadGraph.LEVEL_TUNNEL] if why == "water" else [RoadGraph.LEVEL_TUNNEL, RoadGraph.LEVEL_BRIDGE])
	for level: int in order:
		if _locked_feature(world, road_type, level, false).is_empty() and str(check(world, line, road_type, level)["problem"]).is_empty():
			return level
	return RoadGraph.LEVEL_GROUND


## A bridge may pass over the old railway: straight across it, with land for the road on both sides.
static func _crosses_rail(world: SimWorld, line: Array[Vector2i], i: int) -> bool:
	if i <= 0 or i >= line.size() - 1:
		return false
	return line[i] - line[i - 1] == line[i + 1] - line[i] \
		and not CityStart.is_historic_rail(world, line[i - 1]) and not CityStart.is_historic_rail(world, line[i + 1])


static func _level_from(level_name: String) -> int:
	match level_name:
		"bridge":
			return RoadGraph.LEVEL_BRIDGE
		"tunnel":
			return RoadGraph.LEVEL_TUNNEL
	return RoadGraph.LEVEL_GROUND


static func _locked_feature(world: SimWorld, road_type: String, level: int, one_way: bool) -> String:
	if not world.milestones.is_unlocked(road_type):
		return str(world.road_graph.get_road_def(road_type).get("name", road_type.capitalize()))
	if level == RoadGraph.LEVEL_BRIDGE and not world.milestones.is_unlocked("bridge"):
		return "Bridge"
	if level == RoadGraph.LEVEL_TUNNEL and not world.milestones.is_unlocked("tunnel"):
		return "Tunnel"
	if one_way and not world.milestones.is_unlocked("one_way"):
		return "One-way streets"
	return ""
