class_name ParkLayout
extends RefCounted

# H3. ParkLayout (improved) — Deterministic Park Layout Generator for Any Convex or
# Concave Polygon in Syncity Unlimited.
# GDScript not run in Godot (translated 1-to-1 from verified Python module).

const TILE_SIZE_M: float = 8.0
const MIN_PARK_AREA_SQM: float = 48.0
const MAX_COORD_ABS_M: float = 2048.0
const MAX_VERTICES: int = 64

const PATH_WIDTH_M: float = 2.2
const EDGE_INSET_M: float = 1.6
const POND_MIN_AREA_SQM: float = 300.0
const POND_WOBBLE_MAX_SCALE: float = 1.26
const PLAYGROUND_MIN_AREA_SQM: float = 200.0
const HUB_FEATURE_MIN_AREA_SQM: float = 220.0

const BENCH_SPACING_M: float = 14.0
const LAMP_SPACING_M: float = 18.0
const MAX_TREES_PER_PARK: int = 160
const MAX_BENCHES_PER_PARK: int = 40
const MAX_LAMPS_PER_PARK: int = 36
const MAX_FLOWER_BEDS_PER_PARK: int = 16
const GRID_SAMPLE_STEPS: int = 14
const MASK32: int = 0xFFFFFFFF


static func det_hash(a: int, b: int, c: int, seed_val: int) -> int:
	var x: int = (seed_val & MASK32) ^ 0x9E3779B9
	x = ((x ^ (a & MASK32)) * 0x85EBCA6B) & MASK32
	x = ((x ^ (x >> 13)) ^ (b & MASK32)) & MASK32
	x = (x * 0xC2B2AE35) & MASK32
	x = ((x ^ (x >> 16)) ^ (c & MASK32)) & MASK32
	x = ((x ^ (x >> 15)) * 0x2C1B3C6D) & MASK32
	x = (x ^ (x >> 12)) & MASK32
	return x


static func hash_unit(a: int, b: int, c: int, seed_val: int) -> float:
	return float(det_hash(a, b, c, seed_val) & 0xFFFFFF) / 16777216.0


static func _polygon_signed_area(poly: Array[Vector2]) -> float:
	var n: int = poly.size()
	if n < 3:
		return 0.0
	var area2: float = 0.0
	for i: int in range(n):
		var p1: Vector2 = poly[i]
		var p2: Vector2 = poly[(i + 1) % n]
		area2 += p1.x * p2.y - p2.x * p1.y
	return area2 * 0.5


static func _point_in_poly(px: float, py: float, poly: Array[Vector2]) -> bool:
	var inside: bool = false
	var n: int = poly.size()
	var j: int = n - 1
	for i: int in range(n):
		var pi: Vector2 = poly[i]
		var pj: Vector2 = poly[j]
		if ((pi.y > py) != (pj.y > py)) and (px < (pj.x - pi.x) * (py - pi.y) / ((pj.y - pi.y) + 0.000000000001) + pi.x):
			inside = not inside
		j = i
	return inside


static func _dist_point_seg_sq(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> float:
	var dx: float = bx - ax
	var dy: float = by - ay
	var l2: float = dx * dx + dy * dy
	if l2 < 0.000000000001:
		var rx0: float = px - ax
		var ry0: float = py - ay
		return rx0 * rx0 + ry0 * ry0
	var t: float = clampf(((px - ax) * dx + (py - ay) * dy) / l2, 0.0, 1.0)
	var cx: float = ax + t * dx
	var cy: float = ay + t * dy
	var rx: float = px - cx
	var ry: float = py - cy
	return rx * rx + ry * ry


static func _dist_to_poly_edges(px: float, py: float, poly: Array[Vector2]) -> float:
	var n: int = poly.size()
	var best_sq: float = 1e18
	for i: int in range(n):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var d_sq: float = _dist_point_seg_sq(px, py, a.x, a.y, b.x, b.y)
		if d_sq < best_sq:
			best_sq = d_sq
	return sqrt(best_sq)


static func _flatten_path_segments(paths: Array[Array]) -> Array[Dictionary]:
	var segs: Array[Dictionary] = []
	for path: Array in paths:
		for i: int in range(path.size() - 1):
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			segs.append({
				"ax": a.x, "ay": a.y, "bx": b.x, "by": b.y,
				"min_x": minf(a.x, b.x), "max_x": maxf(a.x, b.x),
				"min_y": minf(a.y, b.y), "max_y": maxf(a.y, b.y),
			})
	return segs


static func _dist_to_path_segs(px: float, py: float, segs: Array[Dictionary]) -> float:
	var best_sq: float = 1e18
	var best_d: float = 1e9
	for s: Dictionary in segs:
		if px < float(s["min_x"]) - best_d or px > float(s["max_x"]) + best_d or py < float(s["min_y"]) - best_d or py > float(s["max_y"]) + best_d:
			continue
		var d_sq: float = _dist_point_seg_sq(px, py, float(s["ax"]), float(s["ay"]), float(s["bx"]), float(s["by"]))
		if d_sq < best_sq:
			best_sq = d_sq
			best_d = sqrt(d_sq)
	return best_d


static func _segment_inside_poly(ax: float, ay: float, bx: float, by: float, poly: Array[Vector2], checks: int = 8) -> bool:
	for k: int in range(1, checks):
		var t: float = float(k) / float(checks)
		if not _point_in_poly(ax + (bx - ax) * t, ay + (by - ay) * t, poly):
			return false
	return true


static func _find_interior_samples(
	poly: Array[Vector2],
	min_x: float,
	min_y: float,
	max_x: float,
	max_y: float,
	steps: int
) -> Array[Vector3]:
	var samples: Array[Vector3] = []
	var dx: float = (max_x - min_x) / float(steps + 1)
	var dy: float = (max_y - min_y) / float(steps + 1)
	if dx <= 0.000001 or dy <= 0.000001:
		return samples
	for gy: int in range(1, steps + 1):
		var py: float = min_y + float(gy) * dy
		for gx: int in range(1, steps + 1):
			var px: float = min_x + float(gx) * dx
			if _point_in_poly(px, py, poly):
				var d_edge: float = _dist_to_poly_edges(px, py, poly)
				samples.append(Vector3(px, py, d_edge))
	return samples


static func _build_curved_path(
	ax: float,
	ay: float,
	bx: float,
	by: float,
	poly: Array[Vector2],
	bend_sign: float,
	bend_frac: float
) -> Array[Vector2]:
	var dx: float = bx - ax
	var dy: float = by - ay
	var dist: float = sqrt(dx * dx + dy * dy)
	if dist < 2.0:
		return [Vector2(snappedf(ax, 0.01), snappedf(ay, 0.01)), Vector2(snappedf(bx, 0.01), snappedf(by, 0.01))]
	var nx: float = -dy / dist
	var ny: float = dx / dist
	var mx: float = (ax + bx) * 0.5 + nx * dist * bend_frac * bend_sign
	var my: float = (ay + by) * 0.5 + ny * dist * bend_frac * bend_sign
	if not _point_in_poly(mx, my, poly) or _dist_to_poly_edges(mx, my, poly) < 1.0:
		mx = (ax + bx) * 0.5
		my = (ay + by) * 0.5
	var pts: Array[Vector2] = []
	var steps: int = 6
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var u: float = 1.0 - t
		var px: float = u * u * ax + 2.0 * u * t * mx + t * t * bx
		var py: float = u * u * ay + 2.0 * u * t * my + t * t * by
		if i > 0 and i < steps and not _point_in_poly(px, py, poly):
			px = ax + dx * t
			py = ay + dy * t
		pts.append(Vector2(snappedf(px, 0.01), snappedf(py, 0.01)))
	return pts


static func _route_concave_path(
	start_pt: Vector2,
	goal_pt: Vector2,
	poly: Array[Vector2],
	samples: Array[Vector3]
) -> Array[Vector2]:
	var nodes: Array[Vector2] = [start_pt, goal_pt]
	var stride: int = maxi(1, samples.size() / 48)
	var idx_s: int = 0
	while idx_s < samples.size() and nodes.size() < 50:
		nodes.append(Vector2(samples[idx_s].x, samples[idx_s].y))
		idx_s += stride
	var n_nodes: int = nodes.size()
	var dist_arr: Array[float] = []
	var parent: Array[int] = []
	var visited: Array[bool] = []
	for i: int in range(n_nodes):
		dist_arr.append(1e18)
		parent.append(-1)
		visited.append(false)
	dist_arr[0] = 0.0
	for _iter: int in range(n_nodes):
		var u: int = -1
		var best_d: float = 1e18
		for i: int in range(n_nodes):
			if not visited[i] and dist_arr[i] < best_d:
				best_d = dist_arr[i]
				u = i
		if u == -1 or u == 1:
			break
		visited[u] = true
		var unode: Vector2 = nodes[u]
		for v: int in range(n_nodes):
			if visited[v] or v == u:
				continue
			var vnode: Vector2 = nodes[v]
			var step_d: float = unode.distance_to(vnode)
			if dist_arr[u] + step_d >= dist_arr[v]:
				continue
			if _segment_inside_poly(unode.x, unode.y, vnode.x, vnode.y, poly, 8):
				dist_arr[v] = dist_arr[u] + step_d
				parent[v] = u
	if parent[1] == -1:
		return [Vector2(snappedf(start_pt.x, 0.01), snappedf(start_pt.y, 0.01)), Vector2(snappedf(goal_pt.x, 0.01), snappedf(goal_pt.y, 0.01))]
	var chain: Array[Vector2] = []
	var cur: int = 1
	while cur != -1:
		chain.append(Vector2(snappedf(nodes[cur].x, 0.01), snappedf(nodes[cur].y, 0.01)))
		cur = parent[cur]
	chain.reverse()
	return chain


static func generate_park_layout(
	park_id: int,
	polygon_m: Array[Vector2],
	street_edges: Array[int],
	wealth: int = 1,
	seed_val: int = 0
) -> Dictionary:
	var empty: Dictionary = {
		"valid": false,
		"park_id": park_id,
		"area_sqm": 0.0,
		"hub_feature": null,
		"entrances": [],
		"paths": [],
		"pond": null,
		"playground": null,
		"flower_beds": [],
		"benches": [],
		"lamps": [],
		"trees": [],
	}
	if polygon_m.size() < 3 or polygon_m.size() > MAX_VERTICES:
		return empty
	var poly: Array[Vector2] = []
	for p: Vector2 in polygon_m:
		if not is_finite(p.x) or not is_finite(p.y):
			return empty
		poly.append(Vector2(
			clampf(p.x, -MAX_COORD_ABS_M, MAX_COORD_ABS_M),
			clampf(p.y, -MAX_COORD_ABS_M, MAX_COORD_ABS_M)
		))
	var signed_area: float = _polygon_signed_area(poly)
	var area_sqm: float = absf(signed_area)
	if area_sqm < MIN_PARK_AREA_SQM:
		return empty
	var n: int = poly.size()
	var valid_edges: Array[int] = []
	for e: int in street_edges:
		if e >= 0 and e < n and not valid_edges.has(e):
			valid_edges.append(e)
	if valid_edges.is_empty():
		valid_edges.append(0)
	if signed_area < 0.0:
		poly.reverse()
		var remapped: Array[int] = []
		for e: int in valid_edges:
			remapped.append(posmod(n - 2 - e, n))
		valid_edges = remapped
	var wlth: int = clampi(wealth, 0, 2)
	var min_x: float = poly[0].x
	var max_x: float = poly[0].x
	var min_y: float = poly[0].y
	var max_y: float = poly[0].y
	for p: Vector2 in poly:
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	var samples: Array[Vector3] = _find_interior_samples(poly, min_x, min_y, max_x, max_y, GRID_SAMPLE_STEPS)
	if samples.is_empty():
		return empty
	var samples_sorted: Array[Vector3] = samples.duplicate()
	samples_sorted.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z > b.z)
	var top_k: int = maxi(1, mini(samples_sorted.size(), maxi(1, samples_sorted.size() / 7)))
	var hub_idx: int = det_hash(park_id, 13, 29, seed_val) % top_k
	var hub_v: Vector3 = samples_sorted[hub_idx]
	var hub_x: float = hub_v.x
	var hub_y: float = hub_v.y
	var hub_clearance: float = hub_v.z

	var entrances: Array[Vector2] = []
	for ei: int in range(mini(4, valid_edges.size())):
		var edge_idx: int = valid_edges[ei]
		var a: Vector2 = poly[edge_idx]
		var b: Vector2 = poly[(edge_idx + 1) % n]
		var edge_len: float = a.distance_to(b)
		if edge_len < 3.0:
			continue
		var t: float = 0.25 + 0.50 * hash_unit(park_id, edge_idx, 41, seed_val)
		var ep: Vector2 = a.lerp(b, t)
		entrances.append(Vector2(snappedf(ep.x, 0.01), snappedf(ep.y, 0.01)))
		if edge_len >= 44.0 and entrances.size() < 4:
			var t2: float = 0.78 if t < 0.5 else 0.22
			var ep2: Vector2 = a.lerp(b, t2)
			entrances.append(Vector2(snappedf(ep2.x, 0.01), snappedf(ep2.y, 0.01)))
	if entrances.is_empty():
		var mid0: Vector2 = (poly[0] + poly[1]) * 0.5
		entrances.append(Vector2(snappedf(mid0.x, 0.01), snappedf(mid0.y, 0.01)))

	var paths: Array[Array] = []
	for idx: int in range(entrances.size()):
		var ent: Vector2 = entrances[idx]
		var bend_sign: float = 1.0 if (det_hash(park_id, idx, 53, seed_val) % 2 == 0) else -1.0
		var bend_frac: float = 0.08 + 0.10 * hash_unit(park_id, idx, 59, seed_val)
		if _segment_inside_poly(ent.x, ent.y, hub_x, hub_y, poly, 10):
			paths.append(_build_curved_path(ent.x, ent.y, hub_x, hub_y, poly, bend_sign, bend_frac))
		else:
			paths.append(_route_concave_path(ent, Vector2(hub_x, hub_y), poly, samples_sorted))

	if area_sqm >= 420.0 and hub_clearance >= 8.5:
		var loop_r: float = minf(hub_clearance * 0.52, 16.0)
		if loop_r >= 4.2:
			var loop_pts: Array[Vector2] = []
			var n_seg: int = 12
			var aspect: float = 0.72 + 0.48 * hash_unit(park_id, 71, 73, seed_val)
			var rot: float = hash_unit(park_id, 79, 83, seed_val) * PI
			var cr: float = cos(rot)
			var sr: float = sin(rot)
			var all_in: bool = true
			for k: int in range(n_seg + 1):
				var ang: float = (TAU * float(k % n_seg)) / float(n_seg)
				var lx: float = cos(ang) * loop_r
				var ly: float = sin(ang) * loop_r * aspect
				var px: float = hub_x + lx * cr - ly * sr
				var py: float = hub_y + lx * sr + ly * cr
				if not _point_in_poly(px, py, poly) or _dist_to_poly_edges(px, py, poly) < 1.8:
					all_in = false
					break
				loop_pts.append(Vector2(snappedf(px, 0.01), snappedf(py, 0.01)))
			if all_in and loop_pts.size() == n_seg + 1:
				paths.append(loop_pts)

	var path_segs: Array[Dictionary] = _flatten_path_segments(paths)

	var hub_feature: Variant = null
	if area_sqm >= HUB_FEATURE_MIN_AREA_SQM and hub_clearance >= 4.2:
		var feat_kind: String = "plaza_ring"
		if wlth == 2:
			feat_kind = "fountain" if (det_hash(park_id, 61, 67, seed_val) % 2 == 0) else "gazebo"
		elif wlth == 1:
			feat_kind = "gazebo" if (det_hash(park_id, 61, 67, seed_val) % 3 == 0) else "plaza_ring"
		var hub_r: float = snappedf(minf(3.0, maxf(1.6, hub_clearance * 0.22)), 0.01)
		hub_feature = {"kind": feat_kind, "x": snappedf(hub_x, 0.01), "y": snappedf(hub_y, 0.01), "radius_m": hub_r}

	var pond: Variant = null
	if area_sqm >= POND_MIN_AREA_SQM and hub_clearance >= 5.5:
		var want_pond: bool = (area_sqm >= 900.0) or (hash_unit(park_id, 97, 101, seed_val) < 0.72)
		if want_pond:
			var has_best: bool = false
			var best_px: float = 0.0
			var best_py: float = 0.0
			var best_pr: float = 0.0
			var best_score: float = 0.0
			for si: int in range(samples_sorted.size()):
				var sv: Vector3 = samples_sorted[si]
				if sv.z < 5.0:
					continue
				var dp: float = _dist_to_path_segs(sv.x, sv.y, path_segs)
				var max_env_r: float = minf(sv.z - 1.8, dp - PATH_WIDTH_M * 0.65 - 1.0)
				var base_r: float = max_env_r / POND_WOBBLE_MAX_SCALE
				if base_r >= 2.4:
					var r_clamped: float = minf(base_r, 8.5)
					var score: float = r_clamped + hash_unit(park_id, si, 107, seed_val) * 0.5
					if score > best_score:
						best_score = score
						best_px = sv.x
						best_py = sv.y
						best_pr = r_clamped
						has_best = true
			if has_best:
				var pond_pts: Array[Vector2] = []
				var n_lobes: int = 14
				var phase: float = hash_unit(park_id, 113, 127, seed_val) * 6.28
				var shore_valid: bool = true
				for k: int in range(n_lobes):
					var ang: float = TAU * float(k) / float(n_lobes)
					var wobble: float = 1.0 + 0.15 * sin(2.0 * ang + phase) + 0.08 * cos(3.0 * ang - phase)
					var rx: float = best_px + cos(ang) * best_pr * wobble
					var ry: float = best_py + sin(ang) * best_pr * wobble * 0.84
					if not _point_in_poly(rx, ry, poly) or _dist_to_poly_edges(rx, ry, poly) < 0.8:
						shore_valid = false
						break
					if _dist_to_path_segs(rx, ry, path_segs) < PATH_WIDTH_M * 0.5 + 0.5:
						shore_valid = false
						break
					pond_pts.append(Vector2(snappedf(rx, 0.01), snappedf(ry, 0.01)))
				if shore_valid and pond_pts.size() == n_lobes:
					pond = {
						"center": Vector2(snappedf(best_px, 0.01), snappedf(best_py, 0.01)),
						"radius_m": snappedf(best_pr, 0.01),
						"envelope_m": snappedf(best_pr * POND_WOBBLE_MAX_SCALE, 0.01),
						"points": pond_pts,
					}

	var playground: Variant = null
	if area_sqm >= PLAYGROUND_MIN_AREA_SQM:
		var has_pg: bool = false
		var pg_x: float = 0.0
		var pg_y: float = 0.0
		var pg_r: float = 0.0
		var best_pg_score: float = -1e9
		for si: int in range(samples_sorted.size()):
			var sv: Vector3 = samples_sorted[si]
			if sv.z < 4.0:
				continue
			var dp: float = _dist_to_path_segs(sv.x, sv.y, path_segs)
			if dp < 3.6:
				continue
			if pond != null:
				var pc: Vector2 = pond["center"]
				if Vector2(sv.x, sv.y).distance_to(pc) < float(pond["envelope_m"]) + 4.2:
					continue
			if hub_feature != null:
				if Vector2(sv.x, sv.y).distance_to(Vector2(float(hub_feature["x"]), float(hub_feature["y"]))) < float(hub_feature["radius_m"]) + 4.5:
					continue
			var r_pg: float = minf(minf(sv.z - 1.8, dp - 1.8), 5.2)
			if r_pg >= 2.6:
				var score: float = r_pg + hash_unit(park_id, si, 131, seed_val) * 0.8
				if score > best_pg_score:
					best_pg_score = score
					pg_x = sv.x
					pg_y = sv.y
					pg_r = r_pg
					has_pg = true
		if has_pg:
			playground = {"center": Vector2(snappedf(pg_x, 0.01), snappedf(pg_y, 0.01)), "radius_m": snappedf(pg_r, 0.01)}

	var flower_beds: Array[Dictionary] = []
	var target_beds: int = mini(MAX_FLOWER_BEDS_PER_PARK, maxi(1, int(area_sqm / 230.0) + wlth))
	for si: int in range(samples.size()):
		if flower_beds.size() >= target_beds:
			break
		var sv: Vector3 = samples[si]
		if sv.z < 2.2:
			continue
		var dp: float = _dist_to_path_segs(sv.x, sv.y, path_segs)
		if dp < 2.2 or dp > 9.0:
			continue
		if pond != null and Vector2(sv.x, sv.y).distance_to(pond["center"]) < float(pond["envelope_m"]) + 2.2:
			continue
		if playground != null and Vector2(sv.x, sv.y).distance_to(playground["center"]) < float(playground["radius_m"]) + 2.4:
			continue
		if hub_feature != null and Vector2(sv.x, sv.y).distance_to(Vector2(float(hub_feature["x"]), float(hub_feature["y"]))) < float(hub_feature["radius_m"]) + 2.6:
			continue
		var fb_clear: bool = true
		for fb: Dictionary in flower_beds:
			if Vector2(sv.x, sv.y).distance_to(Vector2(float(fb["x"]), float(fb["y"]))) < 6.0:
				fb_clear = false
				break
		if not fb_clear:
			continue
		if hash_unit(park_id, si, 149, seed_val) < 0.38 + 0.15 * float(wlth):
			flower_beds.append({
				"x": snappedf(sv.x, 0.01),
				"y": snappedf(sv.y, 0.01),
				"rx": snappedf(1.3 + 0.85 * hash_unit(park_id, si, 151, seed_val), 0.01),
				"ry": snappedf(0.9 + 0.55 * hash_unit(park_id, si, 157, seed_val), 0.01),
				"angle_rad": snappedf(hash_unit(park_id, si, 163, seed_val) * PI, 0.001),
			})

	var benches: Array[Dictionary] = []
	var lamps: Array[Dictionary] = []
	var lamp_spacing: float = LAMP_SPACING_M - 2.5 * float(wlth)
	for pi: int in range(paths.size()):
		var path: Array = paths[pi]
		var accum: float = 0.0
		var next_b: float = 5.0 + 4.0 * hash_unit(park_id, pi, 173, seed_val)
		var next_l: float = 4.0 + 3.0 * hash_unit(park_id, pi, 177, seed_val)
		for seg_i: int in range(path.size() - 1):
			var a: Vector2 = path[seg_i]
			var b: Vector2 = path[seg_i + 1]
			var seg_len: float = a.distance_to(b)
			if seg_len < 0.0001:
				continue
			var nx: float = -(b.y - a.y) / seg_len
			var ny: float = (b.x - a.x) / seg_len
			if benches.size() < MAX_BENCHES_PER_PARK and accum + seg_len >= next_b:
				var tb: float = clampf((next_b - accum) / seg_len, 0.0, 1.0)
				var px: float = a.x + (b.x - a.x) * tb
				var py: float = a.y + (b.y - a.y) * tb
				var side: float = 1.0 if (det_hash(park_id, pi * 31 + seg_i, 179, seed_val) % 2 == 0) else -1.0
				var bx_pos: float = px + nx * side * (PATH_WIDTH_M * 0.5 + 0.95)
				var by_pos: float = py + ny * side * (PATH_WIDTH_M * 0.5 + 0.95)
				if _point_in_poly(bx_pos, by_pos, poly) and _dist_to_poly_edges(bx_pos, by_pos, poly) >= 1.0:
					var ok: bool = true
					if pond != null and Vector2(bx_pos, by_pos).distance_to(pond["center"]) < float(pond["envelope_m"]) + 1.0:
						ok = false
					if ok and playground != null and Vector2(bx_pos, by_pos).distance_to(playground["center"]) < float(playground["radius_m"]) + 1.2:
						ok = false
					if ok:
						for fb: Dictionary in flower_beds:
							if Vector2(bx_pos, by_pos).distance_to(Vector2(float(fb["x"]), float(fb["y"]))) < float(fb["rx"]) + 1.0:
								ok = false
								break
					if ok:
						for existing_b: Dictionary in benches:
							if Vector2(bx_pos, by_pos).distance_to(Vector2(float(existing_b["x"]), float(existing_b["y"]))) < 4.5:
								ok = false
								break
					if ok:
						benches.append({
							"x": snappedf(bx_pos, 0.01),
							"y": snappedf(by_pos, 0.01),
							"angle_rad": snappedf(atan2(py - by_pos, px - bx_pos), 0.001),
						})
				next_b += BENCH_SPACING_M

			if lamps.size() < MAX_LAMPS_PER_PARK and accum + seg_len >= next_l:
				var tl: float = clampf((next_l - accum) / seg_len, 0.0, 1.0)
				var lpx: float = a.x + (b.x - a.x) * tl
				var lpy: float = a.y + (b.y - a.y) * tl
				var l_side: float = -1.0 if (det_hash(park_id, pi * 37 + seg_i, 181, seed_val) % 2 == 0) else 1.0
				var lx_pos: float = lpx + nx * l_side * (PATH_WIDTH_M * 0.5 + 0.65)
				var ly_pos: float = lpy + ny * l_side * (PATH_WIDTH_M * 0.5 + 0.65)
				if _point_in_poly(lx_pos, ly_pos, poly) and _dist_to_poly_edges(lx_pos, ly_pos, poly) >= 0.8:
					var l_ok: bool = true
					if pond != null and Vector2(lx_pos, ly_pos).distance_to(pond["center"]) < float(pond["envelope_m"]) + 0.8:
						l_ok = false
					if l_ok:
						for lp: Dictionary in lamps:
							if Vector2(lx_pos, ly_pos).distance_to(Vector2(float(lp["x"]), float(lp["y"]))) < 7.5:
								l_ok = false
								break
					if l_ok:
						lamps.append({
							"x": snappedf(lx_pos, 0.01),
							"y": snappedf(ly_pos, 0.01),
							"style": "ornate" if wlth == 2 else ("classic" if wlth == 1 else "utility"),
						})
				next_l += lamp_spacing
			accum += seg_len

	var trees: Array[Dictionary] = []
	var tree_step: float = 5.6 if area_sqm < 2500.0 else 6.4
	var gx: float = min_x + 2.2
	var row_i: int = 0
	while gx < max_x - 2.0 and trees.size() < MAX_TREES_PER_PARK:
		var gy: float = min_y + 2.2
		var col_i: int = 0
		while gy < max_y - 2.0 and trees.size() < MAX_TREES_PER_PARK:
			var jx: float = gx + (hash_unit(park_id, row_i * 100 + col_i, 191, seed_val) - 0.5) * 3.2
			var jy: float = gy + (hash_unit(park_id, row_i * 100 + col_i, 193, seed_val) - 0.5) * 3.2
			if _point_in_poly(jx, jy, poly) and _dist_to_poly_edges(jx, jy, poly) >= EDGE_INSET_M:
				if _dist_to_path_segs(jx, jy, path_segs) >= PATH_WIDTH_M * 0.5 + 1.8:
					var clear: bool = true
					var jp: Vector2 = Vector2(jx, jy)
					if pond != null and jp.distance_to(pond["center"]) < float(pond["envelope_m"]) + 1.8:
						clear = false
					if clear and playground != null and jp.distance_to(playground["center"]) < float(playground["radius_m"]) + 2.2:
						clear = false
					if clear and hub_feature != null and jp.distance_to(Vector2(float(hub_feature["x"]), float(hub_feature["y"]))) < float(hub_feature["radius_m"]) + 2.4:
						clear = false
					if clear:
						for fb: Dictionary in flower_beds:
							if jp.distance_to(Vector2(float(fb["x"]), float(fb["y"]))) < float(fb["rx"]) + 1.7:
								clear = false
								break
					if clear:
						for b_item: Dictionary in benches:
							if jp.distance_to(Vector2(float(b_item["x"]), float(b_item["y"]))) < 1.8:
								clear = false
								break
					if clear:
						for t_item: Dictionary in trees:
							if jp.distance_to(Vector2(float(t_item["x"]), float(t_item["y"]))) < 4.3:
								clear = false
								break
					if clear and hash_unit(park_id, row_i * 100 + col_i, 197, seed_val) < 0.72:
						var radius: float = snappedf(1.8 + 1.7 * hash_unit(park_id, row_i * 100 + col_i, 199, seed_val), 0.01)
						var species: int = det_hash(park_id, row_i * 100 + col_i, 211, seed_val) % 4
						trees.append({"x": snappedf(jx, 0.01), "y": snappedf(jy, 0.01), "radius_m": radius, "species": species})
			gy += tree_step
			col_i += 1
		gx += tree_step
		row_i += 1

	return {
		"valid": true,
		"park_id": park_id,
		"area_sqm": snappedf(area_sqm, 0.01),
		"hub_feature": hub_feature,
		"entrances": entrances,
		"paths": paths,
		"pond": pond,
		"playground": playground,
		"flower_beds": flower_beds,
		"benches": benches,
		"lamps": lamps,
		"trees": trees,
	}
