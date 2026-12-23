class_name WalkPaths
extends RefCounted
## Wide footpaths and cycle paths: a tile each, dragged out in a line. Beside a road they widen its pavement, on their own they are a
## way with no cars. They are kept as small park-like services, so saving, bulldozing and undo treat them like any park.
## People whose home and work both lie by the same kind of path often walk or cycle instead of driving.

const KINDS: Array[String] = ["footpath", "cycle_path"]
const NEAR: int = 2 # how many tiles from the path a street still uses it
const REACH: Dictionary = {"footpath": 30, "cycle_path": 60} # longest trip, in tiles
const SHARE: float = 0.3 # of such trips that leave the car at home


## The tiles of a straight drag and what they would cost: {"problem", "tiles", "cost"}. Roads and buildings in the way are stepped over.
static func plan(world: SimWorld, from: Vector2i, to: Vector2i, kind: String) -> Dictionary:
	var tiles: Array[Vector2i] = []
	var out: Dictionary = {"problem": "", "tiles": tiles, "cost": 0}
	if not KINDS.has(kind):
		out["problem"] = "Unknown kind of path"
		return out
	var delta: Vector2i = to - from
	var step: Vector2i = Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
	var count: int = maxi(absi(delta.x), absi(delta.y))
	var why: String = ""
	for i: int in range(count + 1):
		var t: Vector2i = from + step * i
		var problem: String = "A path goes on dry, free ground"
		if not world.road_graph.has_road(t) and not world.terrain.is_water_tile(t.x, t.y):
			problem = world.get_placement_problem(kind, t)
		if problem.is_empty() and _free(world, t):
			tiles.append(t)
		elif why.is_empty():
			why = problem if not problem.is_empty() else "A path goes on dry, free ground"
	var each: int = int(world.services.get_def(kind).get("cost", 0))
	out["cost"] = tiles.size() * each
	if tiles.is_empty():
		out["problem"] = why
	elif world.funds < int(out["cost"]):
		out["problem"] = "Not enough funds (need $%d, have $%d)" % [out["cost"], world.funds]
	return out


static func _free(world: SimWorld, t: Vector2i) -> bool:
	if not Rect2i(0, 0, world.width, world.height).has_point(t):
		return false
	var i: int = t.y * world.width + t.x
	return world.tile_to_building[i] < 0 and world.services.tile_to_service[i] < 0 and world.utilities.tile_to_utility[i] < 0


static func apply(world: SimWorld, payload: Dictionary) -> bool:
	var kind: String = str(payload.get("kind", ""))
	var todo: Dictionary = plan(world, payload.get("from", Vector2i(-1, -1)) as Vector2i, payload.get("to", Vector2i(-1, -1)) as Vector2i, kind)
	if not str(todo["problem"]).is_empty():
		return world._fail_action(str(todo["problem"]))
	for t: Vector2i in todo["tiles"] as Array[Vector2i]:
		world._handle_place_service({"tile": t, "service_id": kind})
	world.traffic.dirty = true
	world.last_action_error = ""
	return true


## Whether there is a path of this kind close enough to a street tile.
static func near(world: SimWorld, t: Vector2i, kind: String) -> bool:
	for y: int in range(maxi(0, t.y - NEAR), mini(world.height, t.y + NEAR + 1)):
		for x: int in range(maxi(0, t.x - NEAR), mini(world.width, t.x + NEAR + 1)):
			var sid: int = world.services.tile_to_service[y * world.width + x]
			if sid >= 0 and str((world.services.service_buildings[sid] as Dictionary)["def_id"]) == kind:
				return true
	return false


static var _any_key: Array = []
static var _any: bool = false


## Whether the city has a path at all. Asked for every trip in the traffic, so it is remembered until a building comes or goes.
static func any(world: SimWorld) -> bool:
	var key: Array = [world.get_instance_id(), world.services.get_next_id(), world.services.service_buildings.size()]
	if key != _any_key:
		_any_key = key
		_any = world.services.service_buildings.values().any(func(s: Dictionary) -> bool: return KINDS.has(str(s["def_id"])))
	return _any


## The share of the trips from one street to another that are made on foot or by bicycle.
static func share(world: SimWorld, home: Vector2i, work: Vector2i) -> float:
	if not any(world):
		return 0.0
	var far: int = absi(home.x - work.x) + absi(home.y - work.y)
	for kind: String in KINDS:
		if far <= int(REACH[kind]) and near(world, home, kind) and near(world, work, kind):
			return SHARE
	return 0.0
