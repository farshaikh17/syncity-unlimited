class_name CarSampler
extends Node3D
## Drives 1 visual vehicle per N trips along TrafficSystem paths: left-hand lanes, curved corners, slowing at junctions, night lights.
## Vehicles queue behind each other and at red lights, crawl through jams, and go home in the second half of the day.

const CAR_LENGTH_M: float = 4.5
const MIN_PICK_PX: float = 7.0 # smaller than this on screen, a vehicle can't be clicked
const CAR_PALETTE: Array[Color] = [
	Color(0.80, 0.80, 0.79), Color(0.16, 0.17, 0.19), Color(0.52, 0.54, 0.56), Color(0.58, 0.13, 0.12),
	Color(0.15, 0.27, 0.46), Color(0.34, 0.40, 0.36), Color(0.66, 0.60, 0.50), Color(0.24, 0.38, 0.50),
]
const TAXI_COLOR: Color = Color(0.88, 0.66, 0.12)
const BUS_COLOR: Color = Color(0.66, 0.16, 0.14)
## Weighted body mix: mostly cars, a few vans, buses and trucks.
const BODY_MIX: Array[int] = [
	VehicleModels.Body.HATCHBACK, VehicleModels.Body.SEDAN, VehicleModels.Body.SUV, VehicleModels.Body.SEDAN, VehicleModels.Body.ESTATE,
	VehicleModels.Body.HATCHBACK, VehicleModels.Body.TAXI, VehicleModels.Body.PICKUP, VehicleModels.Body.VAN, VehicleModels.Body.SUV,
	VehicleModels.Body.HATCHBACK, VehicleModels.Body.SEDAN, VehicleModels.Body.ESTATE, VehicleModels.Body.TRUCK, VehicleModels.Body.SEDAN,
	VehicleModels.Body.SUV, VehicleModels.Body.VAN, VehicleModels.Body.HATCHBACK, VehicleModels.Body.BUS, VehicleModels.Body.TAXI,
	VehicleModels.Body.TANKER, VehicleModels.Body.SEDAN, VehicleModels.Body.SCOOTER,
]
## Cities in the Indian style: scooters and auto-rickshaws fill the streets.
const INDIAN_MIX: Array[int] = [
	VehicleModels.Body.SCOOTER, VehicleModels.Body.AUTO_RICKSHAW, VehicleModels.Body.HATCHBACK, VehicleModels.Body.SCOOTER, VehicleModels.Body.SEDAN,
	VehicleModels.Body.AUTO_RICKSHAW, VehicleModels.Body.SCOOTER, VehicleModels.Body.SUV, VehicleModels.Body.BUS, VehicleModels.Body.SCOOTER,
	VehicleModels.Body.HATCHBACK, VehicleModels.Body.AUTO_RICKSHAW, VehicleModels.Body.TRUCK, VehicleModels.Body.SCOOTER, VehicleModels.Body.SEDAN,
	VehicleModels.Body.AUTO_RICKSHAW, VehicleModels.Body.SCOOTER, VehicleModels.Body.HATCHBACK, VehicleModels.Body.TANKER, VehicleModels.Body.TAXI,
]
const AUTO_COLOR: Color = Color(0.10, 0.34, 0.20)
const ROAD_SURFACE_M: float = 0.22
const BRIDGE_DECK_M: float = 2.8
const CORNER_STEPS: int = 6
const CORNER_SPEED: float = 0.42
const JUNCTION_SPEED: float = 0.72
const MIN_GAP_M: float = 13.0
const ROUTE_BUDGET_USEC: int = 3000
## Up to these zoom distances vehicles use the full model, then the simple one, then a plain body.
const DETAIL_ZOOMS: Array[float] = [70.0, 250.0]
const EDGE_M: float = 12.0
const STOP_BEFORE_M: float = 2.6 # from the middle of a waiting vehicle to the line it waits at
const BUMPER_M: float = 0.5 # the space left between a waiting vehicle and the back of the one ahead
const PATIENCE_S: float = 5.0 # after this long behind a vehicle that isn't at a red light, squeeze past, so nobody is stuck for ever
const TURNS_PER_FRAME: int = 3
const USUAL_SPEED: float = 9.0
const LANE_FLOW: float = 0.9 # cars a second through one lane with traffic lights on the way

var _shadows: bool = true
var sim_world: SimWorld
var _mmis: Dictionary = {} # Body -> MultiMeshInstance3D
var _pool_mmi: MultiMeshInstance3D
var _material: ShaderMaterial
var _pool_material: ShaderMaterial
var animation_speed: float = 1.0
var _routes: Array[Dictionary] = [] # {"pts", "dirs", "cum", "speed", "key"}
var _car_route: PackedInt32Array = PackedInt32Array()
var _car_seg: PackedInt32Array = PackedInt32Array()
var _car_dist: PackedFloat32Array = PackedFloat32Array()
var _car_speed: PackedFloat32Array = PackedFloat32Array()
var _car_body: PackedInt32Array = PackedInt32Array()
var _car_paint: PackedColorArray = PackedColorArray()
const DEFAULT_MAX_CARS: int = 2500
var _max_cars: int = DEFAULT_MAX_CARS
var day_night: DayNightController
var camera_rig: CameraRig
var _detail: int = 0
var _busy: float = 1.0
var _route_cache: Dictionary = {} # route key -> route
var _waiting_paths: Array = []
var _rebuild_waiting: bool = false
var _places: LanePlaces = LanePlaces.new()
var _car_place: PackedInt32Array = PackedInt32Array() # the place each vehicle holds, or -1
var _car_wait: PackedFloat32Array = PackedFloat32Array() # seconds spent waiting; below 0 while held up by a red light
var _car_entry: PackedFloat32Array = PackedFloat32Array() # the distance along its route where the place it holds began


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	_routes.clear()
	_resize_cars(0)
	_route_cache.clear()
	_waiting_paths.clear()
	sim_world.traffic_updated.connect(_queue_rebuild)
	sim_world.road_tiles_changed.connect(func(_tiles: Array[Vector2i]) -> void:
		_route_cache.clear()
		_queue_rebuild()
	)
	rebuild_from_traffic()


## The traffic lights the cars obey.
func get_places() -> LanePlaces:
	return _places


## Shares night_factor with the day/night controller.
func get_night_materials() -> Array[ShaderMaterial]:
	_ensure_nodes()
	return [_material, _pool_material]


func set_max_cars(count: int) -> void:
	_max_cars = maxi(0, count)


## Working out every new route at once takes long enough to be seen as a hitch, so they are prepared a few per frame first.
func _queue_rebuild() -> void:
	_waiting_paths.clear()
	for entry: Dictionary in sim_world.traffic.trip_paths:
		_waiting_paths.append(entry["tiles"])
	_rebuild_waiting = true


func _prepare_waiting_routes() -> void:
	var start: int = Time.get_ticks_usec()
	while not _waiting_paths.is_empty() and Time.get_ticks_usec() - start < ROUTE_BUDGET_USEC:
		var tiles: Array[Vector2i] = _waiting_paths.pop_back() as Array[Vector2i]
		if tiles.size() >= 2:
			_route_for(tiles, hash(tiles))
	if _waiting_paths.is_empty():
		_rebuild_waiting = false
		rebuild_from_traffic()


func _route_for(tiles: Array[Vector2i], key: int) -> Dictionary:
	if not _route_cache.has(key):
		var made: Dictionary = _make_route(_tiles_to_lane_points(tiles, key), key)
		made["tiles"] = tiles
		_route_cache[key] = made
	return _route_cache[key] as Dictionary


func rebuild_from_traffic() -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	# Cars already on a route keep their place, so the monthly traffic update does not teleport them.
	var old_places: Dictionary = {} # route key -> PackedFloat32Array of distances
	for i: int in range(_car_route.size()):
		var key: int = int(_routes[_car_route[i]]["key"])
		var arr: PackedFloat32Array = old_places.get(key, PackedFloat32Array()) as PackedFloat32Array
		arr.append(_car_dist[i])
		old_places[key] = arr

	_routes.clear()
	_resize_cars(0)
	_places.reset(sim_world)
	var t_cfg: Dictionary = sim_world.tuning.get("traffic", {}) as Dictionary
	var per_car: int = maxi(1, int(t_cfg.get("cars_per_trips", 20)))
	var room: PackedFloat32Array = _share_that_fits(per_car)
	var remainder: float = 0.0
	var total: int = 0
	var n: int = -1
	for entry: Dictionary in sim_world.traffic.trip_paths:
		var tiles: Array[Vector2i] = entry["tiles"] as Array[Vector2i]
		var trips: int = int(entry["trips"])
		n += 1
		if tiles.size() < 2 or trips <= 0:
			continue
		remainder += float(trips) * room[n] / float(per_car)
		var num_cars: int = mini(floori(remainder), _max_cars - total)
		remainder -= floorf(remainder)
		if num_cars <= 0:
			continue
		var key: int = hash(tiles)
		var is_truck: bool = bool(entry.get("truck", false))
		var route: Dictionary = _route_for(tiles, key)
		var length: float = _route_length(route)
		_routes.append(route)
		route["out"] = _routes.size() - 1
		route["truck"] = is_truck
		route["round_trip"] = is_truck or bool(entry.get("errand", false))
		route.erase("back")
		var kept: PackedFloat32Array = old_places.get(key, PackedFloat32Array()) as PackedFloat32Array
		var going_home: PackedFloat32Array = PackedFloat32Array()
		var home_route: int = -1
		if old_places.has(hash([key])) or (_is_homeward() and kept.is_empty()):
			going_home = old_places.get(hash([key]), PackedFloat32Array()) as PackedFloat32Array
			home_route = _way_back(route["out"] as int)
		var spacing: float = maxf(MIN_GAP_M, length / float(num_cars))
		for k: int in range(num_cars):
			var on: int = int(route["out"])
			var d: float = fposmod(float(k) * spacing + float(posmod(key, 97)) * 1.7, length)
			if k < kept.size():
				d = kept[k]
			elif home_route >= 0:
				on = home_route
				if k - kept.size() < going_home.size():
					d = going_home[k - kept.size()]
			_append_car(on, d, key + k * 7919, VehicleModels.Body.TRUCK if is_truck else -1)
		total += num_cars
	if _route_cache.size() > _routes.size() * 3 + 200:
		_route_cache.clear()
	_allocate_multimeshes()
	step_animation(0.0)


## One lane passes only so many cars, and a full road shown with all its cars would never move again. For each trip: the share of its
## cars to show, so that a busy road is full, an overloaded one has queues, and both keep going.
func _share_that_fits(per_car: int) -> PackedFloat32Array:
	var paths: Array[Dictionary] = sim_world.traffic.trip_paths
	var w: int = sim_world.width
	var flow: Dictionary = {} # place -> cars a second
	var ts: float = sim_world.terrain.tile_size
	for entry: Dictionary in paths:
		var tiles: Array[Vector2i] = entry["tiles"] as Array[Vector2i]
		var per_second: float = float(int(entry["trips"])) / float(per_car) * USUAL_SPEED / (float(maxi(1, tiles.size())) * ts)
		for i: int in range(1, tiles.size()):
			if (tiles[i].x + tiles[i].y) % 3 != 0: # every third tile is enough
				continue
			var place: int = (tiles[i].y * w + tiles[i].x) * 4 + RoadGraph.DIRS.find(tiles[i] - tiles[i - 1])
			flow[place] = float(flow.get(place, 0.0)) + per_second
	var out: PackedFloat32Array = PackedFloat32Array()
	for entry: Dictionary in paths:
		var tiles: Array[Vector2i] = entry["tiles"] as Array[Vector2i]
		var worst: float = 0.0
		for i: int in range(1, tiles.size()):
			if (tiles[i].x + tiles[i].y) % 3 == 0:
				worst = maxf(worst, float(flow[(tiles[i].y * w + tiles[i].x) * 4 + RoadGraph.DIRS.find(tiles[i] - tiles[i - 1])]))
		out.append(minf(1.0, pow(LANE_FLOW / maxf(0.001, worst), 0.8)))
	return out


## Commuters drive to work before noon and home after it.
func _is_homeward() -> bool:
	return day_night != null and day_night.time_of_day >= 0.5


## The route home for a route out: the same roads the other way, or another way round where a one-way street is in between.
## Returns its number, or -1 when there is no way back.
func _way_back(out: int) -> int:
	var route: Dictionary = _routes[out]
	if route.has("back"):
		return int(route["back"])
	route["back"] = -1
	if not route.has("tiles") or sim_world == null:
		return -1
	var tiles: Array[Vector2i] = (route["tiles"] as Array[Vector2i]).duplicate()
	tiles.reverse()
	var rg: RoadGraph = sim_world.road_graph
	for t: Vector2i in tiles:
		if rg.extras.one_way.has(t):
			var res: Dictionary = rg.find_shortest_path(tiles[0], tiles[tiles.size() - 1], sim_world.traffic.edge_volumes)
			tiles.assign(res["tiles"] as Array)
			break
	if tiles.size() < 2:
		return -1
	var home: Dictionary = _route_for(tiles, hash([route["key"]]))
	home["out"] = out
	_routes.append(home)
	route["back"] = _routes.size() - 1
	return int(route["back"])


## Where a vehicle goes when it reaches the end of its route.
func _next_route(current: int) -> int:
	var out: int = int(_routes[current].get("out", current))
	if out >= _routes.size() or not _routes[out].has("round_trip"):
		return current
	var home: bool = current == out if bool(_routes[out]["round_trip"]) else _is_homeward()
	if not home:
		return out
	var back: int = _way_back(out)
	return back if back >= 0 else out


func populate_synthetic(count: int, path_points: PackedVector3Array) -> void:
	_ensure_nodes()
	_routes.clear()
	_resize_cars(0)
	_routes.append(_make_route(path_points, 0))
	var length: float = _route_length(_routes[0])
	for i: int in range(count):
		_append_car(0, fposmod(float(i) * 0.013, 1.0) * length, i * 7919)
	_allocate_multimeshes()
	step_animation(0.0)


func get_car_count() -> int:
	return _car_route.size()


## The vehicle under a screen point (within a few pixels of it), nearest first, or -1.
## From far away vehicles are only specks, so the click goes to the building or road under it instead.
func pick_car(cam: Camera3D, screen: Vector2, max_px: float = 24.0) -> int:
	var best: int = -1
	var best_d: float = INF
	var origin: Vector3 = cam.global_position
	var side: Vector3 = cam.global_transform.basis.x * CAR_LENGTH_M
	for i: int in range(_car_route.size()):
		var p: Vector3 = get_car_position(i)
		if cam.is_position_behind(p):
			continue
		var at: Vector2 = cam.unproject_position(p + Vector3(0.0, 0.8, 0.0))
		var size_px: float = at.distance_to(cam.unproject_position(p + Vector3(0.0, 0.8, 0.0) + side))
		if size_px < MIN_PICK_PX:
			continue
		var d: float = at.distance_to(screen)
		if d > minf(max_px, size_px):
			continue
		# Nearer vehicles win a tie, so a car in front of a far one is the one picked.
		d += origin.distance_to(p) * 0.002
		if d < best_d:
			best_d = d
			best = i
	return best


## What a clicked vehicle is doing: the tiles of its trip, what kind of vehicle it is and whether it carries goods.
func car_trip(i: int) -> Dictionary:
	if i < 0 or i >= _car_route.size():
		return {}
	var route: Dictionary = _routes[_car_route[i]]
	var tiles: Array[Vector2i] = route.get("tiles", [] as Array[Vector2i]) as Array[Vector2i]
	var out: int = int(route.get("out", _car_route[i]))
	if out != _car_route[i] and out < _routes.size():
		return {"tiles": _routes[out]["tiles"], "body": _car_body[i], "key": int(_routes[out]["key"]), "seed": int(_routes[out]["key"]) + i, "homeward": true, "errand": bool(_routes[out].get("round_trip", false))}
	return {"tiles": tiles, "body": _car_body[i], "key": int(route["key"]), "seed": int(route["key"]) + i, "errand": bool(route.get("round_trip", false))}


func get_car_position(i: int) -> Vector3:
	var route: Dictionary = _routes[_car_route[i]]
	return _sample_route(route, _car_dist[i])


func _process(delta: float) -> void:
	if _rebuild_waiting:
		_prepare_waiting_routes()
	if not _car_route.is_empty():
		step_animation(delta * animation_speed)


## Slow computers skip the small shadows under cars.
func set_shadows(on: bool) -> void:
	_shadows = on
	for mmi_v: Variant in _mmis.values():
		(mmi_v as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func step_animation(delta: float) -> void:
	if day_night != null:
		_busy = TrafficClock.share_for_world(sim_world, day_night.time_of_day) if sim_world != null else TrafficClock.share(day_night.time_of_day)
	var night: bool = _pool_material != null and float(_pool_material.get_shader_parameter("night_factor")) > 0.05
	if _pool_mmi != null:
		_pool_mmi.visible = night
	var pool_mm: MultiMesh = _pool_mmi.multimesh if _pool_mmi != null else null
	_pick_detail()
	# Vehicles outside the picture keep moving but are not drawn: x, z and squared radius of the part of the city on screen.
	var seen: Vector3 = _seen_circle()
	var used: PackedInt32Array = PackedInt32Array()
	used.resize(VehicleModels.Body.size())
	var pools: int = 0
	var mms: Array[MultiMesh] = []
	for body: int in range(VehicleModels.Body.size()):
		mms.append((_mmis[body] as MultiMeshInstance3D).multimesh if _mmis.has(body) else null)

	_places.advance(delta)
	# Jams melt away at night.
	var jam: float = clampf((_busy - 0.3) / 0.6, 0.0, 1.0)
	var queueing: bool = _places.is_ready()
	var turns: int = TURNS_PER_FRAME
	for i: int in range(_car_route.size()):
		var route: Dictionary = _routes[_car_route[i]]
		var cum: PackedFloat32Array = route["cum"]
		var speeds: PackedFloat32Array = route["speed"]
		var last: int = cum.size() - 2
		if last < 0:
			continue
		# Rush hours: only the share of cars that matter for this hour are out; the rest shrink away.
		var rank: float = float(posmod(i * 37 + 11, 100)) / 100.0
		var out_now: bool = _busy > rank
		var seg: int = mini(_car_seg[i], last)
		var lanes: PackedInt32Array = route["places"]
		var in_lane: bool = queueing and not lanes.is_empty()
		var speed: float = _car_speed[i] * speeds[seg]
		if in_lane:
			speed *= lerpf(1.0, _places.speed_at(lanes[seg]), jam)
		var d: float = _car_dist[i] + speed * delta
		if in_lane and out_now:
			d = _drive_in_lane(i, d, seg, cum, lanes, delta)
			if _car_place[i] < 0:
				continue # waits, unseen, for a gap to pull out into
			d = _keep_behind(i, d, seg, cum, lanes, delta)
		elif _car_place[i] >= 0:
			_places.leave(_car_place[i], i)
			_car_place[i] = -1
		if d >= cum[last + 1]:
			if turns > 0:
				turns -= 1
				_places.leave(_car_place[i], i)
				_car_place[i] = -1
				_car_route[i] = _next_route(_car_route[i])
				_car_dist[i] = 0.0
				_car_seg[i] = 0
			continue
		while seg < last and d > cum[seg + 1]:
			seg += 1
		_car_dist[i] = d
		_car_seg[i] = seg
		var frac: float = clampf((d - cum[seg]) / maxf(0.001, cum[seg + 1] - cum[seg]), 0.0, 1.0)
		var pts: PackedVector3Array = route["pts"]
		var dirs: PackedVector3Array = route["dirs"]
		var pos: Vector3 = pts[seg].lerp(pts[seg + 1], frac)
		if (pos.x - seen.x) * (pos.x - seen.x) + (pos.z - seen.y) * (pos.z - seen.y) > seen.z:
			continue
		if not out_now:
			continue
		# Point-wise headings are blended, so vehicles steer round bends instead of snapping.
		var fwd: Vector3 = dirs[seg].lerp(dirs[seg + 1], frac)
		var back: Vector3 = -fwd.normalized()
		var right: Vector3 = Vector3(back.z, 0.0, -back.x).normalized()
		# Vehicles shrink into the kerb at the ends of a trip instead of popping in and out.
		var fade: float = clampf(minf(d, cum[last + 1] - d) / 2.5, 0.02, 1.0)
		fade *= maxf(0.001, clampf((_busy - rank) / 0.08, 0.0, 1.0))
		var xf: Transform3D = Transform3D(Basis(right * fade, back.cross(right) * fade, back * fade), pos)
		var body: int = _car_body[i]
		mms[body].set_instance_transform(used[body], xf)
		mms[body].set_instance_color(used[body], _car_paint[i])
		used[body] += 1
		if night:
			pool_mm.set_instance_transform(pools, xf)
			pools += 1
	for body: int in range(mms.size()):
		if mms[body] != null:
			mms[body].visible_instance_count = used[body]
	if pool_mm != null:
		pool_mm.visible_instance_count = pools


## How far a vehicle really gets: it holds the place it is on, and moves to the next one only when that is free and the light is green.
func _drive_in_lane(i: int, wanted: float, seg: int, cum: PackedFloat32Array, lanes: PackedInt32Array, delta: float) -> float:
	var here: int = _car_place[i]
	if here < 0:
		var place: int = lanes[seg]
		if _places.holder(place) != LanePlaces.NOBODY:
			return _car_dist[i]
		# Joining a road takes a gap, not only an empty spot right behind somebody.
		for beside: int in [seg - 1, seg + 1]:
			if beside >= 0 and beside < lanes.size() and _places.holder(lanes[beside]) != LanePlaces.NOBODY:
				return _car_dist[i]
		_car_wait[i] = 0.0
		_places.take(place, i)
		_car_place[i] = place
		_car_entry[i] = cum[seg]
		here = place
	var at: int = seg
	while at < lanes.size() - 1:
		var line: float = cum[at + 1]
		if wanted < line - STOP_BEFORE_M:
			return wanted
		var next: int = lanes[at + 1]
		if next != here:
			var stop: float = maxf(_car_dist[i], line - STOP_BEFORE_M)
			if not _places.is_green(here, next):
				if _car_dist[i] <= line - STOP_BEFORE_M + 0.01:
					_car_wait[i] = -1.0
					return stop
			var ahead: int = _places.holder(next)
			if ahead == LanePlaces.NOBODY and _places.is_crossing(next) and (here >> 3) != (next >> 3):
				# Nobody drives onto a crossing before there is room behind it.
				var beyond: int = at + 2
				while beyond < lanes.size() and (lanes[beyond] >> 3) == (next >> 3):
					beyond += 1
				if beyond < lanes.size():
					ahead = _places.holder(lanes[beyond])
			# With or without lights, nobody drives into somebody who is still crossing.
			if ahead == LanePlaces.NOBODY and _places.is_crossing(next) and (here >> 3) != (next >> 3):
				ahead = _places.crossing_holder(next)
			if ahead != LanePlaces.NOBODY and ahead != i:
				if _car_wait[ahead] < 0.0:
					# The queue behind a red light. The count rises along it, so cars blocking each other in a ring are not taken for one.
					_car_wait[i] = _car_wait[ahead] + 0.02
					return stop
				# Only as impatient as the one ahead: a queue that is setting off is not stuck.
				_car_wait[i] = minf(maxf(_car_wait[i], 0.0), _car_wait[ahead]) + delta
				if _car_wait[i] < PATIENCE_S:
					return stop
			if wanted < line:
				return wanted
			_places.leave(here, i)
			_places.take(next, i)
			_car_place[i] = next
			_car_entry[i] = line
			_car_wait[i] = 0.0
			here = next
		at += 1
	return wanted


## One place per lane and tile still lets a long vehicle reach into the back of the one in the next place, so a follower also stops
## a vehicle's length short of the one ahead. Like every wait it ends after PATIENCE_S, so a ring of traffic can't lock for good.
func _keep_behind(i: int, wanted: float, seg: int, cum: PackedFloat32Array, lanes: PackedInt32Array, delta: float) -> float:
	var here: int = _car_place[i]
	var length: float = VehicleModels.body_length(_car_body[i] as VehicleModels.Body)
	var seen: int = here
	var places_ahead: int = 0
	for k: int in range(seg + 1, lanes.size()):
		if lanes[k] == seen or lanes[k] == here:
			continue
		seen = lanes[k]
		var ahead: int = _places.holder(seen)
		if ahead != LanePlaces.NOBODY and ahead != i:
			var limit: float = cum[k] + _car_dist[ahead] - _car_entry[ahead] - (length + VehicleModels.body_length(_car_body[ahead] as VehicleModels.Body)) * 0.5 - BUMPER_M
			if wanted <= limit:
				return wanted
			if _car_wait[ahead] < 0.0:
				_car_wait[i] = _car_wait[ahead] + 0.02
			else:
				_car_wait[i] = minf(maxf(_car_wait[i], 0.0), _car_wait[ahead]) + delta
				if _car_wait[i] >= PATIENCE_S:
					return wanted
			return maxf(_car_dist[i], limit)
		places_ahead += 1
		if places_ahead >= 2:
			break
	return wanted


## In far views the wheels and trim of a vehicle are smaller than a dot on screen, so simpler models are drawn.
func _pick_detail() -> void:
	var want: int = 0
	if camera_rig != null:
		var zoom: float = camera_rig.ground_zoom()
		want = 0 if zoom <= DETAIL_ZOOMS[0] else (1 if zoom <= DETAIL_ZOOMS[1] else 2)
	if want == _detail:
		return
	_detail = want
	for body_v: Variant in _mmis.keys():
		_apply_vehicle_mesh(_mmis[body_v] as MultiMeshInstance3D, int(body_v) as VehicleModels.Body, _detail)


## Middle (x, z) and squared radius of the ground on screen. When the horizon is in view everything counts as seen.
func _seen_circle() -> Vector3:
	var everything: Vector3 = Vector3(0.0, 0.0, INF)
	if camera_rig == null or camera_rig.camera == null or not camera_rig.camera.is_inside_tree():
		return everything
	var cam: Camera3D = camera_rig.camera
	var size: Vector2 = cam.get_viewport().get_visible_rect().size
	# The lowest ground is the furthest away at the edges of the picture.
	var ground: Plane = Plane(Vector3.UP, sim_world.terrain.sea_level if sim_world != null else 0.0)
	var middle: Variant = ground.intersects_ray(cam.project_ray_origin(size * 0.5), cam.project_ray_normal(size * 0.5))
	if middle == null:
		return everything
	var c: Vector3 = middle as Vector3
	var r: float = 0.0
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), Vector2(0.0, size.y), size]:
		var hit: Variant = ground.intersects_ray(cam.project_ray_origin(corner), cam.project_ray_normal(corner))
		if hit == null:
			return everything
		r = maxf(r, c.distance_to(hit as Vector3))
	return Vector3(c.x, c.z, (r + EDGE_M) * (r + EDGE_M))


## Slip ramps use the same axis, length, offset and height as the road mesh.
## Indices are route-local, so a crossing deck never inherits another route's height.
func _slip_ramp_points(tiles: Array[Vector2i], ground: Dictionary[int, bool]) -> Dictionary[int, Vector3]:
	var samples: Dictionary[int, Vector3] = {}
	var rg: RoadGraph = sim_world.road_graph
	var terrain: TerrainMap = sim_world.terrain
	var ts: float = terrain.tile_size
	for top: int in range(1, tiles.size() - 1):
		var tile: Vector2i = tiles[top]
		var flags: int = int(rg.extras.flyover.get(tile, 0))
		if (flags & Flyovers.RAMP) == 0:
			continue
		var axis: int = Flyovers.EAST_WEST if Flyovers.level_at(rg, tile, Flyovers.EAST_WEST) > 0 else Flyovers.NORTH_SOUTH
		var level: int = Flyovers.level_at(rg, tile, axis)
		if level == 0:
			continue
		var down: Vector2i = Flyovers.step_of(axis) * (-1 if (flags & Flyovers.RAMP_BACK) != 0 else 1)
		var direction: int = 1 if tiles[top + 1] == tile + down else -1
		var steps: int = Flyovers.RAMP_TILES[level]
		var bottom: int = top + direction * steps
		if bottom < 0 or bottom >= tiles.size() or tiles[top - direction] != tile - down:
			continue
		if Flyovers.level_at(rg, tiles[top - direction], axis) == 0:
			continue
		var clear: bool = true
		for step: int in range(steps + 1):
			var index: int = top + direction * step
			if tiles[index] != tile + down * step or samples.has(index):
				clear = false
				break
		if not clear:
			continue
		var end: int = _slip_ground_end(tiles, bottom, direction, down)
		if end < 0:
			continue
		var center: Vector3 = terrain.tile_to_world(tile.x, tile.y)
		center.y = maxf(terrain.get_tile_height(tile.x, tile.y), terrain.sea_level) + 0.24
		center += Vector3(absf(float(down.y)), 0.0, absf(float(down.x))) * 3.7
		for step: int in range(steps + 1):
			var index: int = top + direction * step
			var y: float = lerpf(Flyovers.HEIGHT_M[level], 0.1, float(step) / float(steps))
			samples[index] = center + Vector3(float(down.x) * ts * step, y, float(down.y) * ts * step)
		for index: int in range(bottom + direction, end + direction, direction):
			ground[index] = true
	return samples


## A ramp is useful when it lands just before a turn or the route's destination.
func _slip_ground_end(tiles: Array[Vector2i], bottom: int, direction: int, down: Vector2i) -> int:
	for offset: int in range(3):
		var index: int = bottom + direction * offset
		var next: int = index + direction
		if next < 0 or next >= tiles.size():
			return index
		if tiles[next] - tiles[index] != down:
			return -1 if Flyovers.is_turn(sim_world.road_graph, tiles[index]) else index
	return -1


## Lane-offset polyline through a tile path. Traffic keeps left, matching the painted stop lines.
func _tiles_to_lane_points(tiles: Array[Vector2i], key: int) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	var ts: float = sim_world.terrain.tile_size
	var outer: bool = posmod(key / 7, 2) == 0
	var n: int = tiles.size()
	if n < 2:
		return pts
	var rg: RoadGraph = sim_world.road_graph
	var takes_flyover: bool = posmod(key, 3) != 0
	var ground: Dictionary[int, bool] = {}
	var ramps: Dictionary[int, Vector3] = {}
	if takes_flyover and not rg.extras.flyover.is_empty():
		ramps = _slip_ramp_points(tiles, ground)
	for i: int in range(n):
		if ramps.has(i):
			pts.append(ramps[i])
			continue
		var on_deck: bool = takes_flyover and not ground.has(i)
		var centre: Vector2 = (Vector2(tiles[i]) + Vector2(0.5, 0.5)) * ts
		# Round a roundabout cars follow the circle it is drawn as, not its staircase of tiles.
		var circle: Vector3i = RoundaboutMesh.circle_at(sim_world.road_graph.extras, tiles[i])
		if circle.z > 0:
			var here: Vector2 = RoundaboutMesh.on_circle(circle, tiles[i], ts)
			if i > 0 and RoundaboutMesh.circle_at(sim_world.road_graph.extras, tiles[i - 1]) == circle:
				var mid: Vector2 = (Vector2(circle.x, circle.y) + Vector2(0.5, 0.5)) * ts
				var before: Vector2 = RoundaboutMesh.on_circle(circle, tiles[i - 1], ts) - mid
				for s: int in [1, 2]:
					pts.append(_on_road(mid + before.rotated(before.angle_to(here - mid) * float(s) / 3.0)))
			pts.append(_on_road(here))
			continue
		# On a road drawn at an angle or with a bend, cars follow its true line.
		if not rg.extras.line.is_empty() and (rg.extras.line.has(tiles[i]) or (i > 0 and rg.extras.line.has(tiles[i - 1])) or (i < n - 1 and rg.extras.line.has(tiles[i + 1]))):
			var here: Vector2 = _on_line(tiles[i], ts)
			var before: Vector2 = _on_line(tiles[i - 1], ts) if i > 0 else here
			var after: Vector2 = _on_line(tiles[i + 1], ts) if i < n - 1 else here
			var d_in: Vector2 = (here - before if i > 0 else after - here).normalized()
			var d_out: Vector2 = (after - here if i < n - 1 else here - before).normalized()
			var keep: float = _lane_offset(tiles[i], ts, outer)
			var l_in: Vector2 = Vector2(d_in.y, -d_in.x)
			var l_out: Vector2 = Vector2(d_out.y, -d_out.x)
			if i == 0:
				pts.append(_on_road(here + l_in * keep))
			else:
				pts.append(_on_road((before + here) * 0.5 + l_in * keep))
			if i > 0 and i < n - 1:
				pts.append(_on_road(here + (l_in + l_out).normalized() * keep))
			if i == n - 1:
				pts.append(_on_road(here + l_in * keep))
			continue
		var din: Vector2 = Vector2(tiles[i] - tiles[i - 1]).normalized() if i > 0 else Vector2(tiles[1] - tiles[0]).normalized()
		var dout: Vector2 = Vector2(tiles[i + 1] - tiles[i]).normalized() if i < n - 1 else din
		var off: float = _lane_offset(tiles[i], ts, outer)
		var off_in: float = (off + _lane_offset(tiles[i - 1], ts, outer)) * 0.5 if i > 0 else off
		var off_out: float = (off + _lane_offset(tiles[i + 1], ts, outer)) * 0.5 if i < n - 1 else off
		var left_in: Vector2 = Vector2(din.y, -din.x)
		var left_out: Vector2 = Vector2(dout.y, -dout.x)
		var enter: Vector2 = centre - din * ts * 0.5 + left_in * off_in if i > 0 else centre + left_in * off
		var leave: Vector2 = centre + dout * ts * 0.5 + left_out * off_out if i < n - 1 else centre + left_in * off
		if i == 0:
			pts.append(_on_road(enter))
		if din.dot(dout) > 0.5:
			var over: Vector3 = _on_road(leave)
			var axis: int = Flyovers.EAST_WEST if absf(dout.x) > 0.5 else Flyovers.NORTH_SOUTH
			# Two cars in three that go straight on take the flyover where there is one.
			if on_deck and Flyovers.level_at(sim_world.road_graph, tiles[i], axis) > 0:
				var rise: Vector2 = Flyovers.deck_heights(sim_world.road_graph, tiles[i], axis)
				over.y += rise.y if dout.x + dout.y > 0.0 else rise.x
			pts.append(over)
			continue
		var ctrl: Vector2 = centre + left_in * off + left_out * off
		var up: float = 0.0 # cars on a flyover stay on it round the bend
		if on_deck and Flyovers.is_turn(sim_world.road_graph, tiles[i]):
			up = Flyovers.HEIGHT_M[Flyovers.level_at(sim_world.road_graph, tiles[i], Flyovers.EAST_WEST)]
		for s: int in range(1, CORNER_STEPS + 1):
			var f: float = float(s) / float(CORNER_STEPS)
			pts.append(_on_road(enter.lerp(ctrl, f).lerp(ctrl.lerp(leave, f), f)) + Vector3(0.0, up, 0.0))
	return pts


## The point of a tile that its road really passes, in metres.
func _on_line(tile: Vector2i, ts: float) -> Vector2:
	return (Vector2(tile) + Vector2(0.5, 0.5) + (sim_world.road_graph.extras.line.get(tile, Vector2.ZERO) as Vector2)) * ts


func _lane_offset(tile: Vector2i, ts: float, outer: bool) -> float:
	if sim_world.road_graph.has_bus_lane(tile):
		# Cars keep out of the bus lane. On a one-way road that leaves them the other half.
		return ts * (-0.165 if sim_world.road_graph.get_road_type(tile) == "road" else 0.145)
	var middle_taken: bool = sim_world.road_graph.extras.rail.has(tile) or sim_world.road_graph.extras.middle.has(tile)
	if sim_world.road_graph.extras.side.has(tile):
		return ts * (0.22 if middle_taken else 0.145) # the kerb lane is footpath now
	if middle_taken:
		return ts * 0.30
	if sim_world.road_graph.has_road(tile) and sim_world.road_graph.get_road_type(tile) in RoadGraph.AVENUE_TYPES:
		return ts * (0.36 if outer else 0.17) # the middle of each painted lane, far enough apart to pass
	return ts * 0.165


func _on_road(p: Vector2) -> Vector3:
	var t: TerrainMap = sim_world.terrain
	var tx: int = clampi(floori(p.x / t.tile_size), 0, t.width - 1)
	var ty: int = clampi(floori(p.y / t.tile_size), 0, t.height - 1)
	var tile: Vector2i = Vector2i(tx, ty)
	var raised: float = sim_world.road_graph.raised_at(tile, p.x / t.tile_size - float(tx), p.y / t.tile_size - float(ty), t)
	if not is_nan(raised):
		return Vector3(p.x, raised + ROAD_SURFACE_M, p.y)
	if sim_world.road_graph.get_level(tile) == RoadGraph.LEVEL_TUNNEL:
		# Underground, so the cars are hidden beneath the ground until they come out of the portal.
		return Vector3(p.x, t.get_tile_height(tx, ty) - 6.0, p.y)
	var fx: float = clampf(p.x / t.tile_size - float(tx), 0.0, 1.0)
	var fy: float = clampf(p.y / t.tile_size - float(ty), 0.0, 1.0)
	var a: float = lerpf(t.get_corner_height(tx, ty), t.get_corner_height(tx + 1, ty), fx)
	var b: float = lerpf(t.get_corner_height(tx, ty + 1), t.get_corner_height(tx + 1, ty + 1), fx)
	return Vector3(p.x, maxf(lerpf(a, b, fy), t.sea_level) + ROAD_SURFACE_M, p.y)


func _make_route(points: PackedVector3Array, key: int) -> Dictionary:
	var pts: PackedVector3Array = PackedVector3Array()
	for p: Vector3 in points:
		if pts.is_empty() or p.distance_squared_to(pts[pts.size() - 1]) > 0.0004:
			pts.append(p)
	var n: int = pts.size()
	var cum: PackedFloat32Array = PackedFloat32Array()
	cum.resize(n)
	var speed: PackedFloat32Array = PackedFloat32Array()
	speed.resize(n)
	speed.fill(1.0)
	var dirs: PackedVector3Array = PackedVector3Array()
	dirs.resize(n)
	for i: int in range(1, n):
		cum[i] = cum[i - 1] + pts[i].distance_to(pts[i - 1])
	for i: int in range(n):
		var ahead: Vector3 = (pts[i + 1] - pts[i]).normalized() if i < n - 1 else Vector3.ZERO
		var behind: Vector3 = (pts[i] - pts[i - 1]).normalized() if i > 0 else Vector3.ZERO
		dirs[i] = (ahead + behind).normalized() if (ahead + behind).length_squared() > 0.001 else Vector3.FORWARD
		if i > 0 and i < n - 1 and ahead.dot(behind) < 0.995:
			speed[i] = CORNER_SPEED
			speed[i - 1] = minf(speed[i - 1], CORNER_SPEED)
	# Ease off through junctions even when driving straight on.
	if sim_world != null:
		for i: int in range(n):
			var tile: Vector2i = sim_world.terrain.world_to_tile(pts[i])
			if sim_world.road_graph.has_road(tile) and _road_degree(tile) >= 3:
				speed[i] = minf(speed[i], JUNCTION_SPEED)
	var places: PackedInt32Array = PackedInt32Array()
	if sim_world != null:
		places.resize(maxi(0, n - 1))
		for i: int in range(n - 1):
			var on: Vector2i = sim_world.terrain.world_to_tile((pts[i] + pts[i + 1]) * 0.5)
			# Two queues only where the two lanes are really drawn apart: a tram bed or a footpath leaves an avenue one lane a side.
			var ts: float = sim_world.terrain.tile_size
			var outer: bool = posmod(key / 7, 2) == 0 and not is_equal_approx(_lane_offset(on, ts, true), _lane_offset(on, ts, false))
			places[i] = LanePlaces.place(on, pts[i + 1] - pts[i], outer, sim_world.width)
	return {"pts": pts, "dirs": dirs, "cum": cum, "speed": speed, "places": places, "key": key}


func _road_degree(tile: Vector2i) -> int:
	var mask: int = sim_world.road_graph.get_neighbor_mask(tile)
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1) + ((mask >> 3) & 1)


func _route_length(route: Dictionary) -> float:
	var cum: PackedFloat32Array = route["cum"]
	return maxf(0.01, cum[cum.size() - 1]) if not cum.is_empty() else 0.01


func _sample_route(route: Dictionary, d: float) -> Vector3:
	var cum: PackedFloat32Array = route["cum"]
	var pts: PackedVector3Array = route["pts"]
	var seg: int = clampi(cum.bsearch(d) - 1, 0, maxi(0, pts.size() - 2))
	return pts[seg].lerp(pts[seg + 1], clampf((d - cum[seg]) / maxf(0.001, cum[seg + 1] - cum[seg]), 0.0, 1.0))


func _append_car(route_idx: int, dist: float, car_seed: int, body: int = -1) -> void:
	_car_route.append(route_idx)
	var at: float = clampf(dist, 0.0, _route_length(_routes[route_idx]) - 0.001)
	var cum: PackedFloat32Array = _routes[route_idx]["cum"]
	_car_seg.append(clampi(cum.bsearch(at, false) - 1, 0, maxi(0, cum.size() - 2)))
	_car_dist.append(at)
	# One speed per route: cars following each other never drive through one another.
	_car_speed.append(9.0 + float(posmod(int(_routes[route_idx]["key"]), 30)) * 0.1)
	var mix: Array[int] = INDIAN_MIX if sim_world != null and sim_world.wide.city_theme.begins_with("indian") else BODY_MIX
	_car_body.append(body if body >= 0 else mix[posmod(hash(car_seed), mix.size())])
	_car_paint.append(Color.WHITE)
	_car_place.append(-1)
	_car_wait.append(0.0)
	_car_entry.append(0.0)


func _resize_cars(n: int) -> void:
	_car_route.resize(n)
	_car_seg.resize(n)
	_car_dist.resize(n)
	_car_speed.resize(n)
	_car_body.resize(n)
	_car_paint.resize(n)
	_car_place.resize(n)
	_car_wait.resize(n)
	_car_entry.resize(n)


func _allocate_multimeshes() -> void:
	var counts: Dictionary = {}
	for body: int in _car_body:
		counts[body] = int(counts.get(body, 0)) + 1
	for body_v: Variant in _mmis.keys():
		(_mmis[body_v] as MultiMeshInstance3D).multimesh.instance_count = int(counts.get(body_v, 0))
	for i: int in range(_car_body.size()):
		var paint: Color = CAR_PALETTE[posmod(hash(i * 31 + _car_route[i]), CAR_PALETTE.size())]
		if _car_body[i] == VehicleModels.Body.TAXI:
			paint = TAXI_COLOR
		elif _car_body[i] == VehicleModels.Body.BUS:
			paint = BUS_COLOR
		elif _car_body[i] == VehicleModels.Body.AUTO_RICKSHAW:
			paint = AUTO_COLOR
		_car_paint[i] = paint
	_pool_mmi.multimesh.instance_count = _car_body.size()


func _ensure_nodes() -> void:
	if not _mmis.is_empty():
		return
	_material = ShaderMaterial.new()
	_material.shader = load("res://game/shaders/vehicle.gdshader") as Shader
	_material.set_shader_parameter("night_factor", 0.0)
	_pool_material = ShaderMaterial.new()
	_pool_material.shader = load("res://game/shaders/headlight_pool.gdshader") as Shader
	_pool_material.set_shader_parameter("night_factor", 0.0)
	for body: int in range(VehicleModels.Body.size()):
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "Vehicles_%s" % str(VehicleModels.Body.keys()[body]).to_lower()
		mmi.multimesh = mm
		_apply_vehicle_mesh(mmi, body as VehicleModels.Body, _detail)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_mmis[body] = mmi
	# Flat quad of light on the road ahead of each vehicle, drawn only at night.
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(4.4, 11.0)
	quad.center_offset = Vector3(0.0, 0.10, -7.6)
	var pool: MultiMesh = MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.mesh = _flip_v(quad)
	_pool_mmi = MultiMeshInstance3D.new()
	_pool_mmi.name = "HeadlightPools"
	_pool_mmi.multimesh = pool
	_pool_mmi.material_override = _pool_material
	_pool_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool_mmi.visible = false
	add_child(_pool_mmi)


func _apply_vehicle_mesh(mmi: MultiMeshInstance3D, body: VehicleModels.Body, detail: int) -> void:
	if detail == 0:
		var owner_mesh: ArrayMesh = _owner_vehicle_mesh(body)
		if owner_mesh != null:
			mmi.multimesh.mesh = owner_mesh
			mmi.material_override = null
			return
	mmi.multimesh.mesh = VehicleModels.get_mesh(body, detail)
	mmi.material_override = _material


## Approved owner vehicle GLBs used by traffic for the detail-0 (close-up) model.
## All owner vehicle GLBs face +Z, sit with bottom at Y = 0 and are centred in X/Z at real-world metres,
## so vehicle_mesh is called with target_length = 0 (no distortion) and yaw = PI because CarSampler places
## each instance with local +Z pointing opposite the direction of travel.
## Group 2: sports cars and supercars. TAXI and BUS keep their pre-existing owner meshes.
const OWNER_VEHICLE_MESH: Dictionary = {
	VehicleModels.Body.HATCHBACK: "vehicles/sport_rally_hatch_rallyblue_near.glb",
	VehicleModels.Body.SEDAN: "vehicles/sport_gt_coupe_crimson_near.glb",
	VehicleModels.Body.SUV: "vehicles/sport_wedge_hyper_papaya_near.glb",
	VehicleModels.Body.ESTATE: "vehicles/sport_longtail_le_ruby_near.glb",
	VehicleModels.Body.PICKUP: "vehicles/sport_muscle_coupe_plum_near.glb",
	VehicleModels.Body.TAXI: "vehicles/Taxi.glb",
	VehicleModels.Body.BUS: "vehicles/Bus.glb",
	## Group 10: bikes and scooters. x7: vans, lorries and machines.
	VehicleModels.Body.SCOOTER: "vehicles/scooter_kick_electric_coral_near.glb",
	VehicleModels.Body.VAN: "vehicles/x7_cargo_panel_van_white_near.glb",
	VehicleModels.Body.TRUCK: "vehicles/x7_box_freight_lorry_amber_near.glb",
	VehicleModels.Body.TANKER: "vehicles/x7_liquid_tanker_truck_silver_near.glb",
}


static func _owner_vehicle_mesh(body: VehicleModels.Body) -> ArrayMesh:
	var rel: String = OWNER_VEHICLE_MESH.get(body, "")
	if rel.is_empty():
		return null
	return OwnerModels.vehicle_mesh(rel, 0.0, PI)


## PlaneMesh UV.y grows toward +Z; the beam shader wants it to grow away from the bumper (-Z).
func _flip_v(plane: PlaneMesh) -> ArrayMesh:
	var arrays: Array = plane.get_mesh_arrays()
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	for i: int in range(uvs.size()):
		uvs[i].y = 1.0 - uvs[i].y
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
