class_name TrafficSystem
extends RefCounted
## Weekly/monthly worker-to-job commute assignment, BPR congestion, traffic layer, and trip paths (§8).

var edge_volumes: Dictionary = {} # int edge_id -> float trips
var trip_paths: Array[Dictionary] = [] # {"tiles": Array[Vector2i], "trips": int}
var total_workers: int = 0
var unemployed_workers: int = 0


func step(world: SimWorld) -> void:
	edge_volumes.clear()
	trip_paths.clear()
	world.traffic_layer.fill(0.0)
	total_workers = 0
	unemployed_workers = 0

	var t_cfg: Dictionary = world.tuning.get("traffic", {}) as Dictionary
	var d_cfg: Dictionary = world.tuning.get("demand", {}) as Dictionary
	var max_min: float = float(t_cfg.get("max_commute_minutes", 60.0))
	var workers_ratio: float = float(d_cfg.get("workers_per_resident", 1.0))

	# Map open job counts onto nearest road tiles and edge buckets.
	var job_slots: Dictionary = {} # Vector2i road_tile -> int remaining jobs
	var edge_to_jobs: Dictionary = {} # int edge_id -> Array[Vector2i]
	var node_has_jobs: Dictionary = {} # Vector2i node -> bool
	var res_buildings: Array[Dictionary] = []

	for bid_v: Variant in world.buildings.keys():
		var b: Dictionary = world.buildings[bid_v] as Dictionary
		if bool(b.get("abandoned", false)):
			continue
		var cat: int = int(b["zone_cat"])
		if cat == Zones.Category.RESIDENTIAL:
			res_buildings.append(b)
		else:
			var jobs: int = int(b.get("jobs", 0))
			if jobs <= 0:
				continue
			var rt: Vector2i = _building_road_tile(b, world)
			if rt.x < 0:
				continue
			job_slots[rt] = int(job_slots.get(rt, 0)) + jobs
			if world.road_graph.nodes.has(rt):
				node_has_jobs[rt] = true
			else:
				var eid: int = world.road_graph.get_edge_for_tile(rt)
				if eid >= 0:
					if not edge_to_jobs.has(eid):
						edge_to_jobs[eid] = []
					var arr: Array = edge_to_jobs[eid] as Array
					if not arr.has(rt):
						arr.append(rt)

	res_buildings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["id"]) < int(b["id"])
	)

	var rg: RoadGraph = world.road_graph
	for b: Dictionary in res_buildings:
		var workers: int = roundi(float(b.get("residents", 0)) * workers_ratio)
		if workers <= 0:
			b["unemployed_ratio"] = 0.0
			b["last_commute_minutes"] = 0.0
			continue
		total_workers += workers
		var start_rt: Vector2i = _building_road_tile(b, world)
		if start_rt.x < 0 or job_slots.is_empty():
			b["unemployed_ratio"] = 1.0
			b["last_commute_minutes"] = INF
			unemployed_workers += workers
			continue

		var remaining: int = workers
		var weighted_min: float = 0.0
		var assigned: int = 0
		while remaining > 0:
			var match_res: Dictionary = _find_nearest_open_job(start_rt, job_slots, edge_to_jobs, node_has_jobs, rg, max_min)
			if not bool(match_res["found"]):
				break
			var job_rt: Vector2i = match_res["job_tile"] as Vector2i
			var avail: int = int(job_slots.get(job_rt, 0))
			var take: int = mini(remaining, avail)
			if take <= 0:
				break
			job_slots[job_rt] = avail - take
			if avail - take <= 0:
				job_slots.erase(job_rt)
			remaining -= take
			assigned += take
			weighted_min += float(match_res["minutes"]) * float(take)
			for eid: int in (match_res["edge_ids"] as Array[int]):
				edge_volumes[eid] = float(edge_volumes.get(eid, 0.0)) + float(take)
			var tiles: Array[Vector2i] = match_res["tiles"] as Array[Vector2i]
			if tiles.size() >= 2:
				trip_paths.append({"tiles": tiles, "trips": take})

		unemployed_workers += remaining
		b["unemployed_ratio"] = float(remaining) / float(workers)
		b["last_commute_minutes"] = (weighted_min / float(assigned)) if assigned > 0 else INF

	# Update traffic_layer (0..255) along traversed edges.
	var traf: PackedFloat32Array = world.traffic_layer.raw_floats()
	for eid_v: Variant in edge_volumes.keys():
		var eid: int = int(eid_v)
		var vol: float = float(edge_volumes[eid])
		var edge: Dictionary = rg.edges[eid]
		var cap: float = maxf(1.0, float(edge.get("capacity", 400.0)))
		var load_val: float = clampf(255.0 * (vol / cap), 0.0, 255.0)
		for t: Vector2i in (edge["tiles"] as Array[Vector2i]):
			var idx: int = t.y * world.width + t.x
			traf[idx] = maxf(traf[idx], load_val)


func _building_road_tile(b: Dictionary, world: SimWorld) -> Vector2i:
	var lid: int = int(b.get("lot_id", -1))
	if world.lot_subdivider.lots.has(lid):
		var rt: Vector2i = world.lot_subdivider.lots[lid]["road_tile"] as Vector2i
		if world.road_graph.has_road(rt):
			return rt
	return world.road_graph.nearest_road_tile(b["origin"] as Vector2i)


func _find_nearest_open_job(start_rt: Vector2i, job_slots: Dictionary, edge_to_jobs: Dictionary, node_has_jobs: Dictionary, rg: RoadGraph, max_min: float) -> Dictionary:
	if int(job_slots.get(start_rt, 0)) > 0:
		return {"found": true, "job_tile": start_rt, "minutes": 0.0, "edge_ids": [] as Array[int], "tiles": [start_rt] as Array[Vector2i]}

	var best_min: float = max_min + 0.0001
	var best_tile: Vector2i = Vector2i(-1, -1)
	var best_edges: Array[int] = []
	var best_tiles: Array[Vector2i] = []

	# Check same-edge jobs first.
	var start_eid: int = rg.get_edge_for_tile(start_rt)
	if start_eid >= 0 and edge_to_jobs.has(start_eid):
		var edge: Dictionary = rg.edges[start_eid]
		var pts: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
		var s_idx: int = pts.find(start_rt)
		var full_m: float = rg.get_edge_minutes(start_eid, float(edge_volumes.get(start_eid, 0.0)))
		var denom: float = float(maxi(1, pts.size() - 1))
		for jt: Vector2i in (edge_to_jobs[start_eid] as Array):
			if int(job_slots.get(jt, 0)) <= 0:
				continue
			var j_idx: int = pts.find(jt)
			var m: float = full_m * (float(absi(j_idx - s_idx)) / denom)
			if m <= best_min:
				best_min = m
				best_tile = jt
				best_edges = [start_eid]
				best_tiles = _slice_tiles(pts, s_idx, j_idx)

	# Bounded Dijkstra over road nodes up to best_min.
	var dist: Dictionary = {}
	var prev_node: Dictionary = {}
	var prev_edge: Dictionary = {}
	var open: Array[Vector2i] = []

	if rg.nodes.has(start_rt):
		dist[start_rt] = 0.0
		open.append(start_rt)
	elif start_eid >= 0:
		var edge: Dictionary = rg.edges[start_eid]
		var pts: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
		var idx: int = pts.find(start_rt)
		var denom: float = float(maxi(1, pts.size() - 1))
		var full_m: float = rg.get_edge_minutes(start_eid, float(edge_volumes.get(start_eid, 0.0)))
		for pair: Array in [[edge["from"], full_m * (float(idx) / denom)], [edge["to"], full_m * (float(pts.size() - 1 - idx) / denom)]]:
			var np: Vector2i = pair[0] as Vector2i
			var dm: float = float(pair[1])
			if dm <= best_min and (not dist.has(np) or dm < float(dist[np])):
				dist[np] = dm
				prev_node[np] = start_rt
				prev_edge[np] = start_eid
				open.append(np)

	while not open.is_empty():
		var bi: int = 0
		var bd: float = float(dist[open[0]])
		for i: int in range(1, open.size()):
			var d: float = float(dist[open[i]])
			if d < bd:
				bd = d
				bi = i
		var u: Vector2i = open[bi]
		open.remove_at(bi)
		if bd > best_min:
			break

		if node_has_jobs.has(u) and int(job_slots.get(u, 0)) > 0 and bd < best_min:
			best_min = bd
			best_tile = u
			best_edges = _collect_edges(u, start_rt, prev_node, prev_edge)
			best_tiles = _build_tile_path(start_rt, u, best_edges, rg)

		for eid_v: Variant in (rg.adjacency.get(u, []) as Array):
			var eid: int = int(eid_v)
			var edge: Dictionary = rg.edges[eid]
			var full_m: float = rg.get_edge_minutes(eid, float(edge_volumes.get(eid, 0.0)))
			var v: Vector2i = edge["to"] as Vector2i if (edge["from"] as Vector2i) == u else (edge["from"] as Vector2i)

			if edge_to_jobs.has(eid):
				var pts: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
				var u_at_start: bool = (pts[0] == u)
				var denom: float = float(maxi(1, pts.size() - 1))
				for jt: Vector2i in (edge_to_jobs[eid] as Array):
					if int(job_slots.get(jt, 0)) <= 0:
						continue
					var j_idx: int = pts.find(jt)
					var steps: int = j_idx if u_at_start else (pts.size() - 1 - j_idx)
					var jm: float = bd + full_m * (float(steps) / denom)
					if jm < best_min:
						best_min = jm
						best_tile = jt
						var base_edges: Array[int] = _collect_edges(u, start_rt, prev_node, prev_edge)
						base_edges.append(eid)
						best_edges = base_edges
						best_tiles = _build_tile_path(start_rt, jt, base_edges, rg)

			var nd: float = bd + full_m
			if nd <= best_min and (not dist.has(v) or nd < float(dist[v])):
				dist[v] = nd
				prev_node[v] = u
				prev_edge[v] = eid
				open.append(v)

	if best_tile.x < 0 or best_min > max_min:
		return {"found": false}
	return {"found": true, "job_tile": best_tile, "minutes": best_min, "edge_ids": best_edges, "tiles": best_tiles}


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


func _build_tile_path(start_rt: Vector2i, end_rt: Vector2i, eids: Array[int], rg: RoadGraph) -> Array[Vector2i]:
	var out: Array[Vector2i] = [start_rt]
	for i: int in range(eids.size()):
		var pts: Array[Vector2i] = rg.edges[eids[i]]["tiles"] as Array[Vector2i]
		var tail: Vector2i = out[out.size() - 1]
		var s_idx: int = pts.find(tail)
		if s_idx < 0:
			s_idx = 0
		var e_idx: int = pts.find(end_rt) if i == eids.size() - 1 else (pts.size() - 1 if s_idx == 0 else 0)
		if e_idx < 0:
			e_idx = pts.size() - 1 if s_idx == 0 else 0
		for t: Vector2i in _slice_tiles(pts, s_idx, e_idx):
			if t != out[out.size() - 1]:
				out.append(t)
	return out
