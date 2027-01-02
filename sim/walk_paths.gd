class_name WalkPaths
extends RefCounted
## Wide footpaths and cycle paths: a tile each, dragged out in a line. Beside a road they widen its pavement, on their own they are a
## way with no cars. They are kept as small park-like services, so saving, bulldozing and undo treat them like any park.
## People whose home and work both lie by the same kind of path often walk or cycle instead of driving.

const KINDS: Array[String] = ["footpath", "cycle_path"]
const NEAR: int = 2 # how many tiles from the path a street still uses it
const REACH: Dictionary = {"footpath": 30, "cycle_path": 60} # longest trip, in tiles
const SHARE: float = 0.3 # of such trips that leave the car at home

## Pedestrian streets: a footpath that joins a normal road within STREET_REACH tiles of path is a street buildings can front onto.
## Homes, shops, offices, parks and small services grow there; industry and the vehicle stations still need a road. A street carries
## power and water like a road, and the road it joins is where deliveries, rubbish trucks and ambulances come in.
const STREET_REACH: int = 12
const STREET_NEAR: int = 2 # tiles beside such a street that feel its quiet
const HOME_BONUS: float = 8.0 # added to residential desirability beside it
const SHOP_BONUS: float = 12.0 # added to commercial desirability beside it: people on foot are customers
const LAND_BONUS: float = 6.0 # added to land value beside it

static var _front_key: Array = []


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
	world.utilities.recompute(world) # a pedestrian street carries power and water
	world.utilities_changed.emit()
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


## Works out which footpath tiles are pedestrian streets (joined to a normal road within STREET_REACH tiles of path) and the tiles
## beside them. Remembered until paths or roads change. Returns the area whose street front changed (empty when nothing did), so the
## lots around it can be looked at again. Highways do not count as a road to join: nobody delivers from a highway.
static func refresh_front(world: SimWorld) -> Rect2i:
	var key: Array = [world.get_instance_id(), world.services.get_next_id(), world.services.service_buildings.size(), world.road_graph.revision, world.width]
	if key == _front_key:
		return Rect2i()
	_front_key = key
	var ls: LotSubdivider = world.lot_subdivider
	var w: int = world.width
	var h: int = world.height
	var paths: Dictionary = {}
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["def_id"]) == "footpath":
			var o: Vector2i = s["origin"] as Vector2i
			paths[o.y * w + o.x] = true
	var front: PackedByteArray = PackedByteArray()
	front.resize(w * h)
	var link: Dictionary = {}
	if not paths.is_empty():
		var dist: Dictionary = {}
		var queue: Array[int] = []
		for idx_v: Variant in paths.keys():
			var idx: int = int(idx_v)
			var t: Vector2i = Vector2i(idx % w, idx / w)
			for d: Vector2i in RoadGraph.DIRS:
				var nb: Vector2i = t + d
				if world.road_graph.has_road(nb) and not RoadGraph.is_highway(world.road_graph.get_road_type(nb)):
					link[idx] = nb
					dist[idx] = 1
					queue.append(idx)
					break
		var head: int = 0
		while head < queue.size():
			var cur: int = queue[head]
			head += 1
			if int(dist[cur]) >= STREET_REACH:
				continue
			var ct: Vector2i = Vector2i(cur % w, cur / w)
			for d: Vector2i in RoadGraph.DIRS:
				var nt: Vector2i = ct + d
				if nt.x < 0 or nt.y < 0 or nt.x >= w or nt.y >= h:
					continue
				var ni: int = nt.y * w + nt.x
				if paths.has(ni) and not dist.has(ni):
					dist[ni] = int(dist[cur]) + 1
					link[ni] = link[cur]
					queue.append(ni)
		for idx_v: Variant in dist.keys():
			front[int(idx_v)] = 1
	# What changed, for the caller to look at the lots again.
	var lo: Vector2i = Vector2i(w, h)
	var hi: Vector2i = Vector2i(-1, -1)
	var old: PackedByteArray = ls.street_front
	for i: int in range(w * h):
		if (old[i] if i < old.size() else 0) != front[i]:
			lo = Vector2i(mini(lo.x, i % w), mini(lo.y, i / w))
			hi = Vector2i(maxi(hi.x, i % w), maxi(hi.y, i / w))
	ls.street_front = front
	ls.street_link = link
	var near: PackedByteArray = PackedByteArray()
	near.resize(w * h)
	var near_list: PackedInt32Array = PackedInt32Array()
	if not link.is_empty():
		for i: int in range(w * h):
			if front[i] == 0:
				continue
			var cx: int = i % w
			var cy: int = i / w
			for y: int in range(maxi(0, cy - STREET_NEAR), mini(h, cy + STREET_NEAR + 1)):
				for x: int in range(maxi(0, cx - STREET_NEAR), mini(w, cx + STREET_NEAR + 1)):
					var j: int = y * w + x
					if near[j] == 0 and front[j] == 0:
						near[j] = 1
						near_list.append(j)
	ls.street_near = near
	ls.street_near_list = near_list
	if hi.x < 0:
		return Rect2i()
	return Rect2i(lo, hi - lo + Vector2i.ONE).grow(2).intersection(Rect2i(0, 0, w, h))


## Whether a tile is part of a pedestrian street (a footpath joined to a road).
static func is_street(world: SimWorld, t: Vector2i) -> bool:
	refresh_front(world)
	return t.x >= 0 and t.y >= 0 and t.x < world.width and t.y < world.height and world.lot_subdivider.street_front[t.y * world.width + t.x] != 0
