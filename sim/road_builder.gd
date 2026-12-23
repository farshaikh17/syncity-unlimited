class_name RoadBuilder
extends RefCounted
## The commands that build roads: what is checked, what it costs, and what has to be refreshed afterwards. Handles every road shape.

const ROUNDABOUT_RADII: Array[int] = [2, 3, 4]


static func place(world: SimWorld, payload: Dictionary) -> bool:
	var start: Vector2i = payload.get("start", Vector2i(-1, -1)) as Vector2i
	var end: Vector2i = payload.get("end", Vector2i(-1, -1)) as Vector2i
	var road_type: String = str(payload.get("road_type", "street"))
	var level: int = _level_from(str(payload.get("level", "ground")))
	var bounds: Rect2i = Rect2i(0, 0, world.width, world.height)
	var locked: String = _locked_feature(world, road_type, level, bool(payload.get("one_way", false)))
	if not locked.is_empty():
		return world._fail_action("Locked: reach the next milestone to unlock %s" % locked)
	var shape: RoadShapes.Shape = RoadShapes.shape_from_name(str(payload.get("shape", "straight")))
	var line: Array[Vector2i] = RoadShapes.tiles_for(shape, start, end, bounds, payload.get("via", Vector2i(-1, -1)) as Vector2i)
	return _build(world, line, road_type, {"level": level, "one_way": bool(payload.get("one_way", false)), "upgrade": bool(payload.get("upgrade", false))})


static func place_roundabout(world: SimWorld, payload: Dictionary) -> bool:
	var center: Vector2i = payload.get("center", Vector2i(-1, -1)) as Vector2i
	var radius: int = clampi(int(payload.get("radius", 3)), 2, 4)
	var road_type: String = str(payload.get("road_type", "road"))
	if not world.milestones.is_unlocked("roundabout"):
		return world._fail_action("Locked: reach the next milestone to unlock Roundabout")
	var line: Array[Vector2i] = RoadShapes.ring(center, radius, Rect2i(0, 0, world.width, world.height))
	if line.size() < 8:
		return world._fail_action("A roundabout does not fit here")
	var built: bool = _build(world, line, road_type, {"roundabout": true})
	if built:
		for entry_v: Variant in world.road_graph.extras.centers:
			if (entry_v as Dictionary)["c"] == center:
				return true
		world.road_graph.extras.centers.append({"c": center, "r": radius})
	return built


static func place_ramp(world: SimWorld, payload: Dictionary) -> bool:
	var tile: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	if not world.milestones.is_unlocked("ramp"):
		return world._fail_action("Locked: reach the next milestone to unlock Ramp")
	if not world.road_graph.has_road(tile):
		return world._fail_action("A ramp goes on an existing road tile")
	if world.road_graph.get_level(tile) == RoadGraph.LEVEL_RAMP:
		return world._fail_action("This is already a ramp")
	if world.funds < RoadGraph.RAMP_COST:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [RoadGraph.RAMP_COST, world.funds])
	if not world.road_graph.place_ramp(tile):
		return world._fail_action("Cannot build a ramp there")
	world.funds -= RoadGraph.RAMP_COST
	_after([tile] as Array[Vector2i], world)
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
	return cloverleaf_plan(c, rotation) if kind == "cloverleaf" else interchange_plan(c, rotation)


## Whether an interchange fits here, and what it costs. The tile must be a straight ground road going across the highway, with a
## little straight road either side, and the rest of the ground must be clear.
static func check_interchange(world: SimWorld, c: Vector2i, rotation: int, kind: String = "diamond") -> Dictionary:
	var rg: RoadGraph = world.road_graph
	var plan: Dictionary = plan_for(kind, c, rotation)
	var reach: int = int(plan.get("reach", 3))
	var d: Vector2i = plan["d"] as Vector2i
	var p: Vector2i = plan["p"] as Vector2i
	if not rg.has_road(c) or rg.get_level(c) != RoadGraph.LEVEL_GROUND or rg.extras.roundabout.has(c):
		return {"ok": false, "reason": "Click a plain road tile for the interchange", "cost": 0}
	for k: int in range(-reach, reach + 1):
		var t: Vector2i = c + p * k
		if not rg.has_road(t) or rg.get_level(t) != RoadGraph.LEVEL_GROUND:
			return {"ok": false, "reason": "The road needs %d straight tiles on each side of the highway" % reach, "cost": 0}
	var deck: Array[Vector2i] = plan["deck"] as Array[Vector2i]
	for dt: Vector2i in deck:
		if dt != c and not world.terrain.in_tile_bounds(dt.x, dt.y):
			return {"ok": false, "reason": "The highway would run off the map", "cost": 0}
	var cost: int = rg.estimate_cost(deck, "highway", world.terrain, RoadGraph.LEVEL_BRIDGE)
	if cost < 0:
		return {"ok": false, "reason": "The highway cannot cross here (something is in the way)", "cost": 0}
	var slip_index: int = -1
	var plan_ramps: int = (plan["ramps"] as Array).size()
	var highway_lines: int = int(plan.get("highway_lines", 0))
	for slip_v: Variant in (plan["slips"] as Array):
		slip_index += 1
		var slip: Array[Vector2i] = []
		slip.assign(slip_v as Array)
		for t: Vector2i in slip:
			if rg.has_road(t) or (world.terrain != null and (world.terrain.is_water_tile(t.x, t.y) or not world.terrain.in_tile_bounds(t.x, t.y))):
				return {"ok": false, "reason": "There is not enough room for the slip roads", "cost": 0}
			var ti: int = t.y * world.width + t.x
			if world.get_building_at(t.x, t.y).size() > 0 or world.services.tile_to_service[ti] >= 0 or world.utilities.tile_to_utility[ti] >= 0:
				return {"ok": false, "reason": "A building, service or park is in the way of a slip road", "cost": 0}
		cost += rg.estimate_cost(slip, "highway" if slip_index < highway_lines else str(plan.get("ramp_road", ZoneStreets.STREET)), world.terrain)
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
	var res: Dictionary = rg.place_tiles(plan["deck"] as Array[Vector2i], "highway", world.terrain, {"level": RoadGraph.LEVEL_BRIDGE})
	if not bool(res.get("valid", false)):
		return world._fail_action("The highway cannot cross here")
	changed.append_array(res["changed"] as Array[Vector2i])
	var n: int = -1
	var plan_highway_lines: int = int(plan.get("highway_lines", 0))
	var one_way_flags: Array = plan.get("slip_one_way", []) as Array
	for slip_v: Variant in (plan["slips"] as Array):
		n += 1
		var slip: Array[Vector2i] = []
		slip.assign(slip_v as Array)
		var is_one_way: bool = n < one_way_flags.size() and bool(one_way_flags[n])
		var sres: Dictionary = rg.place_tiles(slip, "highway" if n < plan_highway_lines else str(plan.get("ramp_road", ZoneStreets.STREET)), world.terrain, {"one_way": is_one_way})
		changed.append_array(sres.get("changed", []) as Array[Vector2i])
	# Ramps go last: some of them sit on highway tiles laid just above.
	for ramp: Vector2i in (plan["ramps"] as Array[Vector2i]):
		if rg.place_ramp(ramp):
			changed.append(ramp)
	world.last_action_error = ""
	world.funds -= cost
	_after(changed, world)
	return true


## Bans trucks from the stretch of road between two junctions, or lets them back on.
static func toggle_truck_ban(world: SimWorld, payload: Dictionary) -> bool:
	var tile: Vector2i = payload.get("tile", Vector2i(-1, -1)) as Vector2i
	var rg: RoadGraph = world.road_graph
	var eid: int = rg.get_edge_for_tile(tile)
	if not rg.has_road(tile) or eid < 0:
		return world._fail_action("Click a road between two junctions to ban or allow trucks")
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


## Cost and problem of a drawn chain, for the hint beside the mouse. Returns {"problem": String, "cost": int}.
static func check(world: SimWorld, line: Array[Vector2i], road_type: String, level: int) -> Dictionary:
	var problem: String = world.road_graph.validate_road_line(line, road_type, world.terrain, level)
	if not problem.is_empty():
		return {"problem": problem, "cost": -1}
	return {"problem": "", "cost": world.road_graph.estimate_cost(line, road_type, world.terrain, level)}


static func _build(world: SimWorld, line: Array[Vector2i], road_type: String, opts: Dictionary) -> bool:
	var level: int = int(opts.get("level", RoadGraph.LEVEL_GROUND))
	var info: Dictionary = check(world, line, road_type, level)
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
			return world._fail_action("A bridge or tunnel cannot cross an existing road")
		_:
			return world._fail_action("Cannot build road there")
	var cost: int = int(info["cost"])
	if world.funds < cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
	var res: Dictionary = world.road_graph.place_tiles(line, road_type, world.terrain, opts)
	if not bool(res.get("valid", false)):
		return world._fail_action("Cannot build road there")
	var changed: Array[Vector2i] = res.get("changed", []) as Array[Vector2i]
	if changed.is_empty():
		return world._fail_action("Road already exists there")
	world.last_action_error = ""
	world.funds -= int(res.get("cost", 0))
	_after(changed, world)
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
		_after(changed, world)


static func _after(changed: Array[Vector2i], world: SimWorld) -> void:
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
	if not world.wide.waiting_zones.is_empty():
		ZoneStreets.serve_waiting(world)


static func _level_from(level_name: String) -> int:
	match level_name:
		"bridge":
			return RoadGraph.LEVEL_BRIDGE
		"tunnel":
			return RoadGraph.LEVEL_TUNNEL
	return RoadGraph.LEVEL_GROUND


static func _locked_feature(world: SimWorld, road_type: String, level: int, one_way: bool) -> String:
	if not world.milestones.is_unlocked(road_type):
		return road_type.capitalize()
	if level == RoadGraph.LEVEL_BRIDGE and not world.milestones.is_unlocked("bridge"):
		return "Bridge"
	if level == RoadGraph.LEVEL_TUNNEL and not world.milestones.is_unlocked("tunnel"):
		return "Tunnel"
	if one_way and not world.milestones.is_unlocked("one_way"):
		return "One-way streets"
	return ""
