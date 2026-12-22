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
	var line: Array[Vector2i] = RoadShapes.tiles_for(shape, start, end, bounds)
	return _build(world, line, road_type, {"level": level, "one_way": bool(payload.get("one_way", false))})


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
