class_name ReRoute
extends RefCounted

# GDScript not run in Godot

const STUCK_DESPAWN_SECONDS: float = 30.0
const MAX_REROUTE_EXPANSIONS: int = 50000
const MAX_PATH_STEPS: int = 1000
const U_TURN_PENALTY_COST: float = 12.0
const EPSILON: float = 0.000000001

static func _edge_key(u: int, v: int, undirected: bool) -> String:
	if undirected:
		var a: int = mini(u, v)
		var b: int = maxi(u, v)
		return str(a) + ":" + str(b)
	return str(u) + "->" + str(v)

static func _build_reverse_adj(adj: Dictionary) -> Dictionary:
	var rev: Dictionary = {}
	for u_var: Variant in adj.keys():
		var u: int = int(u_var)
		if not rev.has(u):
			rev[u] = []
		var edges: Array = adj[u_var]
		for edge_var: Variant in edges:
			var edge: Array = edge_var
			var v: int = int(edge[0])
			var w: float = float(edge[1])
			if not rev.has(v):
				rev[v] = []
			(rev[v] as Array).append([u, w])
	return rev

static func _heap_less(a: Array, b: Array) -> bool:
	var ca: float = float(a[0])
	var cb: float = float(b[0])
	if absf(ca - cb) <= EPSILON:
		return int(a[1]) < int(b[1])
	return ca < cb

static func _heap_push(heap: Array[Array], item: Array) -> void:
	heap.append(item)
	var i: int = heap.size() - 1
	while i > 0:
		var p: int = (i - 1) >> 1
		if _heap_less(heap[i], heap[p]):
			var tmp: Array = heap[i]
			heap[i] = heap[p]
			heap[p] = tmp
			i = p
		else:
			break

static func _heap_pop(heap: Array[Array]) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var n: int = heap.size()
		var i: int = 0
		while true:
			var l: int = (i << 1) + 1
			var r: int = l + 1
			var smallest: int = i
			if l < n and _heap_less(heap[l], heap[smallest]):
				smallest = l
			if r < n and _heap_less(heap[r], heap[smallest]):
				smallest = r
			if smallest != i:
				var tmp: Array = heap[i]
				heap[i] = heap[smallest]
				heap[smallest] = tmp
				i = smallest
			else:
				break
	return top

static func _dijkstra_tree_to_goal(rev_adj: Dictionary, broken_set: Dictionary, goal: int, undirected: bool) -> Dictionary:
	var dist: Dictionary = {goal: 0.0}
	var next_hop: Dictionary = {goal: goal}
	var heap: Array[Array] = [[0.0, goal]]
	var expansions: int = 0
	while not heap.is_empty() and expansions < MAX_REROUTE_EXPANSIONS:
		var top: Array = _heap_pop(heap)
		var d: float = float(top[0])
		var u: int = int(top[1])
		if d > float(dist.get(u, INF)):
			continue
		expansions += 1
		var preds: Array = rev_adj.get(u, [])
		for edge_var: Variant in preds:
			var edge: Array = edge_var
			var v: int = int(edge[0])
			var w: float = float(edge[1])
			if broken_set.has(_edge_key(v, u, undirected)):
				continue
			var nd: float = d + maxf(0.001, w)
			var old: float = float(dist.get(v, INF))
			if nd < old - EPSILON or (absf(nd - old) <= EPSILON and u < int(next_hop.get(v, 2147483647))):
				dist[v] = nd
				next_hop[v] = u
				_heap_push(heap, [nd, v])
	return {"dist": dist, "next_hop": next_hop}

static func _reconstruct_path(next_hop: Dictionary, start: int, goal: int) -> PackedInt32Array:
	if not next_hop.has(start):
		return PackedInt32Array()
	var path: PackedInt32Array = PackedInt32Array([start])
	var cur: int = start
	var steps: int = 0
	while cur != goal and steps < MAX_PATH_STEPS:
		cur = int(next_hop[cur])
		path.append(cur)
		steps += 1
	if cur != goal:
		return PackedInt32Array()
	return path

static func reroute_cars(
	adj: Dictionary,
	broken_edges: Array[Vector2i],
	cars: Array[Dictionary],
	dt_s: float = 0.0,
	undirected: bool = true,
	allow_cost_u_turn: bool = true
) -> Dictionary:
	var dt: float = maxf(0.0, dt_s) if is_finite(dt_s) else 0.0
	var broken_set: Dictionary = {}
	for e: Vector2i in broken_edges:
		broken_set[_edge_key(e.x, e.y, undirected)] = true
	var affected: Array[Dictionary] = []
	var affected_goals: Dictionary = {}
	var unaffected: int = 0
	for idx: int in range(cars.size()):
		var car: Dictionary = cars[idx]
		if str(car.get("status", "driving")) == "despawned":
			continue
		var prev_n: int = int(car["prev_node"])
		var next_n: int = int(car["next_node"])
		var cur_broken: bool = broken_set.has(_edge_key(prev_n, next_n, undirected))
		var path_broken: bool = false
		if not cur_broken:
			var p: PackedInt32Array = car.get("path", PackedInt32Array())
			for k: int in range(p.size() - 1):
				if broken_set.has(_edge_key(p[k], p[k + 1], undirected)):
					path_broken = true
					break
		if cur_broken or path_broken or str(car.get("status", "")) == "stuck":
			affected.append({"idx": idx, "cur_broken": cur_broken})
			affected_goals[int(car["goal"])] = true
		else:
			unaffected += 1
	var updated_cars: Array[Dictionary] = cars.duplicate(false)
	if affected.is_empty():
		return {"cars": updated_cars, "unaffected": unaffected, "rerouted": 0, "turned_around": 0, "stuck": 0, "despawned": 0, "unique_goals_solved": 0}
	var rev_adj: Dictionary = _build_reverse_adj(adj)
	var goal_ids: Array = affected_goals.keys()
	goal_ids.sort()
	var goal_trees: Dictionary = {}
	for g_var: Variant in goal_ids:
		var g: int = int(g_var)
		goal_trees[g] = _dijkstra_tree_to_goal(rev_adj, broken_set, g, undirected)
	var rerouted: int = 0
	var turned_around: int = 0
	var stuck: int = 0
	var despawned: int = 0
	for item: Dictionary in affected:
		var idx: int = int(item["idx"])
		var cur_broken: bool = bool(item["cur_broken"])
		var car: Dictionary = cars[idx].duplicate(true)
		updated_cars[idx] = car
		var goal: int = int(car["goal"])
		var tree: Dictionary = goal_trees[goal]
		var dist_map: Dictionary = tree["dist"]
		var next_hop: Dictionary = tree["next_hop"]
		var next_n: int = int(car["next_node"])
		var prev_n: int = int(car["prev_node"])
		var fwd_ok: bool = (not cur_broken) and next_hop.has(next_n)
		var rev_ok: bool = next_hop.has(prev_n)
		var fwd_cost: float = float(dist_map[next_n]) if fwd_ok else INF
		var rev_cost: float = (float(dist_map[prev_n]) + U_TURN_PENALTY_COST) if rev_ok else INF
		if fwd_ok and (not allow_cost_u_turn or fwd_cost <= rev_cost):
			var new_p: PackedInt32Array = _reconstruct_path(next_hop, next_n, goal)
			if not new_p.is_empty():
				car["path"] = new_p
				car["route_cost"] = fwd_cost
				car["status"] = "rerouted"
				car["stuck_time_s"] = 0.0
				rerouted += 1
				continue
		if rev_ok:
			var ut_p: PackedInt32Array = _reconstruct_path(next_hop, prev_n, goal)
			if not ut_p.is_empty():
				car["next_node"] = prev_n
				car["path"] = ut_p
				car["route_cost"] = rev_cost
				car["status"] = "u_turn"
				car["stuck_time_s"] = 0.0
				turned_around += 1
				continue
		var new_stuck: float = maxf(0.0, float(car.get("stuck_time_s", 0.0))) + dt
		car["stuck_time_s"] = new_stuck
		if new_stuck >= STUCK_DESPAWN_SECONDS:
			car["status"] = "despawned"
			car["path"] = PackedInt32Array()
			despawned += 1
		else:
			car["status"] = "stuck"
			stuck += 1
	return {
		"cars": updated_cars,
		"unaffected": unaffected,
		"rerouted": rerouted,
		"turned_around": turned_around,
		"stuck": stuck,
		"despawned": despawned,
		"unique_goals_solved": goal_ids.size(),
	}


## High-level bridge to execute live rerouting on the simulation world when roads are cut.
static func live_reroute_world(world: SimWorld, cut_tiles: Array[Vector2i]) -> Dictionary:
	return world.traffic.live_reroute_cut_roads(world, cut_tiles)

