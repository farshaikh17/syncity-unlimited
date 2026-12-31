class_name TrafficSystem
extends RefCounted
## Weekly/monthly worker-to-job commute assignment, BPR congestion, traffic layer, and trip paths (§8).

var edge_volumes: Dictionary = {} # int edge_id -> float trips
var trip_paths: Array[Dictionary] = [] # {"tiles": Array[Vector2i], "trips": int}
var total_workers: int = 0
var unemployed_workers: int = 0
var dirty: bool = true
var counted: int = 0 # how many times traffic has been counted since the city was opened; not saved
var _slice_active: bool = false
var is_next: bool = false # traffic had to wait for the services, so it goes first next time
var _slice_keys: Array[int] = []
var _st_homes: Array[int] = [] # homes with people, only while a month's traffic is being prepared
var _prep_stage: int = 0 # 0 when nothing is being prepared; always 0 between days
var _slice_idx: int = 0
var _slice_per_tick: int = 24
var _st_job_slots: Dictionary = {}
var _st_staff: Array[Dictionary] = [] # public buildings asking for workers: {"sid", "tile"}
var _st_staff_slots: Dictionary = {} # their road tile -> every job opening there, before the matching
var _st_edge_to_jobs: Dictionary = {}
var _st_node_has_jobs: Dictionary = {}
var _st_edge_groups: Dictionary = {}
var _st_edge_volumes: Dictionary = {}
var _st_node_volumes: Dictionary = {}
## Cars through each junction, from the last finished traffic step.
var node_volumes: Dictionary = {}
var _st_trip_paths: Array[Dictionary] = []
var _banned_edges: Dictionary = {} # edge id -> huge volume, so trucks route around it
var _st_freight: Array[Dictionary] = [] # deliveries still to route: {"src": tile, "dst": tile, "trucks": float}
var _st_truck_trips: float = 0.0
var truck_trips: float = 0.0 # truck trips a day over the whole city, for the traffic panel
var _st_truck_late: float = 0.0
var freight_late: float = 0.0 # 0 = deliveries on time, 1 = every truck stuck in a jam twice the road's size
var _st_total_workers: int = 0
var _st_unemp_workers: int = 0
var _st_bld_updates: Array[Dictionary] = []
var _timed: bool = false # as saved by older versions: the journeys to work of this month have been timed
var _ending: int = 0 # how many of the shares that add up the month are done
var _effort: int = 0 # junctions looked at for the work set aside
var _owed_to: int = 0 # units of work set aside up to here, see do_owed()
var _st_found: Dictionary = {} # home -> workers with a job
var _st_spent: Dictionary = {} # home -> minutes of all of them together
var _slice_shares: Array[int] = [] # which share of its street each unit of work is, beside _slice_keys
var _st_trips: Array[Dictionary] = [] # commutes placed so far, timed again once every car is on the road
var _st_max_min: float = 60.0
var _world: SimWorld
var _cost: PackedFloat64Array = PackedFloat64Array() # minutes along each road as it is now, or -1 when not worked out since cars were added; not saved
var _seen_roads: Array[Dictionary] = [] # the roads as they were numbered when the counts were made; not saved
const CALLS_PER_STATION: int = 2
const MAX_CALLS: int = 16
const CALL_SAMPLES: int = 32 # homes looked at for one station
const MIN_ERRAND_ROUTES: int = 3
const MAX_ERRAND_ROUTES: int = 16
const HOMES_PER_ERRAND_ROUTE: int = 25 # more homes, more routes, so one street never carries the shopping of the whole city
const MAX_ROUTES_PER_DAY: int = 8
## The workers of one street set off in up to this many shares. Each share sees the cars already on the roads, so when the
## shortest way fills up the next share takes another.
const MAX_EFFORT: int = 900 # junctions a share may look at, about 8 ms. A big city takes some more days instead of longer ones
const EFFORT_PER_STREET: int = 40 # sending the workers on their way costs time too, however near the jobs are
const DAYS_TO_WORK_OUT: int = 7 # a new road should show in the traffic within weeks, not months
const MAX_SHARES: int = 5
const WORKERS_PER_SHARE: int = 40
var _car_share: float = 1.0
var _transit_on: bool = false


func is_stepping() -> bool:
	return _slice_active


func begin_step_if_dirty(world: SimWorld) -> bool:
	if _slice_active or not dirty:
		return false
	dirty = false
	is_next = false
	_clear_jobs(world)
	_find_jobs(world, 0, world.buildings.size() / 2)
	_prep_stage = 1
	return true


## A city saved half way through a month's traffic by an older version lacks what the rest of the work needs: start that month again.
func after_load() -> void:
	if _slice_active and _slice_shares.size() != _slice_keys.size():
		_slice_active = false
		_prep_stage = 0
		dirty = true
	elif _slice_active and _timed:
		_ending = 2
	_timed = false


## Cars through each junction are not saved. They follow from the roads, so the list of worst junctions is right straight after loading.
func recount_junctions(rg: RoadGraph) -> void:
	_seen_roads = rg.edges.duplicate() as Array[Dictionary]
	node_volumes.clear()
	for eid_v: Variant in edge_volumes:
		if int(eid_v) < rg.edges.size():
			var edge: Dictionary = rg.edges[int(eid_v)]
			for node_v: Variant in [edge["from"], edge["to"]]:
				node_volumes[node_v] = float(node_volumes.get(node_v, 0.0)) + float(edge_volumes[eid_v]) * 0.5


## Building or bulldozing gives roads new numbers. Moves every count to the road it belongs to, also those of a month half worked out.
func follow_roads(rg: RoadGraph) -> void:
	var before: Array[Dictionary] = _seen_roads
	_seen_roads = rg.edges.duplicate() as Array[Dictionary]
	if before.is_empty():
		return
	var moved: Dictionary = {} # old number -> the numbers of the roads that stand there now
	var kept: Dictionary = {}
	var gone: Dictionary = {} # step from one tile to the next -> old number
	for old: int in range(before.size()):
		var id: int = int(before[old]["id"])
		if id < rg.edges.size() and is_same(rg.edges[id], before[old]):
			moved[old] = [id]
			kept[id] = true
			continue
		moved[old] = []
		var tiles: Array[Vector2i] = before[old]["tiles"] as Array[Vector2i]
		for i: int in range(tiles.size() - 1):
			gone[_step_key(tiles[i], tiles[i + 1])] = old
	for id: int in range(rg.edges.size()):
		if kept.has(id):
			continue
		var tiles: Array[Vector2i] = rg.edges[id]["tiles"] as Array[Vector2i]
		for i: int in range(tiles.size() - 1):
			var old: int = int(gone.get(_step_key(tiles[i], tiles[i + 1]), -1))
			if old >= 0 and not (moved[old] as Array).has(id):
				(moved[old] as Array).append(id)
	edge_volumes = _moved_volumes(edge_volumes, moved)
	if not _slice_active and _prep_stage == 0:
		return
	_st_edge_volumes = _moved_volumes(_st_edge_volumes, moved)
	for trip: Dictionary in _st_trips:
		var roads: Array = []
		for old_v: Variant in (trip["roads"] as Array):
			roads.append_array(moved.get(int(old_v), []) as Array)
		trip["roads"] = roads
	_st_edge_to_jobs.clear()
	_st_node_has_jobs.clear()
	for rt_v: Variant in _st_job_slots:
		_open_jobs_at(rg, rt_v as Vector2i)
	_find_banned(rg)


static func _step_key(a: Vector2i, b: Vector2i) -> Vector4i:
	return Vector4i(a.x, a.y, b.x, b.y) if a < b else Vector4i(b.x, b.y, a.x, a.y)


static func _moved_volumes(volumes: Dictionary, moved: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for old_v: Variant in volumes:
		for id: int in (moved.get(int(old_v), []) as Array):
			out[id] = maxf(float(out.get(id, 0.0)), float(volumes[old_v]))
	return out


## Notes that a road tile has open jobs, by its junction or its stretch of road.
func _open_jobs_at(rg: RoadGraph, rt: Vector2i) -> void:
	if rg.nodes.has(rt):
		_st_node_has_jobs[rt] = true
		return
	var eid: int = rg.get_edge_for_tile(rt)
	if eid < 0:
		return
	if not _st_edge_to_jobs.has(eid):
		_st_edge_to_jobs[eid] = []
	var tiles: Array = _st_edge_to_jobs[eid] as Array
	if not tiles.has(rt):
		tiles.append(rt)


func _find_banned(rg: RoadGraph) -> void:
	_banned_edges.clear()
	if rg.extras.no_trucks.is_empty():
		return
	for eid: int in range(rg.edges.size()):
		var tiles: Array[Vector2i] = rg.edges[eid]["tiles"] as Array[Vector2i]
		if rg.extras.no_trucks.has(tiles[tiles.size() / 2]):
			_banned_edges[eid] = 1.0e6


func is_preparing() -> bool:
	return _prep_stage > 0


## Getting a month's traffic ready is spread over the four parts of one day. This does the next part.
func prepare_next(world: SimWorld) -> void:
	match _prep_stage:
		1:
			_find_jobs(world, world.buildings.size() / 2, world.buildings.size())
			_find_landmark_jobs(world)
			_prep_stage = 2
		2:
			_prepare_deliveries(world)
			_prepare_errands(world)
			_prep_stage = 3
		3:
			_prepare_commuters(world)
			_prep_stage = 0
			if _units() == 0:
				_finish_step_state(world)
			else:
				_slice_active = true


## Sets aside one share of a day's traffic work, `parts` shares to a day. The routes themselves are worked out by do_owed(), a few in each
## picture, and always before anything else happens in the city. Returns true when the whole month's traffic is done.
func step_chunk(world: SimWorld, parts: int = 1, part: int = 0) -> bool:
	if not _slice_active:
		return false
	_world = world # a loaded city comes back without it
	do_owed()
	if _slice_idx >= _units():
		# Work done beside that of other systems comes in smaller shares, so adding up takes every other one.
		return _next_ending(world) if parts <= SimWorld.DAY_PARTS or part % 2 == 0 else false
	var end_i: int = mini(_slice_idx + ceili(float(_slice_per_tick) / float(parts)), _units())
	# Each delivery or errand is a whole route search, so only a few are done in one go.
	var max_routes: int = MAX_ROUTES_PER_DAY / parts + (1 if part < MAX_ROUTES_PER_DAY % parts else 0)
	_effort = 0
	_owed_to = mini(end_i, maxi(_slice_idx, _slice_keys.size()) + max_routes)
	return false


## Works out the routes set aside, all of them or until `usec` have gone by. The order is always the same, so the outcome is too.
func do_owed(usec: int = -1) -> void:
	if not _slice_active or _slice_idx >= _owed_to:
		return
	var began: int = Time.get_ticks_usec()
	_forget_costs(_world.road_graph)
	while _slice_idx < _owed_to:
		_process_unit(_slice_idx, _world.road_graph)
		_slice_idx += 1
		if _effort >= MAX_EFFORT:
			_owed_to = _slice_idx
		if usec >= 0 and Time.get_ticks_usec() - began >= usec:
			return


## Adding it all up takes four shares of its own, so no single one is long. Returns true after the last.
func _next_ending(world: SimWorld) -> bool:
	_ending += 1
	match _ending:
		1:
			_time_commutes(world)
		2:
			_time_homes()
		3:
			_st_trip_paths = _joined(_st_trip_paths)
		_:
			_finish_step_state(world)
			return true
	return false


func step_if_dirty(world: SimWorld) -> bool:
	if not dirty:
		return false
	step(world)
	return true


func step(world: SimWorld) -> void:
	_slice_active = false
	_ending = 0
	dirty = false
	_prepare_step_state(world)
	_forget_costs(world.road_graph)
	for i: int in range(_units()):
		_process_unit(i, world.road_graph)
	while not _next_ending(world):
		pass


## The searches of one go ask for the same roads over and over. Nothing but the cars they add themselves can change the answer in between.
func _forget_costs(rg: RoadGraph) -> void:
	_cost.resize(rg.edges.size())
	_cost.fill(-1.0)


func _minutes_now(eid: int, rg: RoadGraph) -> float:
	var known: float = _cost[eid]
	if known < 0.0:
		known = rg.get_edge_minutes(eid, float(_st_edge_volumes.get(eid, 0.0)))
		_cost[eid] = known
	return known


## Puts cars on a road and on the junctions at its ends, which slows every road that meets there.
func _add_cars(eid: int, cars: float, rg: RoadGraph) -> void:
	if _cost.size() != rg.edges.size():
		_forget_costs(rg)
	_st_edge_volumes[eid] = float(_st_edge_volumes.get(eid, 0.0)) + cars
	var ed: Dictionary = rg.edges[eid]
	for node_v: Variant in [ed["from"], ed["to"]]:
		_st_node_volumes[node_v] = float(_st_node_volumes.get(node_v, 0.0)) + cars * 0.5
		for near_v: Variant in (rg.adjacency[node_v] as Array):
			_cost[int(near_v)] = -1.0


## Commuter groups first, then deliveries.
func _units() -> int:
	return _slice_keys.size() + _st_freight.size()


func _process_unit(i: int, rg: RoadGraph) -> void:
	if i < _slice_keys.size():
		_process_group(_slice_keys[i], _slice_shares[i], rg)
	else:
		_process_delivery(_st_freight[i - _slice_keys.size()], rg)


## Trucks from a factory to a shop or out of the city, along the cheapest road. They add to the load and show as trucks on the map.
func _process_delivery(job: Dictionary, rg: RoadGraph) -> void:
	var is_freight: bool = str(job.get("kind", "freight")) == "freight"
	var loads: Dictionary = _st_edge_volumes
	if is_freight and not _banned_edges.is_empty():
		loads = _st_edge_volumes.duplicate()
		loads.merge(_banned_edges, true)
	var res: Dictionary = rg.find_shortest_path(job["src"] as Vector2i, job["dst"] as Vector2i, loads)
	if not bool(res.get("reachable", false)):
		return
	if is_freight and not _banned_edges.is_empty():
		# Trucks go round roads where they are banned; if the only way is through one, the delivery does not happen.
		for eid_v: Variant in (res["edge_ids"] as Array):
			if _banned_edges.has(int(eid_v)):
				return
	var trucks: float = float(job["trucks"])
	var weight: float = float((_world.tuning.get("traffic", {}) as Dictionary).get("truck_weight", 2.5)) if is_freight else 1.0
	if not is_freight and _transit_on and str(job["kind"]) != "service":
		# Shoppers and pupils take the bus too. A child has no car, so someone has to drive there and back.
		var extra: float = float(_world.transit.cfg.get("pupil_car_minutes", 6.0)) if str(job["kind"]) == "school" else 0.0
		var ride: Dictionary = _world.transit.consider(_world, job["src"] as Vector2i, job["dst"] as Vector2i, float(res["minutes"]) + extra)
		if not ride.is_empty():
			_world.transit.record_journey(ride["rides"] as Array, trucks * float(ride["share"]) * 2.0)
			trucks *= 1.0 - float(ride["share"])
	var load_units: float = trucks * weight
	for eid_v: Variant in (res["edge_ids"] as Array):
		var eid: int = int(eid_v)
		_add_cars(eid, load_units, rg)
	if is_freight:
		_st_truck_trips += trucks
		var worst: float = 0.0
		for eid_v: Variant in (res["edge_ids"] as Array):
			var cap: float = float((rg.edges[int(eid_v)] as Dictionary).get("capacity", 0.0)) * rg.capacity_mult
			if cap > 0.0:
				worst = maxf(worst, float(edge_volumes.get(int(eid_v), 0.0)) / cap)
		_st_truck_late += trucks * clampf(worst - 1.0, 0.0, 1.0)
	var tiles: Array[Vector2i] = []
	tiles.assign(res["tiles"] as Array)
	if tiles.size() >= 2 and roundi(load_units) > 0:
		var entry: Dictionary = {"tiles": tiles, "trips": roundi(load_units)}
		if is_freight:
			entry["truck"] = true
		else:
			entry["errand"] = true
		_st_trip_paths.append(entry)


func _prepare_step_state(world: SimWorld) -> void:
	_clear_jobs(world)
	_find_jobs(world, 0, world.buildings.size())
	_find_landmark_jobs(world)
	_prepare_deliveries(world)
	_prepare_errands(world)
	_prepare_commuters(world)


## Clears last month's work.
func _clear_jobs(world: SimWorld) -> void:
	_st_homes.clear()
	_st_edge_volumes.clear()
	_st_node_volumes.clear()
	world.road_graph.node_volumes = _st_node_volumes
	_st_trip_paths.clear()
	_st_freight.clear()
	_banned_edges.clear()
	_st_truck_trips = 0.0
	_st_truck_late = 0.0
	_st_job_slots.clear()
	_st_staff.clear()
	_st_staff_slots.clear()
	_st_edge_to_jobs.clear()
	_st_node_has_jobs.clear()
	_st_edge_groups.clear()
	_st_bld_updates.clear()
	_st_trips.clear()
	_timed = false
	_ending = 0
	_owed_to = 0
	_slice_keys.clear()
	_slice_shares.clear()
	_slice_idx = 0
	_st_total_workers = 0
	_st_unemp_workers = 0
	_world = world
	# Rules can lower the share of trips made by car, or widen the roads.
	_car_share = minf(1.0, world.policies.factor("traffic"))
	world.road_graph.capacity_mult = clampf(world.policies.factor("traffic_capacity"), 0.5, 1.5)
	world.road_graph.set_lights_mult(world.policies.factor("junction_capacity"))
	_transit_on = world.transit.has_lines()
	_st_max_min = float((world.tuning.get("traffic", {}) as Dictionary).get("max_commute_minutes", 60.0))


## Finds the open jobs and the homes among a share of the buildings.
func _find_jobs(world: SimWorld, first: int, last: int) -> void:
	if world.road_graph.road_tiles.is_empty() or world.buildings.is_empty():
		return

	var ids: Array = world.buildings.keys()
	for i: int in range(first, last):
		var bid: int = int(ids[i])
		var b: Dictionary = world.buildings[bid] as Dictionary
		if bool(b.get("abandoned", false)):
			continue
		if int(b["zone_cat"]) == Zones.Category.RESIDENTIAL:
			_st_homes.append(bid)
		else:
			var jobs: int = int(b.get("jobs", 0))
			if jobs <= 0:
				continue
			var rt: Vector2i = building_road_tile(b, world)
			if rt.x < 0:
				continue
			_st_job_slots[rt] = int(_st_job_slots.get(rt, 0)) + jobs
			_open_jobs_at(world.road_graph, rt)


## Special buildings employ people too: their jobs are open at the nearest road.
func _find_landmark_jobs(world: SimWorld) -> void:
	if world.road_graph.road_tiles.is_empty() or world.buildings.is_empty():
		return
	for s_v: Variant in world.services.service_buildings.values():
		var sb: Dictionary = s_v as Dictionary
		var extra: int = roundi(float(world.services.get_def(str(sb["def_id"])).get("landmark_jobs", 0.0)) + Extensions.extra(sb, "landmark_jobs"))
		if sb.has("unfinished"):
			extra = 0
		if extra <= 0:
			continue
		var srt: Vector2i = road_beside(world, sb["origin"] as Vector2i, sb["size"] as Vector2i)
		if srt.x < 0:
			continue
		_st_job_slots[srt] = int(_st_job_slots.get(srt, 0)) + extra
		_open_jobs_at(world.road_graph, srt)

	_find_staff_jobs(world)
	_st_homes.sort()


## Public building and utility staff are ordinary job openings on the road beside their building, so the same
## commute search fills them and their drive is real traffic.
func _find_staff_jobs(world: SimWorld) -> void:
	_find_staff_in(world, world.services.service_buildings, false)
	_find_staff_in(world, world.utilities.utility_buildings, true)
	for post: Dictionary in _st_staff:
		_st_staff_slots[post["tile"]] = int(_st_job_slots[post["tile"]])


func _find_staff_in(world: SimWorld, buildings: Dictionary, utility: bool) -> void:
	for sid_v: Variant in buildings.keys():
		var sb: Dictionary = buildings[sid_v] as Dictionary
		var needed: int = ServicesSystem.staff_needed(sb, world.demand_model.pop_total)
		if needed <= 0:
			continue
		var srt: Vector2i = road_beside(world, sb["origin"] as Vector2i, sb["size"] as Vector2i)
		if srt.x < 0:
			continue
		_st_job_slots[srt] = int(_st_job_slots.get(srt, 0)) + needed
		_open_jobs_at(world.road_graph, srt)
		_st_staff.append({"sid": int(sid_v), "tile": srt, "utility": utility})


## Jobs that share a road tile fill alike. Rounded to tenths, so coverage is only worked out again for a real change.
func _finish_staff(world: SimWorld) -> void:
	var shares: Dictionary = {}
	var utility_shares: Dictionary = {}
	for post: Dictionary in _st_staff:
		var total: int = int(_st_staff_slots[post["tile"]])
		var open: int = int(_st_job_slots.get(post["tile"], 0))
		(utility_shares if bool(post["utility"]) else shares)[int(post["sid"])] = snappedf(1.0 - float(open) / float(maxi(1, total)), 0.1)
	world.services.set_staffing(shares)
	if ServicesSystem.apply_staffing(world.utilities.utility_buildings, utility_shares):
		world.utilities.dirty = true
	_st_staff.clear()
	_st_staff_slots.clear()


## A road tile touching a building of several tiles, or (-1, -1) when none does.
func road_beside(world: SimWorld, origin: Vector2i, size: Vector2i) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	for x: int in range(origin.x - 1, origin.x + size.x + 1):
		for y: int in range(origin.y - 1, origin.y + size.y + 1):
			var t: Vector2i = Vector2i(x, y)
			if world.road_graph.has_road(t) and (best.x < 0 or (t - origin).length_squared() < (best - origin).length_squared()):
				best = t
	return best


func _prepare_deliveries(world: SimWorld) -> void:
	if world.road_graph.road_tiles.is_empty() or world.buildings.is_empty():
		return
	_find_banned(world.road_graph)
	_st_freight.append_array(Freight.plan(world))


func _prepare_errands(world: SimWorld) -> void:
	if world.road_graph.road_tiles.is_empty() or world.buildings.is_empty():
		return
	var t_cfg: Dictionary = world.tuning.get("traffic", {}) as Dictionary
	_plan_errands(world, float(t_cfg.get("shop_trips_per_person", 0.3)), float(t_cfg.get("school_trips_per_person", 0.15)))
	_st_freight.append_array(Travellers.trips(world))
	_st_freight.append_array(_service_calls(world))


## Police cars, engines and ambulances drive out to homes in their reach and back: a few trips per station, added to the
## traffic like deliveries, with a limit for the whole city. With many stations they take turns by the month.
func _service_calls(world: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var homes: Array[int] = []
	for bid_v: Variant in world.buildings.keys():
		var b: Dictionary = world.buildings[bid_v] as Dictionary
		if int(b["zone_cat"]) == Zones.Category.RESIDENTIAL and int(b.get("residents", 0)) > 0 and not bool(b.get("abandoned", false)):
			homes.append(int(bid_v))
	if homes.is_empty():
		return out
	homes.sort()
	var stations: Array[Dictionary] = []
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if ResponseTimes.KINDS.has(str(s["category"])) and int(s.get("capacity", 0)) > 0 and not s.has("broken") and not s.has("unfinished"):
			stations.append(s)
	if stations.is_empty():
		return out
	var first: int = (world.tick_count / 30) % stations.size()
	var stride: int = maxi(1, homes.size() / CALL_SAMPLES)
	for k: int in range(stations.size()):
		if out.size() >= MAX_CALLS:
			break
		var s: Dictionary = stations[(first + k) % stations.size()]
		var origin: Vector2i = s["origin"] as Vector2i
		var door: Vector2i = road_beside(world, origin, s["size"] as Vector2i)
		if door.x < 0:
			continue
		var found: int = 0
		for j: int in range(CALL_SAMPLES):
			var home: Dictionary = world.buildings[homes[(k * 7 + j * stride) % homes.size()]] as Dictionary
			if Vector2((home["origin"] as Vector2i) - origin).length() > float(s["radius_tiles"]):
				continue
			var there: Vector2i = building_road_tile(home, world)
			if there.x < 0:
				continue
			out.append({"src": door, "dst": there, "trucks": float(2 + Extensions.level_of(s)), "kind": "service"})
			found += 1
			if found >= CALLS_PER_STATION or out.size() >= MAX_CALLS:
				break
	return out


## Groups the workers of all homes by street, one search for work per group.
func _prepare_commuters(world: SimWorld) -> void:
	if world.road_graph.road_tiles.is_empty() or world.buildings.is_empty():
		return
	var rg: RoadGraph = world.road_graph
	for bid: int in _st_homes:
		var b: Dictionary = world.buildings.get(bid, {}) as Dictionary
		if b.is_empty() or bool(b.get("abandoned", false)):
			continue
		var workers: int = world.aging.workers_at(b, world.tuning)
		if workers <= 0:
			_st_bld_updates.append({"bid": bid, "unemp": 0.0, "mins": 0.0})
			continue
		_st_total_workers += workers
		var start_rt: Vector2i = building_road_tile(b, world)
		if start_rt.x < 0 or _st_job_slots.is_empty():
			_st_bld_updates.append({"bid": bid, "unemp": 1.0, "mins": INF})
			_st_unemp_workers += workers
			continue
		var g_key: int = rg.get_edge_for_tile(start_rt)
		if g_key < 0:
			g_key = -2 - int(rg.nodes.get(start_rt, 0))
		if not _st_edge_groups.has(g_key):
			_st_edge_groups[g_key] = []
			_slice_keys.append(g_key)
		(_st_edge_groups[g_key] as Array).append({"bid": bid, "workers": workers, "start_rt": start_rt})

	# Every street sends its first share before any street sends its second.
	var streets: Array[int] = _slice_keys.duplicate()
	streets.sort()
	_slice_keys.clear()
	for share: int in range(MAX_SHARES):
		for key: int in streets:
			if share < _shares_of(_st_edge_groups[key] as Array):
				_slice_keys.append(key)
				_slice_shares.append(share)
	_slice_per_tick = maxi(8, ceili(float(_units()) / float(DAYS_TO_WORK_OUT)))


func _shares_of(group: Array) -> int:
	var workers: int = 0
	for item_v: Variant in group:
		workers += int((item_v as Dictionary)["workers"])
	return clampi(ceili(float(workers) / float(WORKERS_PER_SHARE)), 1, MAX_SHARES)


## Shopping and school: homes send trips to a shop and to a school nearby. Like deliveries, a few routes stand for groups of homes
## so the work stays small; the commute matching is left as it is.
func _plan_errands(world: SimWorld, shop_rate: float, school_rate: float) -> void:
	var homes: Array[int] = []
	var shops: Array[int] = []
	var ids: Array = world.buildings.keys()
	ids.sort()
	for bid_v: Variant in ids:
		var b: Dictionary = world.buildings[int(bid_v)] as Dictionary
		if bool(b.get("abandoned", false)):
			continue
		var cat: int = int(b["zone_cat"])
		if cat == Zones.Category.RESIDENTIAL and int(b.get("residents", 0)) > 0:
			homes.append(int(bid_v))
		elif cat == Zones.Category.COMMERCIAL and int(b.get("jobs", 0)) > 0:
			shops.append(int(bid_v))
	if homes.is_empty():
		return
	var schools: Array[Vector2i] = []
	for sid_v: Variant in world.services.service_buildings.keys():
		var s: Dictionary = world.services.service_buildings[sid_v] as Dictionary
		if str(world.services.get_def(str(s["def_id"])).get("category", "")) == "education":
			var srt: Vector2i = world.road_graph.nearest_road_tile(s["origin"] as Vector2i)
			if srt.x >= 0:
				schools.append(srt)
	var stride: int = maxi(1, ceili(float(homes.size()) / float(clampi(homes.size() / HOMES_PER_ERRAND_ROUTE, MIN_ERRAND_ROUTES, MAX_ERRAND_ROUTES))))
	for k: int in range(0, homes.size(), stride):
		var home: Dictionary = world.buildings[homes[k]] as Dictionary
		var src: Vector2i = building_road_tile(home, world)
		if src.x < 0:
			continue
		var group: float = 0.0
		for g: int in range(k, mini(k + stride, homes.size())):
			group += float((world.buildings[homes[g]] as Dictionary).get("residents", 0))
		if not shops.is_empty() and shop_rate > 0.0:
			var best: Vector2i = Vector2i(-1, -1)
			var best_d: int = 1 << 30
			for j: int in range(mini(6, shops.size())):
				var dst: Vector2i = building_road_tile(world.buildings[shops[(k * 3 + j) % shops.size()]] as Dictionary, world)
				if dst.x >= 0 and absi(dst.x - src.x) + absi(dst.y - src.y) < best_d:
					best_d = absi(dst.x - src.x) + absi(dst.y - src.y)
					best = dst
			if best.x >= 0:
				_st_freight.append({"src": src, "dst": best, "trucks": group * shop_rate, "kind": "shop"})
		if not schools.is_empty() and school_rate > 0.0:
			var near: Vector2i = schools[0]
			for sc: Vector2i in schools:
				if absi(sc.x - src.x) + absi(sc.y - src.y) < absi(near.x - src.x) + absi(near.y - src.y):
					near = sc
			_st_freight.append({"src": src, "dst": near, "trucks": group * school_rate, "kind": "school"})


func _process_group(g_key: int, share: int, rg: RoadGraph) -> void:
	var group: Array = _st_edge_groups[g_key] as Array
	var shares: int = _shares_of(group)
	var group_workers: int = 0
	for item_v: Variant in group:
		group_workers += _in_share(int((item_v as Dictionary)["workers"]), share, shares)
	if group_workers <= 0:
		return
	var rep_rt: Vector2i = (group[0] as Dictionary)["start_rt"] as Vector2i
	var search_res: Dictionary = _find_open_jobs_ranked(rep_rt, group_workers, _st_job_slots, _st_edge_to_jobs, _st_node_has_jobs, rg, _st_max_min)
	var candidates: Array[Dictionary] = search_res["candidates"] as Array[Dictionary]
	var prev_node: Dictionary = search_res["prev_node"] as Dictionary
	var prev_edge: Dictionary = search_res["prev_edge"] as Dictionary
	_effort += prev_node.size() + EFFORT_PER_STREET
	var cand_idx: int = 0

	# Who works where: everyone from this street who goes to the same place shares one route.
	var used: Array[Dictionary] = []
	var unassigned: Dictionary = {}
	for item_v: Variant in group:
		var item: Dictionary = item_v as Dictionary
		var remaining: int = _in_share(int(item["workers"]), share, shares)

		while remaining > 0 and cand_idx < candidates.size():
			var match_res: Dictionary = candidates[cand_idx]
			var job_rt: Vector2i = match_res["job_tile"] as Vector2i
			var avail: int = int(_st_job_slots.get(job_rt, 0))
			if avail <= 0:
				cand_idx += 1
				continue
			var take: int = mini(remaining, avail)
			if used.is_empty() or used[used.size() - 1]["match"] != match_res:
				used.append({"match": match_res, "homes": {}, "workers": 0})
			var trip: Dictionary = used[used.size() - 1]
			var homes: Dictionary = trip["homes"] as Dictionary
			homes[int(item["bid"])] = int(homes.get(int(item["bid"]), 0)) + take
			trip["workers"] = int(trip["workers"]) + take
			var left: int = avail - take
			if left <= 0:
				_st_job_slots.erase(job_rt)
				_st_node_has_jobs.erase(job_rt)
				var jeid: int = int(match_res["job_eid"])
				if jeid >= 0 and _st_edge_to_jobs.has(jeid):
					var jarr: Array = _st_edge_to_jobs[jeid] as Array
					jarr.erase(job_rt)
					if jarr.is_empty():
						_st_edge_to_jobs.erase(jeid)
				cand_idx += 1
			else:
				_st_job_slots[job_rt] = left
			remaining -= take

		_st_unemp_workers += remaining
		if remaining > 0 and _transit_on:
			unassigned[int(item["bid"])] = remaining

	for trip: Dictionary in used:
		_drive_to_work(trip["match"] as Dictionary, trip["homes"] as Dictionary, int(trip["workers"]), rep_rt, prev_node, prev_edge, rg)
	if not unassigned.is_empty():
		_match_transit_jobs(rep_rt, unassigned, rg)


## Workers who cannot reach an open job by road can still work if every leg of
## a transit journey is reachable and has enough places. Do this search only
## for unassigned workers near a station; the road-only search stays unchanged.
func _match_transit_jobs(home_rt: Vector2i, unassigned: Dictionary, rg: RoadGraph) -> void:
	var transit: TransitSystem = _world.transit
	if transit.nearby(_world, home_rt).is_empty():
		return
	var candidates: Array[Dictionary] = []
	for job_rt: Vector2i in _st_job_slots:
		var ride: Dictionary = transit.consider(_world, home_rt, job_rt, INF)
		if ride.is_empty() or float(ride["minutes"]) > _st_max_min or transit.commuter_capacity(_world, ride["rides"] as Array) <= 0:
			continue
		candidates.append({"tile": job_rt, "ride": ride})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["ride"]["minutes"]) < float(b["ride"]["minutes"]))
	for candidate: Dictionary in candidates:
		if unassigned.is_empty():
			break
		var rt: Vector2i = candidate["tile"] as Vector2i
		var ride: Dictionary = candidate["ride"] as Dictionary
		var available: int = int(_st_job_slots.get(rt, 0))
		var places: int = mini(available, transit.commuter_capacity(_world, ride["rides"] as Array))
		if places <= 0:
			continue
		var homes: Dictionary = {}
		var workers: int = 0
		for bid: int in unassigned.keys():
			var take: int = mini(int(unassigned[bid]), places - workers)
			if take <= 0:
				break
			homes[bid] = take
			workers += take
			var still: int = int(unassigned[bid]) - take
			if still == 0:
				unassigned.erase(bid)
			else:
				unassigned[bid] = still
		if workers <= 0:
			continue
		_st_unemp_workers -= workers
		var left: int = available - workers
		if left == 0:
			_st_job_slots.erase(rt)
			_st_node_has_jobs.erase(rt)
			var eid: int = rg.get_edge_for_tile(rt)
			if _st_edge_to_jobs.has(eid):
				var jobs: Array = _st_edge_to_jobs[eid] as Array
				jobs.erase(rt)
				if jobs.is_empty():
					_st_edge_to_jobs.erase(eid)
		else:
			_st_job_slots[rt] = left
		transit.record_journey(ride["rides"] as Array, float(workers) * transit.trips_per_commuter_day())
		_st_trips.append({"homes": homes, "minutes": transit.travel_minutes(ride), "roads": [], "then": 0.0})


## Puts the workers of one street with the same workplace on the roads, or on public transport.
func _drive_to_work(match_res: Dictionary, homes: Dictionary, workers: int, rep_rt: Vector2i, prev_node: Dictionary, prev_edge: Dictionary, rg: RoadGraph) -> void:
	var job_rt: Vector2i = match_res["job_tile"] as Vector2i
	var car_trips: float = float(workers) * _car_share
	var transit_share: float = 0.0
	var transit_minutes: float = 0.0
	if _transit_on:
		var ride: Dictionary = _world.transit.consider(_world, rep_rt, job_rt, float(match_res["minutes"]))
		if not ride.is_empty():
			var riding: float = minf(float(workers) * float(ride["share"]), float(_world.transit.commuter_capacity(_world, ride["rides"] as Array)))
			car_trips = (float(workers) - riding) * _car_share
			if riding > 0.0:
				transit_share = riding / float(workers)
				transit_minutes = _world.transit.travel_minutes(ride)
				_world.transit.record_journey(ride["rides"] as Array, riding * _world.transit.trips_per_commuter_day())
	car_trips *= 1.0 - WalkPaths.share(_world, rep_rt, job_rt) # short trips along footpaths and cycle paths
	var eids: Array[int] = _materialize_edges(match_res, rep_rt, prev_node, prev_edge)
	var trip: Dictionary = {"homes": homes, "minutes": float(match_res["minutes"]), "roads": eids, "then": _road_minutes(eids, rg)}
	if transit_share > 0.0:
		trip["transit_share"] = transit_share
		trip["transit_minutes"] = transit_minutes
	_st_trips.append(trip)
	for eid: int in eids:
		_add_cars(eid, car_trips, rg)
	var tiles: Array[Vector2i] = _materialize_tiles(match_res, rep_rt, eids, rg)
	if tiles.size() >= 2 and roundi(car_trips) > 0:
		_st_trip_paths.append({"tiles": tiles, "trips": roundi(car_trips)})


## How many of a home's workers set off in one share of its street.
static func _in_share(workers: int, share: int, shares: int) -> int:
	return workers * (share + 1) / shares - workers * share / shares


func _road_minutes(eids: Array[int], rg: RoadGraph) -> float:
	var total: float = 0.0
	for eid: int in eids:
		total += _minutes_now(eid, rg)
	return total


## The first cars out saw empty roads. Now that everyone is driving, each home gets the journey its workers really have.
func _time_commutes(world: SimWorld) -> void:
	var rg: RoadGraph = world.road_graph
	var minutes: Dictionary = {} # road -> minutes with all the traffic on it
	_st_found.clear()
	_st_spent.clear()
	for trip: Dictionary in _st_trips:
		var now: float = 0.0
		for eid_v: Variant in (trip["roads"] as Array):
			var eid: int = int(eid_v)
			if not minutes.has(eid):
				minutes[eid] = rg.get_edge_minutes(eid, float(_st_edge_volumes.get(eid, 0.0))) if eid < rg.edges.size() else 0.0
			now += float(minutes[eid])
		var then: float = float(trip["then"])
		var mins: float = float(trip["minutes"]) * (now / then if then > 0.0 else 1.0)
		var transit_share: float = float(trip.get("transit_share", 0.0))
		if transit_share > 0.0:
			mins = lerpf(mins, float(trip["transit_minutes"]), transit_share)
		var homes: Dictionary = trip["homes"] as Dictionary
		for bid: int in homes:
			_st_found[bid] = int(_st_found.get(bid, 0)) + int(homes[bid])
			_st_spent[bid] = float(_st_spent.get(bid, 0.0)) + float(homes[bid]) * mins
	_st_trips.clear()


func _time_homes() -> void:
	for group_v: Variant in _st_edge_groups.values():
		for item_v: Variant in (group_v as Array):
			var item: Dictionary = item_v as Dictionary
			var home: int = int(item["bid"])
			var working: int = int(_st_found.get(home, 0))
			_st_bld_updates.append({
				"bid": home,
				"unemp": 1.0 - float(working) / float(item["workers"]),
				"mins": float(_st_spent[home]) / float(working) if working > 0 else INF,
			})


func _finish_step_state(world: SimWorld) -> void:
	_slice_active = false
	_slice_keys.clear()
	_slice_shares.clear()
	_st_edge_groups.clear()
	_finish_staff(world)
	_st_job_slots.clear()
	_st_edge_to_jobs.clear()
	_st_node_has_jobs.clear()
	edge_volumes = _st_edge_volumes.duplicate()
	node_volumes = _st_node_volumes.duplicate()
	# Other searches between traffic steps see roads without junction queues, as they do after a load.
	world.road_graph.node_volumes = {}
	trip_paths = _st_trip_paths.duplicate()
	truck_trips = _st_truck_trips
	freight_late = _st_truck_late / _st_truck_trips if _st_truck_trips > 0.0 else 0.0
	_st_freight.clear()
	total_workers = _st_total_workers
	unemployed_workers = _st_unemp_workers
	for upd: Dictionary in _st_bld_updates:
		# A building can be bulldozed while the commute is still being worked out over several days.
		if not world.buildings.has(int(upd["bid"])):
			continue
		var b: Dictionary = world.buildings[int(upd["bid"])] as Dictionary
		b["unemployed_ratio"] = float(upd["unemp"])
		b["last_commute_minutes"] = float(upd["mins"])
	_st_bld_updates.clear()
	world.transit.finish_traffic_step(world)
	counted += 1
	world.services.note_jams(world)

	world.traffic_layer.fill(0.0)
	var rg: RoadGraph = world.road_graph
	var traf: PackedFloat32Array = world.traffic_layer.raw_floats()
	# One worker stands for several journeys a day: work, shopping, school and deliveries.
	var per_trip: float = float((world.tuning.get("traffic", {}) as Dictionary).get("load_per_trip", 1.0))
	for eid_v: Variant in edge_volumes.keys():
		var eid: int = int(eid_v)
		if eid < 0 or eid >= rg.edges.size():
			continue
		var vol: float = float(edge_volumes[eid]) * per_trip
		var edge: Dictionary = rg.edges[eid]
		var cap: float = maxf(1.0, float(edge.get("capacity", 400.0)) * rg.capacity_mult)
		var load_val: float = clampf(255.0 * (vol / cap), 0.0, 255.0)
		for t: Vector2i in (edge["tiles"] as Array[Vector2i]):
			var idx: int = t.y * world.width + t.x
			traf[idx] = maxf(traf[idx], load_val)


## Trips over exactly the same tiles become one entry, so the picture shows one stream of cars and not five thin ones.
static func _joined(paths: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at: Dictionary = {}
	for path: Dictionary in paths:
		var key: Array = [path["tiles"], path.get("truck", false), path.get("errand", false)]
		if at.has(key):
			var entry: Dictionary = out[int(at[key])]
			entry["trips"] = int(entry["trips"]) + int(path["trips"])
		else:
			at[key] = out.size()
			out.append(path.duplicate())
	return out


func building_road_tile(b: Dictionary, world: SimWorld) -> Vector2i:
	var lid: int = int(b.get("lot_id", -1))
	if world.lot_subdivider.lots.has(lid):
		var rt: Vector2i = world.lot_subdivider.lots[lid]["road_tile"] as Vector2i
		if world.road_graph.has_road(rt):
			return rt
	return world.road_graph.nearest_road_tile(b["origin"] as Vector2i)


func _find_open_jobs_ranked(start_rt: Vector2i, needed: int, job_slots: Dictionary, edge_to_jobs: Dictionary, node_has_jobs: Dictionary, rg: RoadGraph, max_min: float) -> Dictionary:
	if _cost.size() != rg.edges.size():
		_forget_costs(rg)
	var found: Array[Dictionary] = []
	var cap_found: int = 0
	var prev_node: Dictionary = {}
	var prev_edge: Dictionary = {}
	# A job on a road can be reached from both of its ends; its openings must only be counted once.
	var counted: Dictionary = {}

	if int(job_slots.get(start_rt, 0)) > 0:
		found.append({"job_tile": start_rt, "minutes": 0.0, "via_node": Vector2i(-1, -1), "job_eid": -1, "same_edge": true})
		cap_found += int(job_slots[start_rt])
		counted[start_rt] = true
		if cap_found >= needed:
			return {"candidates": found, "prev_node": prev_node, "prev_edge": prev_edge}

	var start_eid: int = rg.get_edge_for_tile(start_rt)
	if start_eid >= 0 and edge_to_jobs.has(start_eid):
		var edge: Dictionary = rg.edges[start_eid]
		var pts: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
		var s_idx: int = pts.find(start_rt)
		var full_m: float = _minutes_now(start_eid, rg)
		var denom: float = float(maxi(1, pts.size() - 1))
		for jt: Vector2i in (edge_to_jobs[start_eid] as Array):
			var avail: int = int(job_slots.get(jt, 0))
			if avail <= 0:
				continue
			var j_idx: int = pts.find(jt)
			var m: float = full_m * (float(absi(j_idx - s_idx)) / denom)
			var edge_flow: int = int(edge.get("flow", 0))
			if edge_flow != 0 and ((edge_flow > 0) != (j_idx >= s_idx)):
				continue
			if m <= max_min:
				found.append({"job_tile": jt, "minutes": m, "via_node": Vector2i(-1, -1), "job_eid": start_eid, "same_edge": true})
				if not counted.has(jt):
					counted[jt] = true
					cap_found += avail

	if cap_found >= needed:
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["minutes"]) < float(b["minutes"]))
		return {"candidates": found, "prev_node": prev_node, "prev_edge": prev_edge}

	var dist: Dictionary = {}
	var open: MinHeap = MinHeap.new()
	if rg.nodes.has(start_rt):
		dist[start_rt] = 0.0
		open.push(0.0, start_rt)
	elif start_eid >= 0:
		var edge: Dictionary = rg.edges[start_eid]
		var pts: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
		var idx: int = pts.find(start_rt)
		var denom: float = float(maxi(1, pts.size() - 1))
		var full_m: float = _minutes_now(start_eid, rg)
		var flow: int = int(edge.get("flow", 0))
		var anchors: Array = []
		if flow <= 0:
			anchors.append([edge["from"], full_m * (float(idx) / denom)])
		if flow >= 0:
			anchors.append([edge["to"], full_m * (float(pts.size() - 1 - idx) / denom)])
		for pair: Array in anchors:
			var np: Vector2i = rg.place_after(pair[0] as Vector2i, start_eid)
			var dm: float = float(pair[1])
			if dm <= max_min and (not dist.has(np) or dm < float(dist[np])):
				dist[np] = dm
				prev_node[np] = start_rt
				prev_edge[np] = start_eid
				open.push(dm, np)

	var some_banned: bool = rg.bans_turns()
	while not open.is_empty():
		var bd: float = open.peek_key()
		var u: Vector2i = open.pop() as Vector2i
		if bd > float(dist[u]) + 0.000001:
			continue
		if bd > max_min:
			break

		var node: Vector2i = RoadGraph.place_tile(u) if some_banned else u
		var came_by: int = int(prev_edge.get(u, -1))
		if node_has_jobs.has(node) and int(job_slots.get(node, 0)) > 0:
			found.append({"job_tile": node, "minutes": bd, "via_node": u, "job_eid": -1, "same_edge": false})
			if not counted.has(node):
				counted[node] = true
				cap_found += int(job_slots[node])
			if cap_found >= needed:
				break

		for eid_v: Variant in (rg.adjacency.get(node, []) as Array):
			var eid: int = int(eid_v)
			if eid == start_eid or eid == came_by:
				continue
			var edge: Dictionary = rg.edges[eid]
			if not rg.edge_enterable(edge, node) or (some_banned and not rg.may_turn(node, came_by, eid)):
				continue
			var full_m: float = _cost[eid]
			if full_m < 0.0:
				full_m = _minutes_now(eid, rg)
			var v: Vector2i = edge["to"] as Vector2i if (edge["from"] as Vector2i) == node else (edge["from"] as Vector2i)
			if some_banned:
				v = rg.place_after(v, eid)

			if edge_to_jobs.has(eid):
				var pts: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
				var u_at_start: bool = (pts[0] == node)
				var denom: float = float(maxi(1, pts.size() - 1))
				for jt: Vector2i in (edge_to_jobs[eid] as Array):
					var avail: int = int(job_slots.get(jt, 0))
					if avail <= 0:
						continue
					var j_idx: int = pts.find(jt)
					var steps: int = j_idx if u_at_start else (pts.size() - 1 - j_idx)
					var jm: float = bd + full_m * (float(steps) / denom)
					if jm <= max_min:
						found.append({"job_tile": jt, "minutes": jm, "via_node": u, "job_eid": eid, "same_edge": false})
						if not counted.has(jt):
							counted[jt] = true
							cap_found += avail

			if cap_found >= needed:
				break
			var nd: float = bd + full_m
			if nd <= max_min and (not dist.has(v) or nd < float(dist[v])):
				dist[v] = nd
				prev_node[v] = u
				prev_edge[v] = eid
				open.push(nd, v)

	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["minutes"]) < float(b["minutes"]))
	return {"candidates": found, "prev_node": prev_node, "prev_edge": prev_edge}


func _materialize_edges(m: Dictionary, start_rt: Vector2i, prev_node: Dictionary, prev_edge: Dictionary) -> Array[int]:
	if bool(m["same_edge"]):
		var jeid: int = int(m["job_eid"])
		var out_same: Array[int] = []
		if jeid >= 0:
			out_same.append(jeid)
		return out_same
	var via: Vector2i = m["via_node"] as Vector2i
	var res: Array[int] = _collect_edges(via, start_rt, prev_node, prev_edge)
	var jeid: int = int(m["job_eid"])
	if jeid >= 0:
		res.append(jeid)
	return res


func _materialize_tiles(m: Dictionary, start_rt: Vector2i, eids: Array[int], rg: RoadGraph) -> Array[Vector2i]:
	var jt: Vector2i = m["job_tile"] as Vector2i
	if bool(m["same_edge"]):
		var jeid: int = int(m["job_eid"])
		if jeid < 0:
			return [start_rt]
		var pts: Array[Vector2i] = rg.edges[jeid]["tiles"] as Array[Vector2i]
		return _slice_tiles(pts, pts.find(start_rt), pts.find(jt))
	return rg.trip_tiles(start_rt, jt, eids)


func _collect_edges(node: Vector2i, start_rt: Vector2i, prev_node: Dictionary, prev_edge: Dictionary) -> Array[int]:
	var res: Array[int] = []
	var cur: Vector2i = node
	while prev_node.has(cur):
		var pe: int = int(prev_edge.get(cur, -1))
		if pe >= 0:
			res.append(pe)
		var p: Vector2i = prev_node[cur] as Vector2i
		if p == start_rt and not prev_node.has(p):
			break
		cur = p
	res.reverse()
	return res


func _slice_tiles(pts: Array[Vector2i], a: int, b: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var step: int = 1 if b >= a else -1
	for i: int in range(a, b + step, step):
		out.append(pts[i])
	return out


## True while a count is being worked out over several days.
func counting() -> bool:
	return _slice_active or _prep_stage > 0


## Recalculates edge_volumes and node_volumes directly from trip_paths.
func update_volumes_from_paths(rg: RoadGraph) -> void:
	if trip_paths.is_empty():
		return
	edge_volumes.clear()
	for path_dict: Dictionary in trip_paths:
		if str(path_dict.get("status", "")) == "stranded":
			continue
		var tiles: Array = path_dict.get("tiles", []) as Array
		var trips: float = float(path_dict.get("trips", 0))
		if trips <= 0.0 or tiles.size() < 2:
			continue
		var path_eids: Dictionary = {}
		for k: int in range(tiles.size() - 1):
			var a: Vector2i = tiles[k] as Vector2i
			var b: Vector2i = tiles[k + 1] as Vector2i
			var eid: int = rg.get_edge_for_tile(a)
			if eid < 0:
				eid = rg.get_edge_for_tile(b)
			if eid < 0:
				for eid_v: Variant in (rg.adjacency.get(a, []) as Array):
					var ends: Dictionary = rg.edges[int(eid_v)]
					if (ends["tiles"] as Array).size() == 2 and ((ends["from"] as Vector2i) == b or (ends["to"] as Vector2i) == b):
						eid = int(eid_v)
						break
			if eid >= 0 and eid < rg.edges.size():
				path_eids[eid] = true
		for eid_var: Variant in path_eids.keys():
			var eid: int = int(eid_var)
			edge_volumes[eid] = float(edge_volumes.get(eid, 0.0)) + trips
	recount_junctions(rg)


## Live reroutes active traffic paths when a road is cut, updating trip paths, volumes, and auto-tuning junctions immediately.
func live_reroute_cut_roads(world: SimWorld, cut_tiles: Array[Vector2i]) -> Dictionary:
	var rg: RoadGraph = world.road_graph
	if trip_paths.is_empty():
		return {
			"unaffected": 0,
			"rerouted": 0,
			"turned_around": 0,
			"stranded": 0,
		}
	var cut_set: Dictionary = {}
	for t: Vector2i in cut_tiles:
		cut_set[t] = true
	var rerouted_count: int = 0
	var turned_around: int = 0
	var stranded_count: int = 0
	var unaffected: int = 0
	
	for i: int in range(trip_paths.size()):
		var entry: Dictionary = trip_paths[i]
		var tiles: Array = entry.get("tiles", []) as Array
		if tiles.is_empty():
			continue
		var hit_idx: int = -1
		for k: int in range(tiles.size()):
			if cut_set.has(tiles[k] as Vector2i):
				hit_idx = k
				break
		if hit_idx < 0:
			unaffected += 1
			continue
		
		var goal: Vector2i = tiles[tiles.size() - 1] as Vector2i
		var start: Vector2i = tiles[0] as Vector2i
		var resume_from: Vector2i = (tiles[hit_idx - 1] as Vector2i) if hit_idx > 0 else start
		
		if cut_set.has(resume_from):
			resume_from = Vector2i(-1, -1)
			for d: Vector2i in RoadGraph.DIRS:
				var cand: Vector2i = start + d
				if rg.has_road(cand) and not cut_set.has(cand):
					resume_from = cand
					break
		
		var detour_found: bool = false
		if resume_from != Vector2i(-1, -1) and rg.has_road(resume_from) and rg.has_road(goal) and not cut_set.has(resume_from) and not cut_set.has(goal):
			var res: Dictionary = rg.find_shortest_path(resume_from, goal)
			if bool(res.get("reachable", false)):
				var detour_tiles: Array = res.get("tiles", []) as Array
				var hits_cut: bool = false
				for dt: Variant in detour_tiles:
					if cut_set.has(dt as Vector2i):
						hits_cut = true
						break
				if not hits_cut and not detour_tiles.is_empty():
					var prefix: Array = tiles.slice(0, hit_idx) if hit_idx > 0 else []
					if not prefix.is_empty() and not detour_tiles.is_empty() and prefix[prefix.size() - 1] == detour_tiles[0]:
						prefix = prefix.slice(0, prefix.size() - 1)
					var new_path: Array[Vector2i] = []
					for pt: Variant in prefix:
						new_path.append(pt as Vector2i)
					for pt: Variant in detour_tiles:
						new_path.append(pt as Vector2i)
					entry["tiles"] = new_path
					entry["status"] = "rerouted"
					rerouted_count += 1
					detour_found = true
		
		if not detour_found:
			if resume_from != Vector2i(-1, -1) and rg.has_road(resume_from) and rg.has_road(start) and not cut_set.has(resume_from) and not cut_set.has(start):
				var uturn_res: Dictionary = rg.find_shortest_path(resume_from, start)
				if bool(uturn_res.get("reachable", false)):
					var ut_tiles: Array[Vector2i] = []
					var u_hits_cut: bool = false
					for pt: Variant in uturn_res.get("tiles", []) as Array:
						if cut_set.has(pt as Vector2i):
							u_hits_cut = true
							break
						ut_tiles.append(pt as Vector2i)
					if not u_hits_cut and not ut_tiles.is_empty():
						entry["tiles"] = ut_tiles
						entry["status"] = "u_turn"
						turned_around += 1
					else:
						entry["status"] = "stranded"
						stranded_count += 1
				else:
					entry["status"] = "stranded"
					stranded_count += 1
			else:
				entry["status"] = "stranded"
				stranded_count += 1
				
	update_volumes_from_paths(rg)
	LaneControl.auto_optimize_all(world)
	SignalTiming.auto_tune_all(world)
	
	return {
		"unaffected": unaffected,
		"rerouted": rerouted_count,
		"turned_around": turned_around,
		"stranded": stranded_count,
	}
