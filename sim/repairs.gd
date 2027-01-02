class_name RepairCrews
extends RefCounted
## What a disaster breaks besides homes: roads, power plants, water works, mines and public buildings. A broken plant stands still, a
## broken road is gone. Crews repair everything by themselves within a few weeks and the city pays for it. Numbers in tuning "disasters".

var jobs: Array[Dictionary] = [] # {"what": "road"|"utility"|"service", "tile", "id", "type", "cost", "days"}


## Breaks one plain road tile. Bridges, tunnels, one-way roads, roundabouts, bus stops and the way out of the city hold.
func break_road(world: SimWorld, tile: Vector2i, days: int) -> bool:
	var rg: RoadGraph = world.road_graph
	if not rg.has_road(tile) or tile.x <= 0 or tile.y <= 0 or tile.x >= world.width - 1 or tile.y >= world.height - 1:
		return false
	var ex: RoadExtras = rg.extras
	if rg.get_level(tile) != RoadGraph.LEVEL_GROUND or ex.one_way.has(tile) or ex.roundabout.has(tile) or ex.span.has(tile) or ex.junction.has(tile) or ex.no_trucks.has(tile) or ex.bus_lane.has(tile):
		return false
	if not world.transit.stop_at(tile).is_empty():
		return false
	var type: String = rg.get_road_type(tile)
	var cost: int = maxi(1, rg.estimate_cost([tile] as Array[Vector2i], type, world.terrain))
	rg.remove_rect(Rect2i(tile, Vector2i.ONE))
	world.traffic.live_reroute_cut_roads(world, [tile] as Array[Vector2i])
	jobs.append({"what": "road", "tile": tile, "id": -1, "type": type, "cost": cost, "days": days})
	return true


## Breaks the plant or public building on this tile. Parks have nothing to break. Returns false when nothing (new) broke.
func break_building(world: SimWorld, tile: Vector2i, days: int, share: float) -> bool:
	var i: int = tile.y * world.width + tile.x
	var uid: int = world.utilities.tile_to_utility[i]
	var sid: int = world.services.tile_to_service[i]
	var b: Dictionary = {}
	var def: Dictionary = {}
	if uid >= 0:
		b = world.utilities.utility_buildings[uid] as Dictionary
		def = world.utilities.get_def(str(b["def_id"]))
	elif sid >= 0:
		b = world.services.service_buildings[sid] as Dictionary
		def = world.services.get_def(str(b["def_id"]))
		if str(b["category"]) in ["park", "landmark"]:
			return false
	if b.is_empty() or bool(b.get("broken", false)) or b.has("unfinished"):
		return false
	b["broken"] = true
	jobs.append({"what": "utility" if uid >= 0 else "service", "tile": b["origin"], "id": uid if uid >= 0 else sid, "type": str(b["def_id"]), "cost": roundi(float(int(def.get("cost", 0))) * share), "days": days})
	return true


## One day of work. Returns the money it cost. Roads and services wait while the city has no money; plants are repaired in any case,
## because without power there would be no money ever again.
func step_day(world: SimWorld) -> int:
	if jobs.is_empty():
		return 0
	var paid: int = 0
	var roads: Dictionary = {} # type -> tiles
	var left: Array[Dictionary] = []
	for job: Dictionary in jobs:
		job["days"] = int(job["days"]) - 1
		var cost: int = int(job["cost"])
		if int(job["days"]) > 0 or (str(job["what"]) != "utility" and world.funds < cost):
			left.append(job)
			continue
		if str(job["what"]) == "road":
			var t: Vector2i = job["tile"] as Vector2i
			if not _road_fits(world, t):
				continue
			if not roads.has(job["type"]):
				roads[job["type"]] = [] as Array[Vector2i]
			(roads[job["type"]] as Array[Vector2i]).append(t)
		elif not _mend(world, job):
			continue # pulled down in the meantime
		world.funds -= cost
		paid += cost
	jobs = left
	if not roads.is_empty():
		_lay(world, roads)
	return paid


func _road_fits(world: SimWorld, t: Vector2i) -> bool:
	var i: int = t.y * world.width + t.x
	return not world.road_graph.has_road(t) and world.tile_to_building[i] < 0 and world.utilities.tile_to_utility[i] < 0 and world.services.tile_to_service[i] < 0


func _mend(world: SimWorld, job: Dictionary) -> bool:
	var all: Dictionary = world.utilities.utility_buildings if str(job["what"]) == "utility" else world.services.service_buildings
	var b: Dictionary = all.get(int(job["id"]), {}) as Dictionary
	if b.is_empty() or not b.has("broken"):
		return false
	b.erase("broken")
	if str(job["what"]) == "utility":
		# Only working plants feed a network, so a mended one needs the network found again.
		world.utilities.recompute(world)
	else:
		world.services.dirty = true
	return true


func _lay(world: SimWorld, roads: Dictionary) -> void:
	var changed: Array[Vector2i] = []
	for type_v: Variant in roads.keys():
		for t: Vector2i in roads[type_v] as Array[Vector2i]:
			var res: Dictionary = world.road_graph.place_tiles([t] as Array[Vector2i], str(type_v), world.terrain)
			changed.append_array(res["changed"] as Array[Vector2i])
	if changed.is_empty():
		return
	for t: Vector2i in changed:
		world.zone_layer.set_value(t.x, t.y, float(Zones.Type.NONE))
		world._refresh_lots_in_rect(Rect2i(t, Vector2i.ONE))
	roads_changed(world, changed)


## Everything that has to know that roads went or came back.
static func roads_changed(world: SimWorld, tiles: Array[Vector2i]) -> void:
	world.neighbours.refresh_connections(world)
	world.utilities.recompute(world)
	world.services.dirty = true
	world.traffic.live_reroute_cut_roads(world, tiles)
	world.traffic.dirty = true
	world.road_tiles_changed.emit(tiles)
	world.utilities_changed.emit()


## Is there a hole here where a road was?
func is_hole(world: SimWorld, tile: Vector2i) -> bool:
	for job: Dictionary in jobs:
		if str(job["what"]) == "road" and (job["tile"] as Vector2i) == tile:
			return not world.road_graph.has_road(tile)
	return false


func count(what: String) -> int:
	var n: int = 0
	for job: Dictionary in jobs:
		n += 1 if str(job["what"]) == what else 0
	return n


func total_cost() -> int:
	var sum: int = 0
	for job: Dictionary in jobs:
		sum += int(job["cost"])
	return sum
