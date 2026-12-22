class_name CarSampler
extends Node3D
## Drives 1 visual vehicle per N trips along TrafficSystem paths: left-hand lanes, curved corners, slowing at junctions, night lights.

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
]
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

var _shadows: bool = true
var sim_world: SimWorld
var _mmis: Dictionary = {} # Body -> MultiMeshInstance3D
var _pool_mmi: MultiMeshInstance3D
var _material: ShaderMaterial
var _pool_material: ShaderMaterial
var _routes: Array[Dictionary] = [] # {"pts", "dirs", "cum", "speed", "key"}
var _car_route: PackedInt32Array = PackedInt32Array()
var _car_seg: PackedInt32Array = PackedInt32Array()
var _car_dist: PackedFloat32Array = PackedFloat32Array()
var _car_speed: PackedFloat32Array = PackedFloat32Array()
var _car_body: PackedInt32Array = PackedInt32Array()
var _car_paint: PackedColorArray = PackedColorArray()
var _max_cars: int = 2500
var day_night: DayNightController
var camera_rig: CameraRig
var _detail: int = 0
var _busy: float = 1.0
var _route_cache: Dictionary = {} # route key -> route
var _waiting_paths: Array = []
var _rebuild_waiting: bool = false


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	_routes.clear()
	_resize_cars(0)
	_route_cache.clear()
	_waiting_paths.clear()
	sim_world.traffic_updated.connect(_queue_rebuild)
	sim_world.road_tiles_changed.connect(func(_tiles: Array[Vector2i]) -> void: _route_cache.clear())
	rebuild_from_traffic()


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
	var t_cfg: Dictionary = sim_world.tuning.get("traffic", {}) as Dictionary
	var per_car: int = maxi(1, int(t_cfg.get("cars_per_trips", 20)))
	var remainder: int = 0
	var total: int = 0
	for entry: Dictionary in sim_world.traffic.trip_paths:
		var tiles: Array[Vector2i] = entry["tiles"] as Array[Vector2i]
		var trips: int = int(entry["trips"])
		if tiles.size() < 2 or trips <= 0:
			continue
		remainder += trips
		var num_cars: int = mini(remainder / per_car, _max_cars - total)
		remainder = remainder % per_car
		if num_cars <= 0:
			continue
		var key: int = hash(tiles)
		var is_truck: bool = bool(entry.get("truck", false))
		var route: Dictionary = _route_for(tiles, key)
		var length: float = _route_length(route)
		_routes.append(route)
		var kept: PackedFloat32Array = old_places.get(key, PackedFloat32Array()) as PackedFloat32Array
		var spacing: float = maxf(MIN_GAP_M, length / float(num_cars))
		for k: int in range(num_cars):
			var d: float = kept[k] if k < kept.size() else fposmod(float(k) * spacing + float(posmod(key, 97)) * 1.7, length)
			_append_car(_routes.size() - 1, d, key + k * 7919, VehicleModels.Body.TRUCK if is_truck else -1)
		total += num_cars
	if _route_cache.size() > _routes.size() * 3 + 200:
		_route_cache.clear()
	_allocate_multimeshes()
	step_animation(0.0)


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
	return {"tiles": tiles, "body": _car_body[i], "key": int(route["key"]), "seed": int(route["key"]) + i}


func get_car_position(i: int) -> Vector3:
	var route: Dictionary = _routes[_car_route[i]]
	return _sample_route(route, _car_dist[i])


func _process(delta: float) -> void:
	if _rebuild_waiting:
		_prepare_waiting_routes()
	if not _car_route.is_empty():
		step_animation(delta)


## Slow computers skip the small shadows under cars.
func set_shadows(on: bool) -> void:
	_shadows = on
	for mmi_v: Variant in _mmis.values():
		(mmi_v as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func step_animation(delta: float) -> void:
	if day_night != null:
		_busy = TrafficClock.share(day_night.time_of_day)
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

	for i: int in range(_car_route.size()):
		var route: Dictionary = _routes[_car_route[i]]
		var cum: PackedFloat32Array = route["cum"]
		var speeds: PackedFloat32Array = route["speed"]
		var last: int = cum.size() - 2
		if last < 0:
			continue
		var seg: int = mini(_car_seg[i], last)
		var d: float = _car_dist[i] + _car_speed[i] * speeds[seg] * delta
		if d >= cum[last + 1]:
			d = fmod(d, maxf(0.01, cum[last + 1]))
			seg = 0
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
		# Rush hours: only the share of cars that matter for this hour are out; the rest shrink away.
		var rank: float = float(posmod(i * 37 + 11, 100)) / 100.0
		if _busy <= rank:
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
		(_mmis[body_v] as MultiMeshInstance3D).multimesh.mesh = VehicleModels.get_mesh(int(body_v) as VehicleModels.Body, _detail)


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


## Lane-offset polyline through a tile path. Traffic keeps left, matching the painted stop lines.
func _tiles_to_lane_points(tiles: Array[Vector2i], key: int) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	var ts: float = sim_world.terrain.tile_size
	var outer: bool = posmod(key / 7, 2) == 0
	var n: int = tiles.size()
	for i: int in range(n):
		var centre: Vector2 = (Vector2(tiles[i]) + Vector2(0.5, 0.5)) * ts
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
			pts.append(_on_road(leave))
			continue
		var ctrl: Vector2 = centre + left_in * off + left_out * off
		for s: int in range(1, CORNER_STEPS + 1):
			var f: float = float(s) / float(CORNER_STEPS)
			pts.append(_on_road(enter.lerp(ctrl, f).lerp(ctrl.lerp(leave, f), f)))
	return pts


func _lane_offset(tile: Vector2i, ts: float, outer: bool) -> float:
	if sim_world.road_graph.has_road(tile) and sim_world.road_graph.get_road_type(tile) == "avenue":
		return ts * (0.30 if outer else 0.145)
	return ts * 0.165


func _on_road(p: Vector2) -> Vector3:
	var t: TerrainMap = sim_world.terrain
	var tx: int = clampi(floori(p.x / t.tile_size), 0, t.width - 1)
	var ty: int = clampi(floori(p.y / t.tile_size), 0, t.height - 1)
	var tile: Vector2i = Vector2i(tx, ty)
	var raised: float = sim_world.road_graph.raised_y(tile, t)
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
	return {"pts": pts, "dirs": dirs, "cum": cum, "speed": speed, "key": key}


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
	_car_seg.append(0)
	_car_dist.append(clampf(dist, 0.0, _route_length(_routes[route_idx]) - 0.001))
	# One speed per route: cars following each other never drive through one another.
	_car_speed.append(9.0 + float(posmod(int(_routes[route_idx]["key"]), 30)) * 0.1)
	_car_body.append(body if body >= 0 else BODY_MIX[posmod(hash(car_seed), BODY_MIX.size())])
	_car_paint.append(Color.WHITE)


func _resize_cars(n: int) -> void:
	_car_route.resize(n)
	_car_seg.resize(n)
	_car_dist.resize(n)
	_car_speed.resize(n)
	_car_body.resize(n)
	_car_paint.resize(n)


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
		mm.mesh = VehicleModels.get_mesh(body as VehicleModels.Body, _detail)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "Vehicles_%s" % str(VehicleModels.Body.keys()[body]).to_lower()
		mmi.multimesh = mm
		mmi.material_override = _material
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
