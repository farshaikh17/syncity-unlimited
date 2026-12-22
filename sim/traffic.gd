class_name TrafficSystem
extends RefCounted
## Weekly/monthly worker-to-job commute assignment, BPR congestion, traffic layer, and trip paths (§8).

var edge_volumes: Dictionary = {} # int edge_id -> float trips
var trip_paths: Array[Dictionary] = [] # {"tiles": Array[Vector2i], "trips": int}
var total_workers: int = 0
var unemployed_workers: int = 0
var dirty: bool = true


func step_if_dirty(world: SimWorld) -> bool:
	if not dirty:
		return false
	step(world)
	return true


func step(world: SimWorld) -> void:
	dirty = false
	edge_volumes.clear()
	trip_paths.clear()
	world.traffic_layer.fill(0.0)
	total_workers = 0
	unemployed_workers = 0
	if world.road_graph.road_tiles.is_empty() or world.buildings.is_empty():
		return

	var t_cfg: Dictionary = world.tuning.get("traffic", {}) as Dictionary
	var d_cfg: Dictionary = world.tuning.get("demand", {}) as Dictionary
	var max_min: float = float(t_cfg.get("max_commute_minutes", 60.0))
	var workers_ratio: float = float(d_cfg.get("workers_per_resident", 1.0))

	var job_slots: Dictionary = {}
	var edge_to_jobs: Dictionary = {}
	var node_has_jobs: Dictionary = {}
	var res_buildings: Array[Dictionary] = []

	for bid_v: Variant in world.buildings.keys():
		var b: Dictionary = world.buildings[bid_v] as Dictionary
		if bool(b.get("abandoned", false)):
			continue
		if int(b["zone_cat"]) == Zones.Category.RESIDENTIAL:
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
	# Group residential buildings by road edge (or node) so buildings sharing an edge share one graph search.
	var edge_groups: Dictionary = {} # int key (eid >= 0, else -2 - node_id) -> Array[Dictionary]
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
		var g_key: int = rg.get_edge_for_tile(start_rt)
		if g_key < 0:
			g_key = -2 - int(rg.nodes.get(start_rt, 0))
		if not edge_groups.has(g_key):
			edge_groups[g_key] = []
		(edge_groups[g_key] as Array).append({"b": b, "workers": workers, "start_rt": start_rt})

	for g_key_v: Variant in edge_groups.keys():
		var group: Array = edge_groups[g_key_v] as Array
		var group_workers: int = 0
		for item_v: Variant in group:
			group_workers += int((item_v as Dictionary)["workers"])
		var rep_rt: Vector2i = (group[0] as Dictionary)["start_rt"] as Vector2i
		var search_res: Dictionary = _find_open_jobs_ranked(rep_rt, group_workers, job_slots, edge_to_jobs, node_has_jobs, rg, max_min)
		var candidates: Array[Dictionary] = search_res["candidates"] as Array[Dictionary]
		var prev_node: Dictionary = search_res["prev_node"] as Dictionary
		var prev_edge: Dictionary = search_res["prev_edge"] as Dictionary
		var cand_idx: int = 0

		for item_v: Variant in group:
			var item: Dictionary = item_v as Dictionary
			var b: Dictionary = item["b"] as Dictionary
			var workers: int = int(item["workers"])
			var remaining: int = workers
			var weighted_min: float = 0.0
			var assigned: int = 0

			while remaining > 0 and cand_idx < candidates.size():
				var match_res: Dictionary = candidates[cand_idx]
				var job_rt: Vector2i = match_res["job_tile"] as Vector2i
				var avail: int = int(job_slots.get(job_rt, 0))
				if avail <= 0:
					cand_idx += 1
					continue
				var take: int = mini(remaining, avail)
				var left: int = avail - take
				if left <= 0:
					job_slots.erase(job_rt)
					node_has_jobs.erase(job_rt)
					var jeid: int = int(match_res["job_eid"])
					if jeid >= 0 and edge_to_jobs.has(jeid):
						var jarr: Array = edge_to_jobs[jeid] as Array
						jarr.erase(job_rt)
						if jarr.is_empty():
							edge_to_jobs.erase(jeid)
					cand_idx += 1
				else:
					job_slots[job_rt] = left

				remaining -= take
				assigned += take
				weighted_min += float(match_res["minutes"]) * float(take)
				var eids: Array[int] = _materialize_edges(match_res, rep_rt, prev_node, prev_edge)
				for eid: int in eids:
					edge_volumes[eid] = float(edge_volumes.get(eid, 0.0)) + float(take)
				var tiles: Array[Vector2i] = _materialize_tiles(match_res, rep_rt, eids, rg)
				if tiles.size() >= 2:
					trip_paths.append({"tiles": tiles, "trips": take})

			unemployed_workers += remaining
			b["unemployed_ratio"] = float(remaining) / float(workers)
			b["last_commute_minutes"] = (weighted_min / float(assigned)) if assigned > 0 else INF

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


func _find_open_jobs_ranked(start_rt: Vector2i, needed: int, job_slots: Dictionary, edge_to_jobs: Dictionary, node_has_jobs: Dictionary, rg: RoadGraph, max_min: float) -> Dictionary:
	var found: Array[Dictionary] = []
	var cap_found: int = 0
	var prev_node: Dictionary = {}
	var prev_edge: Dictionary = {}

	if int(job_slots.get(start_rt, 0)) > 0:
		found.append({"job_tile": start_rt, "minutes": 0.0, "via_node": Vector2i(-1, -1), "job_eid": -1, "same_edge": true})
		cap_found += int(job_slots[start_rt])
		if cap_found >= needed:
			return {"candidates": found, "prev_node": prev_node, "prev_edge": prev_edge}

	var start_eid: int = rg.get_edge_for_tile(start_rt)
	if start_eid >= 0 and edge_to_jobs.has(start_eid):
		var edge: Dictionary = rg.edges[start_eid]
		var pts: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
		var s_idx: int = pts.find(start_rt)
		var full_m: float = rg.get_edge_minutes(start_eid, float(edge_volumes.get(start_eid, 0.0)))
		var denom: float = float(maxi(1, pts.size() - 1))
		for jt: Vector2i in (edge_to_jobs[start_eid] as Array):
			var avail: int = int(job_slots.get(jt, 0))
			if avail <= 0:
				continue
			var j_idx: int = pts.find(jt)
			var m: float = full_m * (float(absi(j_idx - s_idx)) / denom)
			if m <= max_min:
				found.append({"job_tile": jt, "minutes": m, "via_node": Vector2i(-1, -1), "job_eid": start_eid, "same_edge": true})
				cap_found += avail

	if cap_found >= needed:
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["minutes"]) < float(b["minutes"]))
		return {"candidates": found, "prev_node": prev_node, "prev_edge": prev_edge}

	var dist: Dictionary = {}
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
			if dm <= max_min and (not dist.has(np) or dm < float(dist[np])):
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
		if bd > max_min:
			break

		if node_has_jobs.has(u) and int(job_slots.get(u, 0)) > 0:
			found.append({"job_tile": u, "minutes": bd, "via_node": u, "job_eid": -1, "same_edge": false})
			cap_found += int(job_slots[u])
			if cap_found >= needed:
				break

		for eid_v: Variant in (rg.adjacency.get(u, []) as Array):
			var eid: int = int(eid_v)
			if eid == start_eid:
				continue
			var edge: Dictionary = rg.edges[eid]
			var full_m: float = rg.get_edge_minutes(eid, float(edge_volumes.get(eid, 0.0)))
			var v: Vector2i = edge["to"] as Vector2i if (edge["from"] as Vector2i) == u else (edge["from"] as Vector2i)

			if edge_to_jobs.has(eid):
				var pts: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
				var u_at_start: bool = (pts[0] == u)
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
						cap_found += avail

			if cap_found >= needed:
				break
			var nd: float = bd + full_m
			if nd <= max_min and (not dist.has(v) or nd < float(dist[v])):
				dist[v] = nd
				prev_node[v] = u
				prev_edge[v] = eid
				open.append(v)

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
	return _build_tile_path(start_rt, jt, eids, rg)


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
