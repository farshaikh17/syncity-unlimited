class_name ServicesSystem
extends RefCounted
## Service coverage (police, fire, health, education: a circle round each building) and parks (§10).

const DEFAULT_PATH: String = "res://data/services.json"

const INSTANT_SERVICES: int = 8

var width: int
var height: int
var defs: Dictionary = {}
var service_buildings: Dictionary = {} # int sid -> Dictionary
var tile_to_service: PackedInt32Array = PackedInt32Array()
var _next_sid: int = 1
var _stamp_id: int = 0
var _seen_bid_stamp: PackedInt32Array = PackedInt32Array()
var dirty: bool = true
var _last_road_count: int = -1
var _last_bld_count: int = -1
var _last_lot_count: int = -1
var _last_srv_count: int = -1
## Deaths that could not be handled during the last month.
var burial_shortage: bool = false
var _slice_active: bool = false
var _slice_sids: Array[int] = []
var _slice_idx: int = 0
var _slice_per_tick: int = 12
var _st_police: GridLayer
var _st_fire: GridLayer
var _st_health: GridLayer
var _st_education: GridLayer
var _st_park: GridLayer
var _st_park_tiles: Array[Vector2i] = []
## When true, service coverage follows real road distance and traffic congestion rather than a Euclidean circle.
var follow_roads: bool = false
## When true, road traffic congestion delays response and reduces effective reach.
var traffic_penalty: bool = true
## How many tiles off the road service access reaches for roadside buildings.
var offroad_spread: int = 3


func _init(p_width: int = 256, p_height: int = 256, path: String = DEFAULT_PATH) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	var total: int = width * height
	tile_to_service.resize(total)
	tile_to_service.fill(-1)
	_st_police = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	_st_fire = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	_st_health = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	_st_education = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	_st_park = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	_load_defs(path)


func _load_defs(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open services data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		defs = ModLoader.changed("services", parsed) as Dictionary


func has_def(def_id: String) -> bool:
	return defs.has(def_id)


func get_def(def_id: String) -> Dictionary:
	return defs.get(def_id, {}) as Dictionary


func place_service(tile: Vector2i, def_id: String, world: SimWorld) -> int:
	if not defs.has(def_id):
		return -1
	var def: Dictionary = get_def(def_id)
	var cost: int = int(def.get("cost", 0))
	if world.funds < cost:
		return -1
	var sz_arr: Array = def.get("size", [1, 1]) as Array
	var sz: Vector2i = Vector2i(int(sz_arr[0]), int(sz_arr[1]))
	if tile.x < 0 or tile.y < 0 or tile.x + sz.x > width or tile.y + sz.y > height:
		return -1

	for y: int in range(tile.y, tile.y + sz.y):
		for x: int in range(tile.x, tile.x + sz.x):
			if world.terrain.is_water_tile(x, y) or world.road_graph.has_road(Vector2i(x, y)):
				return -1
			if world.tile_to_building[y * width + x] >= 0 or world.utilities.tile_to_utility[y * width + x] >= 0 or tile_to_service[y * width + x] >= 0:
				return -1

	var sid: int = _next_sid
	_next_sid += 1
	service_buildings[sid] = {
		"id": sid,
		"def_id": def_id,
		"name": str(def.get("name", def_id)),
		"category": str(def.get("category", "")),
		"origin": tile,
		"size": sz,
		"radius_tiles": int(def.get("radius_tiles", 20)),
		"capacity": int(def.get("capacity", 1000)),
		"upkeep": int(def.get("upkeep", 50)),
	}
	for y: int in range(tile.y, tile.y + sz.y):
		for x: int in range(tile.x, tile.x + sz.x):
			tile_to_service[y * width + x] = sid
			if int(world.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				world.zone_layer.set_value(x, y, float(Zones.Type.NONE))
	if def.has("stages"):
		# A mega project is only a site until its stages are paid for and built.
		var site: Dictionary = service_buildings[sid] as Dictionary
		site["stage"] = 0
		site["months_left"] = 0
		site["unfinished"] = true
		site["upkeep"] = 0
	dirty = true
	return cost


func remove_rect(rect: Rect2i) -> bool:
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, width, height))
	if not clipped.has_area():
		return false
	var changed: bool = false
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			var sid: int = tile_to_service[y * width + x]
			if sid >= 0:
				# Pulling down an extension leaves the building itself standing.
				if not Extensions.remove_at(service_buildings[sid] as Dictionary, Vector2i(x, y), tile_to_service, width):
					_erase_service(sid)
				changed = true
	if changed:
		dirty = true
	return changed


func active_landfills() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for site: Dictionary in service_buildings.values():
		if str(site["def_id"]) == "landfill" and not site.has("broken") and not site.has("unfinished"):
			result.append(site)
	return result


func landfill_fraction(site: Dictionary) -> float:
	var capacity: float = float(get_def("landfill").get("fill_capacity", 0.0))
	return clampf(float(site.get("landfill_fill", 0.0)) / maxf(1.0, capacity), 0.0, 1.0)


func landfill_clearance_cost(rect: Rect2i) -> int:
	var fee: int = int(get_def("landfill").get("full_clearance_cost", 0))
	var total: int = 0
	for site: Dictionary in service_buildings.values():
		if str(site["def_id"]) == "landfill" and rect.intersects(Rect2i(site["origin"], site["size"])) and landfill_fraction(site) >= 1.0:
			total += fee
	return total


func collect_deaths(deaths: int, population: int) -> void:
	burial_shortage = false
	if population < 1000:
		return
	var remaining: int = maxi(0, deaths - int(sum_bonus("cremation_per_month")))
	for site: Dictionary in service_buildings.values():
		if str(site["def_id"]) != "cemetery" or site.has("broken") or site.has("unfinished"):
			continue
		var limit: int = int(get_def("cemetery").get("burial_capacity", 0))
		var used: int = int(site.get("buried", 0))
		var take: int = mini(remaining, maxi(0, limit - used))
		site["buried"] = used + take
		remaining -= take
		if remaining == 0:
			break
	burial_shortage = remaining > 0


func total_upkeep() -> int:
	return upkeep_for("")


## Upkeep of one department; landmarks are paid from the parks budget. Empty means everything.
func upkeep_for(category: String) -> int:
	var total: int = 0
	for s_v: Variant in service_buildings.values():
		var cat: String = str((s_v as Dictionary)["category"])
		if category.is_empty() or cat == category or (category == "park" and cat == "landmark"):
			total += int((s_v as Dictionary).get("upkeep", 0))
	return total


## Sums a number from the definitions of everything that is built, such as "garbage" or "demand_c".
func sum_bonus(field: String) -> float:
	var total: float = 0.0
	for s_v: Variant in service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if s.has("broken") or s.has("unfinished"):
			continue
		total += float(get_def(str(s["def_id"])).get(field, 0.0)) + Extensions.extra(s, field)
	return total


## School, college and hospital places in the whole city at the current funding.
func count_places(budget: BudgetSystem) -> Dictionary:
	return {
		"high_places": roundi(sum_bonus("high_places") * budget.get_funding("education")),
		"college_places": roundi(sum_bonus("college_places") * budget.get_funding("education")),
		"hospital_places": roundi(sum_bonus("hospital_places") * budget.get_funding("health")),
	}


func count_built(def_id: String) -> int:
	var n: int = 0
	for s_v: Variant in service_buildings.values():
		n += 1 if str((s_v as Dictionary)["def_id"]) == def_id else 0
	return n


func get_next_id() -> int:
	return _next_sid


func set_next_id(val: int) -> void:
	_next_sid = val


func needs_recompute(world: SimWorld) -> bool:
	return dirty \
			or _last_road_count != world.road_graph.road_tiles.size() \
			or _last_bld_count != world.buildings.size() \
			or _last_lot_count != world.lot_subdivider.lots.size() \
			or _last_srv_count != service_buildings.size()


func is_recomputing() -> bool:
	return _slice_active


func begin_recompute_if_dirty(world: SimWorld) -> bool:
	if _slice_active:
		return false
	if not needs_recompute(world):
		return false
	dirty = false
	_last_road_count = world.road_graph.road_tiles.size()
	_last_bld_count = world.buildings.size()
	_last_lot_count = world.lot_subdivider.lots.size()
	_last_srv_count = service_buildings.size()
	_st_police.fill(0.0)
	_st_fire.fill(0.0)
	_st_health.fill(0.0)
	_st_education.fill(0.0)
	_st_park.fill(0.0)
	_st_park_tiles.clear()
	_slice_sids.clear()
	for sid_v: Variant in service_buildings.keys():
		_slice_sids.append(int(sid_v))
	_slice_sids.sort()
	_slice_idx = 0
	_slice_per_tick = maxi(4, ceili(float(_slice_sids.size()) / 12.0))
	_slice_active = true
	if _slice_sids.is_empty():
		_finish_staged_recompute(world)
	return true


func step_recompute(world: SimWorld, parts: int = 1) -> bool:
	if not _slice_active:
		return false
	var park_bonus: float = float((world.tuning.get("land_value", {}) as Dictionary).get("park_bonus", 30.0))
	var end_i: int = mini(_slice_idx + ceili(float(_slice_per_tick) / float(parts)), _slice_sids.size())
	while _slice_idx < end_i:
		var sid: int = _slice_sids[_slice_idx]
		_slice_idx += 1
		if not service_buildings.has(sid):
			continue
		var s: Dictionary = service_buildings[sid] as Dictionary
		var cat: String = str(s["category"])
		if _affects_land_value(s, cat):
			_apply_park_to(s, _st_park, _st_park_tiles, park_bonus)
		else:
			var layer: GridLayer = _staging_layer_for_category(cat)
			if layer != null:
				_apply_road_service(s, world, layer)
	if _slice_idx >= _slice_sids.size():
		_finish_staged_recompute(world)
		return true
	return false


func _finish_staged_recompute(world: SimWorld) -> void:
	_slice_active = false
	_slice_sids.clear()
	var old_p: GridLayer = world.coverage_police_layer
	var old_f: GridLayer = world.coverage_fire_layer
	var old_h: GridLayer = world.coverage_health_layer
	var old_e: GridLayer = world.coverage_education_layer
	var old_pk: GridLayer = world.park_layer
	world.coverage_police_layer = _st_police
	world.coverage_fire_layer = _st_fire
	world.coverage_health_layer = _st_health
	world.coverage_education_layer = _st_education
	world.park_layer = _st_park
	_st_police = old_p
	_st_fire = old_f
	_st_health = old_h
	_st_education = old_e
	_st_park = old_pk
	world.park_tiles = _st_park_tiles.duplicate()
	world.services_changed.emit()


func recompute_if_dirty(world: SimWorld) -> bool:
	if not needs_recompute(world):
		return false
	recompute(world)
	return true


## A new service only adds to what is there, so nothing else has to be worked out again.
func add_coverage_of(sid: int, world: SimWorld) -> void:
	if _slice_active or not service_buildings.has(sid):
		return
	var s: Dictionary = service_buildings[sid] as Dictionary
	var cat: String = str(s["category"])
	if _affects_land_value(s, cat):
		_apply_park_to(s, world.park_layer, world.park_tiles, float((world.tuning.get("land_value", {}) as Dictionary).get("park_bonus", 30.0)))
	else:
		_apply_road_service(s, world, _layer_for_category(world, cat))


## After the player builds: a small city is worked out at once, a big one over the next days so that building never stutters.
func refresh_soon(world: SimWorld) -> void:
	if service_buildings.size() <= INSTANT_SERVICES:
		recompute(world)
	else:
		dirty = true
		_slice_active = false


func recompute(world: SimWorld) -> void:
	_slice_active = false
	_slice_sids.clear()
	dirty = false
	_last_road_count = world.road_graph.road_tiles.size()
	_last_bld_count = world.buildings.size()
	_last_lot_count = world.lot_subdivider.lots.size()
	_last_srv_count = service_buildings.size()
	world.coverage_police_layer.fill(0.0)
	world.coverage_fire_layer.fill(0.0)
	world.coverage_health_layer.fill(0.0)
	world.coverage_education_layer.fill(0.0)
	world.park_layer.fill(0.0)
	world.park_tiles.clear()

	if service_buildings.is_empty():
		return

	var park_bonus: float = float((world.tuning.get("land_value", {}) as Dictionary).get("park_bonus", 30.0))
	for s_v: Variant in service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var cat: String = str(s["category"])
		if _affects_land_value(s, cat):
			_apply_park_to(s, world.park_layer, world.park_tiles, park_bonus)
		else:
			var layer: GridLayer = _layer_for_category(world, cat)
			if layer != null:
				_apply_road_service(s, world, layer)


## Some facilities affect nearby land value even though they use another budget department.
func _affects_land_value(service: Dictionary, category: String) -> bool:
	return category == "park" or category == "landmark" or category == "garbage" \
		or get_def(str(service["def_id"])).has("bad_bonus")


func _apply_park_to(s: Dictionary, park_layer: GridLayer, park_tiles_out: Array[Vector2i], park_bonus: float) -> void:
	if s.has("unfinished"):
		return # a building site is no sight yet
	if get_def(str(s["def_id"])).has("parking_spaces"):
		return # a car park is nobody's park
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	var def: Dictionary = get_def(str(s["def_id"]))
	var r: int = int(s["radius_tiles"])
	var is_bad: bool = def.has("bad_bonus")
	if is_bad:
		r = int(def.get("bad_radius", 6))
		park_bonus = float(def["bad_bonus"])
	else:
		park_bonus = float(def.get("bonus", park_bonus)) + Extensions.extra(s, "bonus")
		for py: int in range(0, sz.y, 3):
			for px: int in range(0, sz.x, 3):
				park_tiles_out.append(origin + Vector2i(px, py))
	origin += (sz - Vector2i.ONE) / 2
	var out: PackedFloat32Array = park_layer.raw_floats()
	for dy: int in range(-r, r + 1):
		var ny: int = origin.y + dy
		if ny < 0 or ny >= height:
			continue
		for dx: int in range(-r, r + 1):
			var nx: int = origin.x + dx
			if nx < 0 or nx >= width:
				continue
			var d: float = sqrt(float(dx * dx + dy * dy))
			if d <= float(r):
				var val: float = park_bonus * (1.0 - d / float(r + 1))
				var idx: int = ny * width + nx
				if is_bad:
					out[idx] += val
				else:
					out[idx] = maxf(out[idx], val)


## How far a station, school or hospital reaches, in tiles. Money makes the circle bigger or smaller.
static func reach(radius_tiles: int, level: float) -> int:
	return maxi(1, roundi(float(radius_tiles) * (0.5 + 0.5 * level)))


## Whether service coverage should follow real road distance and traffic.
func uses_road_coverage(world: SimWorld = null) -> bool:
	if follow_roads:
		return true
	if world != null and world.options != null:
		return bool(world.options.get("service_road_coverage", false))
	return false


## Turns road-following coverage on or off. Recomputes services if a world is passed.
func set_follow_roads(enabled: bool, world: SimWorld = null) -> void:
	follow_roads = enabled
	dirty = true
	if world != null:
		recompute(world)


## Finds all road tiles directly adjacent to the perimeter of a building footprint.
func get_road_access_tiles(world: SimWorld, origin: Vector2i, sz: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var rg: RoadGraph = world.road_graph
	for y: int in range(maxi(0, origin.y - 1), mini(height, origin.y + sz.y + 1)):
		for x: int in range(maxi(0, origin.x - 1), mini(width, origin.x + sz.x + 1)):
			if x >= origin.x and x < origin.x + sz.x and y >= origin.y and y < origin.y + sz.y:
				continue
			var t: Vector2i = Vector2i(x, y)
			if rg.has_road(t):
				out.append(t)
	return out


## Applies service coverage: either Euclidean circle or real road network with traffic.
func _apply_road_service(s: Dictionary, world: SimWorld, out_layer: GridLayer) -> void:
	if uses_road_coverage(world):
		_apply_road_network_service(s, world, out_layer)
	else:
		_apply_circle_service(s, world, out_layer)


## Legacy/default coverage: a circle, as in SimCity 4.
func _apply_circle_service(s: Dictionary, world: SimWorld, out_layer: GridLayer) -> void:
	if s.has("broken") or s.has("unfinished"):
		return # hit by a disaster, waiting for the repair crew
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	if not _beside_road(world, origin, sz):
		return
	var level: float = world.budget.get_funding(str(s["category"]))
	var radius: int = reach(int(s["radius_tiles"]), level)
	var cap: int = maxi(1, roundi(float(int(s["capacity"])) * level))
	var far: Vector2i = origin + sz - Vector2i.ONE
	var x0: int = maxi(0, origin.x - radius)
	var x1: int = mini(width - 1, far.x + radius)
	var y0: int = maxi(0, origin.y - radius)
	var y1: int = mini(height - 1, far.y + radius)

	# Everyone living inside the circle shares the places there are.
	_stamp_id += 1
	var stamp: int = _stamp_id
	var tile_to_bld: PackedInt32Array = world.tile_to_building
	var blds: Dictionary = world.buildings
	var need_bids: int = world.get_next_building_id() + 1
	if _seen_bid_stamp.size() < need_bids:
		_seen_bid_stamp.resize(maxi(need_bids, _seen_bid_stamp.size() * 2 + 256))
	var r2: int = radius * radius
	var served_pop: int = 0
	for y: int in range(y0, y1 + 1):
		var dy: int = maxi(0, maxi(origin.y - y, y - far.y))
		var row: int = y * width
		for x: int in range(x0, x1 + 1):
			var dx: int = maxi(0, maxi(origin.x - x, x - far.x))
			if dx * dx + dy * dy > r2:
				continue
			var bid: int = tile_to_bld[row + x]
			if bid >= 0 and _seen_bid_stamp[bid] != stamp and blds.has(bid):
				_seen_bid_stamp[bid] = stamp
				var b: Dictionary = blds[bid] as Dictionary
				if not bool(b.get("abandoned", false)):
					served_pop += int(b.get("residents", 0))

	var cap_scale: float = minf(1.0, float(cap) / float(served_pop)) if served_pop > cap else 1.0
	var cov_scale: float = 255.0 * cap_scale
	var fade: float = cov_scale / float(radius + 1)
	var out: PackedFloat32Array = out_layer.raw_floats()
	for y: int in range(y0, y1 + 1):
		var dy: int = maxi(0, maxi(origin.y - y, y - far.y))
		var row: int = y * width
		for x: int in range(x0, x1 + 1):
			var dx: int = maxi(0, maxi(origin.x - x, x - far.x))
			var d2: int = dx * dx + dy * dy
			if d2 > r2:
				continue
			var cov: float = cov_scale - fade * sqrt(float(d2))
			if cov > out[row + x]:
				out[row + x] = cov


## Service coverage follows connected roads and traffic delays: vehicles travel along
## roads, speed limits change reach, and traffic jams slow response down.
func _apply_road_network_service(s: Dictionary, world: SimWorld, out_layer: GridLayer) -> void:
	if s.has("broken") or s.has("unfinished"):
		return
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	var access: Array[Vector2i] = get_road_access_tiles(world, origin, sz)
	if access.is_empty():
		return

	var level: float = world.budget.get_funding(str(s["category"]))
	var radius: int = reach(int(s["radius_tiles"]), level)
	var cap: int = maxi(1, roundi(float(int(s["capacity"])) * level))
	var rg: RoadGraph = world.road_graph

	# Priority queue to propagate along connected road tiles
	var open: MinHeap = MinHeap.new()
	var road_dist: Dictionary = {} # Vector2i -> float accumulated travel distance

	for t: Vector2i in access:
		road_dist[t] = 0.0
		open.push(0.0, t)

	var traf_layer: GridLayer = world.traffic_layer
	var traf_floats: PackedFloat32Array = traf_layer.raw_floats() if traf_layer != null else PackedFloat32Array()
	var traf_system: TrafficSystem = world.traffic
	var edge_vols: Dictionary = traf_system.edge_volumes if traf_system != null else {}
	var has_traf_layer: bool = traf_floats.size() == width * height

	while not open.is_empty():
		var d: float = open.peek_key()
		var u: Vector2i = open.pop() as Vector2i
		if d > float(road_dist.get(u, INF)):
			continue
		if d >= float(radius):
			continue

		for dir: Vector2i in RoadGraph.DIRS:
			var v: Vector2i = u + dir
			if v.x < 0 or v.y < 0 or v.x >= width or v.y >= height:
				continue
			if not rg.has_road(v):
				continue
			if not rg.connects(u, v):
				continue

			# Speed factor of the road (40 kph is base street)
			var r_type: String = rg.get_road_type(v)
			var r_def: Dictionary = rg.get_road_def(r_type)
			var speed: float = maxf(10.0, float(r_def.get("speed_kph", 40.0)))
			var speed_factor: float = 40.0 / speed

			# Traffic congestion penalty
			var congestion: float = 0.0
			if traffic_penalty:
				var eid: int = rg.get_edge_for_tile(v)
				if eid >= 0 and edge_vols.has(eid) and eid < rg.edges.size():
					var edge: Dictionary = rg.edges[eid]
					var cap_edge: float = maxf(1.0, float(edge.get("capacity", 400.0)) * rg.capacity_mult)
					congestion = float(edge_vols[eid]) / cap_edge
				elif has_traf_layer:
					congestion = traf_floats[v.y * width + v.x] / 255.0
				if has_traf_layer and congestion == 0.0:
					congestion = traf_floats[v.y * width + v.x] / 255.0

			var traffic_factor: float = 1.0
			if congestion > 0.0:
				traffic_factor = 1.0 + 2.0 * congestion + (pow(congestion, 3.0) if congestion > 1.0 else 0.0)

			var step_cost: float = maxf(0.2, 1.0 * speed_factor * traffic_factor)
			var nd: float = d + step_cost
			if nd < float(road_dist.get(v, INF)):
				road_dist[v] = nd
				if nd < float(radius):
					open.push(nd, v)

	# Off-road spread: each reached road tile extends coverage to frontage/roadside lots
	var tile_min_dist: Dictionary = {} # Vector2i -> float total distance
	var spread_r: int = offroad_spread

	for rt: Vector2i in road_dist.keys():
		var rd: float = float(road_dist[rt])
		for dy: int in range(-spread_r, spread_r + 1):
			var ny: int = rt.y + dy
			if ny < 0 or ny >= height:
				continue
			for dx: int in range(-spread_r, spread_r + 1):
				var nx: int = rt.x + dx
				if nx < 0 or nx >= width:
					continue
				var off_d: float = sqrt(float(dx * dx + dy * dy))
				var total_d: float = rd + off_d
				if total_d <= float(radius):
					var pt: Vector2i = Vector2i(nx, ny)
					if not tile_min_dist.has(pt) or total_d < float(tile_min_dist[pt]):
						tile_min_dist[pt] = total_d

	# Count served population among reached tiles
	_stamp_id += 1
	var stamp: int = _stamp_id
	var tile_to_bld: PackedInt32Array = world.tile_to_building
	var blds: Dictionary = world.buildings
	var need_bids: int = world.get_next_building_id() + 1
	if _seen_bid_stamp.size() < need_bids:
		_seen_bid_stamp.resize(maxi(need_bids, _seen_bid_stamp.size() * 2 + 256))

	var served_pop: int = 0
	for pt: Vector2i in tile_min_dist.keys():
		var bid: int = tile_to_bld[pt.y * width + pt.x]
		if bid >= 0 and _seen_bid_stamp[bid] != stamp and blds.has(bid):
			_seen_bid_stamp[bid] = stamp
			var b: Dictionary = blds[bid] as Dictionary
			if not bool(b.get("abandoned", false)):
				served_pop += int(b.get("residents", 0))

	var cap_scale: float = minf(1.0, float(cap) / float(served_pop)) if served_pop > cap else 1.0
	var cov_scale: float = 255.0 * cap_scale
	var fade: float = cov_scale / float(radius + 1)
	var out: PackedFloat32Array = out_layer.raw_floats()

	for pt: Vector2i in tile_min_dist.keys():
		var d: float = float(tile_min_dist[pt])
		var cov: float = maxf(0.0, cov_scale - fade * d)
		var idx: int = pt.y * width + pt.x
		if cov > out[idx]:
			out[idx] = cov


## Public helper to calculate road network coverage for a specific service facility.
func compute_road_service(s: Dictionary, world: SimWorld, out_layer: GridLayer) -> void:
	_apply_road_network_service(s, world, out_layer)


## Forces a complete recomputation of all service coverages using the road network.
func recompute_road_coverage(world: SimWorld) -> void:
	var prev: bool = follow_roads
	follow_roads = true
	recompute(world)
	follow_roads = prev


func _resolve_service(service_ref: Variant) -> Dictionary:
	if service_ref is Dictionary:
		return service_ref as Dictionary
	if service_ref is int:
		return service_buildings.get(int(service_ref), {}) as Dictionary
	if service_ref is Vector2i:
		var tile: Vector2i = service_ref as Vector2i
		if tile.x >= 0 and tile.y >= 0 and tile.x < width and tile.y < height:
			var sid: int = tile_to_service[tile.y * width + tile.x]
			if sid >= 0:
				return service_buildings.get(sid, {}) as Dictionary
	return {}


## Road distance in tiles between a service building and a target tile. Returns INF if unreachable.
func get_road_distance(service_ref: Variant, target_tile: Vector2i, world: SimWorld) -> float:
	var s: Dictionary = _resolve_service(service_ref)
	if s.is_empty():
		return INF
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	var access: Array[Vector2i] = get_road_access_tiles(world, origin, sz)
	if access.is_empty():
		return INF
	var target_road: Vector2i = world.road_graph.nearest_road_tile(target_tile)
	if target_road.x < 0:
		return INF

	var best_dist: float = INF
	for start_road: Vector2i in access:
		var path_res: Dictionary = world.road_graph.find_shortest_path(start_road, target_road)
		if bool(path_res.get("reachable", false)):
			var tiles: Array = path_res.get("tiles", []) as Array
			var d: float = float(maxi(0, tiles.size() - 1))
			var off_d: float = sqrt(float((target_tile.x - target_road.x) * (target_tile.x - target_road.x) + (target_tile.y - target_road.y) * (target_tile.y - target_road.y)))
			var total: float = d + off_d
			if total < best_dist:
				best_dist = total
	return best_dist


## Travel time in minutes from a service building to a target tile, factoring in traffic. Returns INF if unreachable.
func get_service_travel_minutes(service_ref: Variant, target_tile: Vector2i, world: SimWorld) -> float:
	var s: Dictionary = _resolve_service(service_ref)
	if s.is_empty():
		return INF
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	var access: Array[Vector2i] = get_road_access_tiles(world, origin, sz)
	if access.is_empty():
		return INF
	var target_road: Vector2i = world.road_graph.nearest_road_tile(target_tile)
	if target_road.x < 0:
		return INF

	var best_min: float = INF
	var vols: Dictionary = world.traffic.edge_volumes if world.traffic != null else {}
	for start_road: Vector2i in access:
		var path_res: Dictionary = world.road_graph.find_shortest_path(start_road, target_road, vols)
		if bool(path_res.get("reachable", false)):
			var mins: float = float(path_res.get("minutes", INF))
			if mins < best_min:
				best_min = mins
	return best_min


## Whether a target tile can be reached by road from the given service building.
func is_road_connected(service_ref: Variant, target_tile: Vector2i, world: SimWorld) -> bool:
	return get_road_distance(service_ref, target_tile, world) < INF


## Returns the current coverage value for the given category at the specified tile.
func get_road_coverage_at(tile: Vector2i, category: String, world: SimWorld) -> float:
	var layer: GridLayer = _layer_for_category(world, category)
	if layer == null or tile.x < 0 or tile.y < 0 or tile.x >= width or tile.y >= height:
		return 0.0
	return layer.get_value(tile.x, tile.y)


func _beside_road(world: SimWorld, origin: Vector2i, sz: Vector2i) -> bool:
	var road_b: PackedByteArray = world.road_graph.tile_layer.raw_bytes()
	for y: int in range(maxi(0, origin.y - 1), mini(height, origin.y + sz.y + 1)):
		for x: int in range(maxi(0, origin.x - 1), mini(width, origin.x + sz.x + 1)):
			if road_b[y * width + x] != 0:
				return true
	return false


func _staging_layer_for_category(cat: String) -> GridLayer:
	match cat:
		"police":
			return _st_police
		"fire":
			return _st_fire
		"health":
			return _st_health
		"education":
			return _st_education
		_:
			return null


func _layer_for_category(world: SimWorld, cat: String) -> GridLayer:
	match cat:
		"police":
			return world.coverage_police_layer
		"fire":
			return world.coverage_fire_layer
		"health":
			return world.coverage_health_layer
		"education":
			return world.coverage_education_layer
		_:
			return null


func _erase_service(sid: int) -> void:
	if not service_buildings.has(sid):
		return
	var s: Dictionary = service_buildings[sid] as Dictionary
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	for y: int in range(origin.y, origin.y + sz.y):
		for x: int in range(origin.x, origin.x + sz.x):
			if tile_to_service[y * width + x] == sid:
				tile_to_service[y * width + x] = -1
	Extensions.release_tiles(s, tile_to_service, width)
	service_buildings.erase(sid)
