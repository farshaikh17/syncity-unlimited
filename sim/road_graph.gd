class_name RoadGraph
extends RefCounted
## Pure simulation road tile map and intersection/edge graph with cost, upkeep, and shortest paths.

const DEFAULT_ROADS_PATH: String = "res://data/roads.json"
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const MAX_ROAD_SLOPE: float = 4.0

var width: int
var height: int
var tile_size: float
var road_defs: Dictionary = {}
var tile_layer: GridLayer
var road_tiles: Dictionary = {} # Vector2i -> String road_type
var nodes: Dictionary = {} # Vector2i -> int node_id
var edges: Array[Dictionary] = []
var adjacency: Dictionary = {} # Vector2i -> Array[int] edge indices
var _tile_to_edge: Dictionary = {} # Vector2i -> int edge_id (for non-node tiles)
var _cached_upkeep: int = 0


func _init(p_width: int = 256, p_height: int = 256, p_tile_size: float = 8.0, roads_path: String = DEFAULT_ROADS_PATH) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	tile_size = maxf(0.5, p_tile_size)
	tile_layer = GridLayer.new(width, height, GridLayer.DataType.BYTE, 0.0)
	_load_defs(roads_path)


func _load_defs(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open roads data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		road_defs = parsed as Dictionary


func has_road(tile: Vector2i) -> bool:
	return road_tiles.has(tile)


func get_road_type(tile: Vector2i) -> String:
	return str(road_tiles.get(tile, ""))


func get_road_def(road_type: String) -> Dictionary:
	return road_defs.get(road_type, {}) as Dictionary


func get_neighbor_mask(tile: Vector2i) -> int:
	var mask: int = 0
	for i: int in range(DIRS.size()):
		if road_tiles.has(tile + DIRS[i]):
			mask |= (1 << i)
	return mask


func validate_road_line(tiles: Array[Vector2i], road_type: String, terrain: TerrainMap = null) -> String:
	if tiles.is_empty() or not road_defs.has(road_type):
		return "invalid"
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		if terrain != null:
			if terrain.is_water_tile(t.x, t.y):
				return "water"
			if _tile_slope(t, terrain) > MAX_ROAD_SLOPE:
				return "slope"
			if i > 0:
				var h_prev: float = terrain.get_tile_height(tiles[i - 1].x, tiles[i - 1].y)
				var h_cur: float = terrain.get_tile_height(t.x, t.y)
				if absf(h_cur - h_prev) > MAX_ROAD_SLOPE:
					return "slope"
	return ""


func _tile_slope(t: Vector2i, terrain: TerrainMap) -> float:
	var h00: float = terrain.get_corner_height(t.x, t.y)
	var h10: float = terrain.get_corner_height(t.x + 1, t.y)
	var h01: float = terrain.get_corner_height(t.x, t.y + 1)
	var h11: float = terrain.get_corner_height(t.x + 1, t.y + 1)
	var lo: float = minf(minf(h00, h10), minf(h01, h11))
	var hi: float = maxf(maxf(h00, h10), maxf(h01, h11))
	return hi - lo


func estimate_cost(tiles: Array[Vector2i], road_type: String, terrain: TerrainMap = null) -> int:
	var def: Dictionary = get_road_def(road_type)
	if def.is_empty():
		return -1
	if not validate_road_line(tiles, road_type, terrain).is_empty():
		return -1
	var unit_cost: int = int(def.get("cost", 10))
	var total: int = 0
	for t: Vector2i in tiles:
		if get_road_type(t) != road_type:
			total += unit_cost
	return total


func place_road_line(start: Vector2i, end: Vector2i, road_type: String, terrain: TerrainMap = null) -> Dictionary:
	var bounds: Rect2i = Rect2i(0, 0, width, height)
	var line: Array[Vector2i] = TilePicking.axis_line_to_tiles(start, end, bounds)
	var reason: String = validate_road_line(line, road_type, terrain)
	if not reason.is_empty():
		return {"changed": [], "cost": 0, "valid": false, "reason": reason}
	var cost: int = estimate_cost(line, road_type, terrain)
	if cost < 0:
		return {"changed": [], "cost": 0, "valid": false, "reason": "invalid"}

	var def: Dictionary = get_road_def(road_type)
	var type_id: int = int(def.get("id", 1))
	var changed: Array[Vector2i] = []
	for t: Vector2i in line:
		if get_road_type(t) != road_type:
			road_tiles[t] = road_type
			tile_layer.set_value(t.x, t.y, float(type_id))
			changed.append(t)
	if not changed.is_empty():
		rebuild_graph()
	return {"changed": changed, "cost": cost, "valid": true, "reason": ""}


func remove_rect(rect: Rect2i) -> Array[Vector2i]:
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, width, height))
	var removed: Array[Vector2i] = []
	if not clipped.has_area():
		return removed
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			var t: Vector2i = Vector2i(x, y)
			if road_tiles.has(t):
				road_tiles.erase(t)
				tile_layer.set_value(x, y, 0.0)
				removed.append(t)
	if not removed.is_empty():
		rebuild_graph()
	return removed


func total_upkeep() -> int:
	return _cached_upkeep


func load_from_bytes(bytes: PackedByteArray) -> void:
	tile_layer.from_bytes(bytes)
	road_tiles.clear()
	var id_to_name: Dictionary = {}
	for k_v: Variant in road_defs.keys():
		var def: Dictionary = road_defs[k_v] as Dictionary
		id_to_name[int(def.get("id", 0))] = str(k_v)
	for y: int in range(height):
		for x: int in range(width):
			var rid: int = int(tile_layer.get_value(x, y))
			if rid > 0 and id_to_name.has(rid):
				road_tiles[Vector2i(x, y)] = id_to_name[rid]
	rebuild_graph()


func rebuild_graph() -> void:
	nodes.clear()
	edges.clear()
	adjacency.clear()
	_tile_to_edge.clear()
	_cached_upkeep = 0
	for t_v: Variant in road_tiles.keys():
		var r_t: String = str(road_tiles[t_v])
		_cached_upkeep += int(get_road_def(r_t).get("upkeep", 1))

	var sorted_tiles: Array[Vector2i] = []
	for t: Vector2i in road_tiles.keys():
		sorted_tiles.append(t as Vector2i)
	sorted_tiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)

	var next_node_id: int = 0
	for t: Vector2i in sorted_tiles:
		var nbrs: Array[Vector2i] = _neighbors(t)
		var is_node: bool = nbrs.size() != 2
		if not is_node:
			var r_type: String = str(road_tiles[t])
			if str(road_tiles[nbrs[0]]) != r_type or str(road_tiles[nbrs[1]]) != r_type:
				is_node = true
		if is_node:
			nodes[t] = next_node_id
			adjacency[t] = []
			next_node_id += 1

	var visited_half: Dictionary = {}
	var visited_tiles: Dictionary = {}
	for t: Vector2i in sorted_tiles:
		if not nodes.has(t):
			continue
		for nxt: Vector2i in _neighbors(t):
			_trace_edge(t, nxt, visited_half, visited_tiles)

	# Handle closed pure cycles (every tile has degree 2 and no node reached them).
	for t: Vector2i in sorted_tiles:
		var nbrs: Array[Vector2i] = _neighbors(t)
		if not nodes.has(t) and not visited_tiles.has(t) and nbrs.size() == 2:
			nodes[t] = next_node_id
			adjacency[t] = []
			next_node_id += 1
			_trace_edge(t, nbrs[0], visited_half, visited_tiles)


func _half_key(a: Vector2i, b: Vector2i) -> String:
	return "%d,%d>%d,%d" % [a.x, a.y, b.x, b.y]


func _trace_edge(start_node: Vector2i, first_step: Vector2i, visited_half: Dictionary, visited_tiles: Dictionary) -> void:
	if visited_half.has(_half_key(start_node, first_step)):
		return
	var path: Array[Vector2i] = [start_node, first_step]
	visited_tiles[start_node] = true
	visited_tiles[first_step] = true
	var prev: Vector2i = start_node
	var curr: Vector2i = first_step
	var r_type: String = str(road_tiles[first_step])

	while not nodes.has(curr):
		var nbrs: Array[Vector2i] = _neighbors(curr)
		var nxt: Vector2i = nbrs[0] if nbrs[0] != prev else nbrs[1]
		prev = curr
		curr = nxt
		path.append(curr)
		visited_tiles[curr] = true
		if curr == start_node:
			break

	visited_half[_half_key(start_node, first_step)] = true
	visited_half[_half_key(curr, prev)] = true

	var edge_id: int = edges.size()
	var def: Dictionary = get_road_def(r_type)
	var edge: Dictionary = {
		"id": edge_id,
		"from": start_node,
		"to": curr,
		"tiles": path,
		"road_type": r_type,
		"length_m": float(maxi(1, path.size() - 1)) * tile_size,
		"speed_kph": float(def.get("speed_kph", 30.0)),
		"capacity": float(def.get("capacity", 400.0)),
	}
	edges.append(edge)
	(adjacency[start_node] as Array).append(edge_id)
	if curr != start_node:
		(adjacency[curr] as Array).append(edge_id)
	for i: int in range(1, path.size() - 1):
		_tile_to_edge[path[i]] = edge_id


func _neighbors(tile: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in DIRS:
		var nb: Vector2i = tile + d
		if road_tiles.has(nb):
			out.append(nb)
	return out


func nearest_road_tile(tile: Vector2i) -> Vector2i:
	if road_tiles.has(tile):
		return tile
	for d: Vector2i in DIRS:
		var nb: Vector2i = tile + d
		if road_tiles.has(nb):
			return nb
	return Vector2i(-1, -1)


func get_edge_for_tile(tile: Vector2i) -> int:
	return int(_tile_to_edge.get(tile, -1))


func get_edge_minutes(eid: int, volume: float) -> float:
	if eid < 0 or eid >= edges.size():
		return INF
	return _edge_minutes(edges[eid], volume)


func find_shortest_path(start_tile: Vector2i, end_tile: Vector2i, edge_volumes: Dictionary = {}) -> Dictionary:
	var s_road: Vector2i = nearest_road_tile(start_tile)
	var e_road: Vector2i = nearest_road_tile(end_tile)
	if s_road.x < 0 or e_road.x < 0:
		return {"reachable": false, "minutes": INF, "edge_ids": [], "tiles": []}
	if s_road == e_road:
		return {"reachable": true, "minutes": 0.0, "edge_ids": [], "tiles": [s_road]}

	var dist: Dictionary = {}
	var prev_tile: Dictionary = {}
	var prev_edge: Dictionary = {}
	var open: Array[Vector2i] = []

	var start_anchors: Array[Dictionary] = _tile_anchors(s_road, edge_volumes)
	for anc: Dictionary in start_anchors:
		var n_pos: Vector2i = anc["node"] as Vector2i
		var cost_m: float = float(anc["minutes"])
		if not dist.has(n_pos) or cost_m < float(dist[n_pos]):
			dist[n_pos] = cost_m
			prev_tile[n_pos] = s_road
			prev_edge[n_pos] = int(anc["edge_id"])
			open.append(n_pos)

	while not open.is_empty():
		var best_idx: int = 0
		var best_d: float = float(dist[open[0]])
		for i: int in range(1, open.size()):
			var d: float = float(dist[open[i]])
			if d < best_d:
				best_d = d
				best_idx = i
		var u: Vector2i = open[best_idx]
		open.remove_at(best_idx)

		var adj_edges: Array = adjacency.get(u, []) as Array
		for eid_v: Variant in adj_edges:
			var eid: int = int(eid_v)
			var edge: Dictionary = edges[eid]
			var v: Vector2i = edge["to"] as Vector2i if (edge["from"] as Vector2i) == u else (edge["from"] as Vector2i)
			var w: float = _edge_minutes(edge, float(edge_volumes.get(eid, 0.0)))
			var nd: float = best_d + w
			if not dist.has(v) or nd < float(dist[v]):
				dist[v] = nd
				prev_tile[v] = u
				prev_edge[v] = eid
				open.append(v)

	# Handle same-edge direct route without crossing a node.
	if _tile_to_edge.has(s_road) and _tile_to_edge.has(e_road) and int(_tile_to_edge[s_road]) == int(_tile_to_edge[e_road]):
		var same_eid: int = int(_tile_to_edge[s_road])
		var edge: Dictionary = edges[same_eid]
		var path_tiles: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
		var idx_a: int = path_tiles.find(s_road)
		var idx_b: int = path_tiles.find(e_road)
		var frac: float = float(absi(idx_b - idx_a)) / float(maxi(1, path_tiles.size() - 1))
		var mins: float = _edge_minutes(edge, float(edge_volumes.get(same_eid, 0.0))) * frac
		return {"reachable": true, "minutes": mins, "edge_ids": [same_eid], "tiles": _slice_edge_tiles(path_tiles, idx_a, idx_b)}

	var best_end_cost: float = INF
	var best_end_node: Vector2i = Vector2i(-1, -1)
	var best_end_eid: int = -1
	for anc: Dictionary in _tile_anchors(e_road, edge_volumes):
		var n_pos: Vector2i = anc["node"] as Vector2i
		if dist.has(n_pos):
			var total_m: float = float(dist[n_pos]) + float(anc["minutes"])
			if total_m < best_end_cost:
				best_end_cost = total_m
				best_end_node = n_pos
				best_end_eid = int(anc["edge_id"])

	if best_end_cost == INF:
		return {"reachable": false, "minutes": INF, "edge_ids": [], "tiles": []}

	var edge_ids: Array[int] = []
	if best_end_eid >= 0:
		edge_ids.append(best_end_eid)
	var cur: Vector2i = best_end_node
	while prev_tile.has(cur):
		var pe: int = int(prev_edge.get(cur, -1))
		if pe >= 0 and (edge_ids.is_empty() or edge_ids[edge_ids.size() - 1] != pe):
			edge_ids.append(pe)
		var p: Vector2i = prev_tile[cur] as Vector2i
		if p == s_road:
			break
		cur = p
	edge_ids.reverse()
	return {"reachable": true, "minutes": best_end_cost, "edge_ids": edge_ids, "tiles": _reconstruct_tiles(s_road, e_road, edge_ids)}


func _tile_anchors(tile: Vector2i, edge_volumes: Dictionary) -> Array[Dictionary]:
	if nodes.has(tile):
		return [{"node": tile, "minutes": 0.0, "edge_id": -1}]
	if not _tile_to_edge.has(tile):
		return []
	var eid: int = int(_tile_to_edge[tile])
	var edge: Dictionary = edges[eid]
	var path_tiles: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
	var idx: int = path_tiles.find(tile)
	var total_steps: float = float(maxi(1, path_tiles.size() - 1))
	var full_min: float = _edge_minutes(edge, float(edge_volumes.get(eid, 0.0)))
	return [
		{"node": edge["from"], "minutes": full_min * (float(idx) / total_steps), "edge_id": eid},
		{"node": edge["to"], "minutes": full_min * (float(path_tiles.size() - 1 - idx) / total_steps), "edge_id": eid},
	]


func _edge_minutes(edge: Dictionary, volume: float) -> float:
	var length_km: float = float(edge["length_m"]) / 1000.0
	var speed_kph: float = maxf(5.0, float(edge["speed_kph"]))
	var cap: float = maxf(1.0, float(edge["capacity"]))
	var ratio: float = volume / cap
	return (length_km / speed_kph) * 60.0 * (1.0 + 0.15 * pow(ratio, 4.0))


func _slice_edge_tiles(path_tiles: Array[Vector2i], idx_a: int, idx_b: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var step: int = 1 if idx_b >= idx_a else -1
	for i: int in range(idx_a, idx_b + step, step):
		out.append(path_tiles[i])
	return out


func _reconstruct_tiles(s_road: Vector2i, e_road: Vector2i, edge_ids: Array[int]) -> Array[Vector2i]:
	var result: Array[Vector2i] = [s_road]
	for eid: int in edge_ids:
		var pts: Array[Vector2i] = edges[eid]["tiles"] as Array[Vector2i]
		var tail: Vector2i = result[result.size() - 1]
		var start_idx: int = pts.find(tail)
		if start_idx >= 0:
			var end_idx: int = pts.find(e_road)
			if end_idx >= 0 and eid == edge_ids[edge_ids.size() - 1]:
				for t: Vector2i in _slice_edge_tiles(pts, start_idx, end_idx):
					if t != result[result.size() - 1]:
						result.append(t)
				return result
			var target: int = pts.size() - 1 if start_idx < pts.size() - 1 else 0
			for t: Vector2i in _slice_edge_tiles(pts, start_idx, target):
				if t != result[result.size() - 1]:
					result.append(t)
	return result
