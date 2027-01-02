class_name CityStart
extends RefCounted
## Every new empty map starts with one historic highway and one historic railway coming in from the map edge to a sensible
## site for the first town. They follow the land, cross water on bridges, and cannot be edited, removed or built over.

const HISTORIC_HIGHWAY_MSG: String = "This is the historic highway. You can connect roads to it, not change or remove it"
const HISTORIC_RAIL_MSG: String = "This is the historic railway. It cannot be changed or removed"
const NO_HIGHWAY_CONNECTION_MSG: String = "Connect a road to the highway so people and goods can reach your city. Drag a road until its end touches the highway."
const EDGE_MARGIN: int = 4
const RAIL_SEPARATION: int = 6
const TOWN_RAIL_OFFSET: int = 4
const WATER_STEP_COST: float = 30.0
const SHORE_STEP_COST: float = 10.0
const SHORE_HEIGHT: float = 1.5
const TURN_PENALTY: float = 0.35
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


static func is_historic_highway(world: SimWorld, tile: Vector2i) -> bool:
	return world != null and world.road_graph != null and world.road_graph.extras.historic.has(tile)


static func requires_highway_connection(world: SimWorld) -> bool:
	return world != null and world.road_graph != null and not world.road_graph.extras.historic.is_empty()


## All road tiles reachable from the historic highway (or any edge highway connection) via valid road links.
static func reachable_from_highway(world: SimWorld) -> Dictionary:
	var visited: Dictionary = {}
	if world == null or world.road_graph == null:
		return visited
	var rg: RoadGraph = world.road_graph
	var queue: Array[Vector2i] = []
	for t_v: Variant in rg.extras.historic.keys():
		var t: Vector2i = t_v as Vector2i
		if rg.has_road(t) and not visited.has(t):
			visited[t] = true
			queue.append(t)
	var w: int = world.width
	var h: int = world.height
	for t_v: Variant in rg.road_tiles.keys():
		var t: Vector2i = t_v as Vector2i
		if str(rg.road_tiles[t]) != "highway":
			continue
		if t.x == 0 or t.x == w - 1 or t.y == 0 or t.y == h - 1:
			if not visited.has(t):
				visited[t] = true
				queue.append(t)
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d: Vector2i in DIRS:
			var nt: Vector2i = cur + d
			if visited.has(nt) or not rg.has_road(nt):
				continue
			if rg.connects(cur, nt):
				visited[nt] = true
				queue.append(nt)
	return visited


static func has_highway_connection(world: SimWorld) -> bool:
	if not requires_highway_connection(world):
		return true
	var reachable: Dictionary = reachable_from_highway(world)
	for t_v: Variant in reachable.keys():
		var t: Vector2i = t_v as Vector2i
		if not is_historic_highway(world, t):
			return true
	return false


static func lot_reaches_highway(world: SimWorld, lot: Dictionary, reachable: Dictionary = {}) -> bool:
	if not requires_highway_connection(world):
		return true
	var reach: Dictionary = reachable if not reachable.is_empty() else reachable_from_highway(world)
	if reach.is_empty():
		return false
	var origin: Vector2i = lot["origin"] as Vector2i
	var size: Vector2i = lot["size"] as Vector2i
	for x: int in range(origin.x, origin.x + size.x):
		var north: Vector2i = Vector2i(x, origin.y - 1)
		if reach.has(north) and not is_historic_highway(world, north):
			return true
		var south: Vector2i = Vector2i(x, origin.y + size.y)
		if reach.has(south) and not is_historic_highway(world, south):
			return true
	for y: int in range(origin.y, origin.y + size.y):
		var west: Vector2i = Vector2i(origin.x - 1, y)
		if reach.has(west) and not is_historic_highway(world, west):
			return true
		var east: Vector2i = Vector2i(origin.x + size.x, y)
		if reach.has(east) and not is_historic_highway(world, east):
			return true
	return false


static func connection_status_line(world: SimWorld) -> String:
	if requires_highway_connection(world) and not has_highway_connection(world):
		return NO_HIGHWAY_CONNECTION_MSG
	return ""


static func highway_anchor_tile(world: SimWorld) -> Vector2i:
	if world == null or world.road_graph == null or world.road_graph.extras.historic.is_empty():
		return Vector2i(-1, -1)
	var center: Vector2 = Vector2(float(world.width) * 0.5, float(world.height) * 0.5)
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: float = INF
	for t_v: Variant in world.road_graph.extras.historic.keys():
		var t: Vector2i = t_v as Vector2i
		var d: float = Vector2(float(t.x), float(t.y)).distance_to(center)
		if d < best_d:
			best_d = d
			best = t
	return best


static func is_historic_rail(world: SimWorld, tile: Vector2i) -> bool:
	return world != null and world.transit != null and world.transit.is_historic_rail(tile)


static func historic_problem(world: SimWorld, tile: Vector2i) -> String:
	if is_historic_highway(world, tile):
		return HISTORIC_HIGHWAY_MSG
	if is_historic_rail(world, tile):
		return HISTORIC_RAIL_MSG
	return ""


static func historic_rect_problem(world: SimWorld, rect: Rect2i) -> String:
	if world == null:
		return ""
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, world.width, world.height))
	if not clipped.has_area():
		return ""
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			var msg: String = historic_problem(world, Vector2i(x, y))
			if not msg.is_empty():
				return msg
	return ""


## Places the starting historic highway and historic railway on a new empty map. Idempotent and free.
static func setup(world: SimWorld) -> Dictionary:
	if world == null:
		return {}
	if not world.road_graph.extras.historic.is_empty() and not world.transit.historic_rail.is_empty():
		return {}
	var funds_before: int = world.funds
	var founded_before: bool = world.wide.founded

	var town_site: Vector2i = pick_town_site(world)
	var hw_pick: Dictionary = pick_best_edge_entry(world, town_site, {})
	var hw_side: String = str(hw_pick["side"])
	var hw_start: Vector2i = hw_pick["tile"] as Vector2i
	var hw_path: Array[Vector2i] = route_corridor(world, hw_start, town_site, {})
	place_highway_corridor(world, hw_path, true)

	var forbidden: Dictionary = {}
	for t: Vector2i in hw_path:
		forbidden[t] = true
	var rail_target: Vector2i = _pick_rail_target(world, town_site, forbidden)
	var rail_pick: Dictionary = _pick_rail_entry(world, hw_side, hw_start, rail_target, forbidden)
	var rail_side: String = str(rail_pick["side"])
	var rail_start: Vector2i = rail_pick["tile"] as Vector2i
	var rail_path: Array[Vector2i] = route_corridor(world, rail_start, rail_target, forbidden)
	if rail_path.size() >= 2:
		for t: Vector2i in rail_path:
			world.wide.set_forest(t, false)
		world.transit.add_external_rail(rail_side, rail_path, true)

	world.funds = funds_before
	world.wide.founded = founded_before
	return {
		"town_site": town_site,
		"highway_side": hw_side,
		"highway": hw_path,
		"rail_side": rail_side,
		"rail": rail_path,
	}


## Region starts use the same paths the region preview can request. Only call
## this for newly created plots, never when opening an existing saved city.
static func setup_region(world: SimWorld, land: RegionLand, origin: Vector2i) -> Dictionary:
	if world == null or not world.road_graph.road_tiles.is_empty() or not world.transit.historic_rail.is_empty():
		return {}
	if land.version == RegionLand.NATURAL_VERSION:
		return setup_natural(world, land, origin)
	var plan: Dictionary = RegionCorridors.plan(land, origin, Vector2i(world.width, world.height))
	var highways: Array = plan["highways"]
	var rails: Array = plan["rails"]
	if highways.is_empty() or rails.is_empty():
		# An isolated plot without a dry shared entrance keeps the existing
		# local starter. Do not advertise it as a regional through-route.
		return setup(world)
	var funds_before: int = world.funds
	var founded_before: bool = world.wide.founded
	for path: Array[Vector2i] in highways:
		place_highway_corridor(world, path, true)
	for path: Array[Vector2i] in rails:
		for t: Vector2i in path:
			world.wide.set_forest(t, false)
		# External rails are stored edge-first for the existing border tools.
		# Split a through-track at its midpoint so both entrances are real
		# and rendering covers the complete path without drawing it twice.
		var first: String = _region_rail_side(path.front(), world.height)
		var last: String = _region_rail_side(path.back(), world.height)
		if not first.is_empty() and not last.is_empty() and first != last:
			var mid: int = path.size() / 2
			var a: Array[Vector2i] = path.slice(0, mid + 1)
			var b: Array[Vector2i] = path.slice(mid)
			b.reverse()
			world.transit.add_external_rail(first, a, true)
			world.transit.add_external_rail(last, b, true)
		elif not last.is_empty() and first.is_empty():
			var reversed: Array[Vector2i] = path.duplicate()
			reversed.reverse()
			world.transit.add_external_rail(last, reversed, true)
		else:
			world.transit.add_external_rail(first, path, true)
	world.funds = funds_before
	world.wide.founded = founded_before
	return plan


## A city on the random region gets exactly the forest, highways and railways the region map shows on its land.
static func setup_natural(world: SimWorld, land: RegionLand, origin: Vector2i) -> Dictionary:
	var natural: RegionNatural = RegionNatural.of(land.region_seed)
	var funds_before: int = world.funds
	var founded_before: bool = world.wide.founded
	for y: int in range(world.height):
		for x: int in range(world.width):
			if not world.terrain.is_water_tile(x, y) and natural.forest_at(origin.x + x + 0.5, origin.y + y + 0.5):
				world.wide.set_forest(Vector2i(x, y), true)
	var laid: Dictionary = lay_natural_routes(world, natural, origin)
	world.funds = funds_before
	world.wide.founded = founded_before
	return laid


## The region's highways and railways across the whole city map, which starts at `origin`.
static func lay_natural_routes(world: SimWorld, natural: RegionNatural, origin: Vector2i) -> Dictionary:
	var highways: Array[Array] = []
	var rails: Array[Array] = []
	for piece: Dictionary in natural.tile_paths(Rect2i(origin, Vector2i(world.width, world.height))):
		var path: Array[Vector2i] = piece["path"]
		if str(piece["kind"]) == "road":
			# Highway that is already there keeps its ramps, where the city's streets join it.
			var kept: Dictionary = {}
			for t: Vector2i in path:
				if world.road_graph.extras.historic.has(t):
					kept[t] = world.road_graph.extras.levels.get(t, RoadGraph.LEVEL_GROUND)
			var bores: Dictionary = {}
			for t: Vector2i in path:
				if natural.bore_at("road", Vector2(origin + t) + Vector2(0.5, 0.5)):
					bores[t] = true
			place_highway_corridor(world, path, true, bores)
			for t: Vector2i in kept:
				if int(kept[t]) == RoadGraph.LEVEL_GROUND:
					if world.road_graph.get_level(t) == RoadGraph.LEVEL_BRIDGE or not bores.is_empty():
						continue
					world.road_graph.extras.levels.erase(t)
				else:
					world.road_graph.extras.levels[t] = kept[t]
			if not kept.is_empty():
				world.road_graph.rebuild_graph()
				world.neighbours.refresh_connections(world)
			# Tiles step like a staircase; the road is drawn along the map's own curve.
			var bends: PackedVector2Array = _onto_route(natural, "road", path, origin)
			for i: int in range(path.size()):
				world.road_graph.extras.line[path[i]] = bends[i]
			highways.append(path)
		else:
			for t: Vector2i in path:
				world.wide.set_forest(t, false)
			var side: String = _region_rail_side(path.front(), world.height)
			if side.is_empty():
				side = "west" if path.front().x == 0 else "east"
			world.transit.add_external_rail(side, path, true)
			world.transit.external_rails.back()["offsets"] = _onto_route(natural, "rail", path, origin)
			var bore: PackedByteArray = PackedByteArray()
			for t: Vector2i in path:
				bore.append(1 if natural.bore_at("rail", Vector2(origin + t) + Vector2(0.5, 0.5)) else 0)
			world.transit.external_rails.back()["bore"] = bore
			rails.append(path)
	return {"highways": highways, "rails": rails}


## For each tile, how far (in tiles) its middle lies from the nearest point of the region's route of that kind.
static func _onto_route(natural: RegionNatural, kind: String, path: Array[Vector2i], origin: Vector2i) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for t: Vector2i in path:
		var middle: Vector2 = Vector2(origin + t) + Vector2(0.5, 0.5)
		var best: Vector2 = middle
		var best_d: float = 9.0
		for r: Dictionary in natural.routes:
			if str(r["kind"]) != kind:
				continue
			var pts: PackedVector2Array = r["pts"]
			for i: int in range(pts.size() - 1):
				var p: Vector2 = Geometry2D.get_closest_point_to_segment(middle, pts[i], pts[i + 1])
				if middle.distance_squared_to(p) < best_d:
					best_d = middle.distance_squared_to(p)
					best = p
		out.append(best - middle)
	return out


static func _region_rail_side(tile: Vector2i, height: int) -> String:
	if tile.y == 0:
		return "north"
	return "south" if tile.y == height - 1 else ""


## Picks a flat, dry, buildable site near the middle of the map for the first town.
static func pick_town_site(world: SimWorld) -> Vector2i:
	var w: int = world.width
	var h: int = world.height
	var center: Vector2 = Vector2(float(w) * 0.5, float(h) * 0.5)
	var margin_x: int = clampi(w / 6, 3, 24)
	var margin_y: int = clampi(h / 6, 3, 24)
	var step: int = maxi(1, mini(w, h) / 24)
	var best: Vector2i = Vector2i(w / 2, h / 2)
	var best_score: float = -INF

	for y: int in range(margin_y, h - margin_y, step):
		for x: int in range(margin_x, w - margin_x, step):
			if world.terrain.is_water_tile(x, y):
				continue
			var score: float = _site_score(world, x, y, center)
			if score > best_score:
				best_score = score
				best = Vector2i(x, y)

	if best_score > -INF:
		return best
	# Fallback: scan full map inside a small edge margin for any dry tile.
	var m: int = mini(3, mini(w, h) / 4)
	for y: int in range(m, h - m, maxi(1, step / 2)):
		for x: int in range(m, w - m, maxi(1, step / 2)):
			if not world.terrain.is_water_tile(x, y):
				var score: float = _site_score(world, x, y, center)
				if score > best_score:
					best_score = score
					best = Vector2i(x, y)
	return best


static func _site_score(world: SimWorld, cx: int, cy: int, center: Vector2) -> float:
	var buildable: int = 0
	var dry: int = 0
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var tx: int = cx + dx
			var ty: int = cy + dy
			if not world.terrain.in_tile_bounds(tx, ty):
				continue
			if not world.terrain.is_water_tile(tx, ty):
				dry += 1
				if not world.terrain.is_too_steep(tx, ty):
					buildable += 1
	var dist: float = Vector2(float(cx), float(cy)).distance_to(center) / maxf(1.0, float(maxi(world.width, world.height)))
	var slope: float = _tile_slope(world.terrain, cx, cy)
	var steep_pen: float = 12.0 if world.terrain.is_too_steep(cx, cy) else 0.0
	return float(buildable) * 3.0 + float(dry) * 0.5 - dist * 10.0 - slope * 1.5 - steep_pen


## Picks the best edge tile on a specific side ("north", "east", "south", "west") to enter toward `target`.
static func pick_edge_entry_on_side(world: SimWorld, side: String, target: Vector2i, avoid: Dictionary = {}) -> Vector2i:
	var w: int = world.width
	var h: int = world.height
	var margin: int = mini(EDGE_MARGIN, mini(w, h) / 5)
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: float = INF
	var count: int = w if (side == "north" or side == "south") else h
	for i: int in range(margin, maxi(margin + 1, count - margin)):
		var t: Vector2i
		match side:
			"north":
				t = Vector2i(i, 0)
			"south":
				t = Vector2i(i, h - 1)
			"west":
				t = Vector2i(0, i)
			_:
				t = Vector2i(w - 1, i)
		if avoid.has(t):
			continue
		var water_pen: float = _shore_penalty(world.terrain, t, 90.0, 35.0)
		var steep_pen: float = 15.0 if world.terrain.is_too_steep(t.x, t.y) else 0.0
		var dist: float = float(absi(t.x - target.x) + absi(t.y - target.y))
		var score: float = dist + water_pen + steep_pen + _tile_slope(world.terrain, t.x, t.y) * 2.0
		if score < best_score:
			best_score = score
			best = t
	if best.x < 0:
		match side:
			"north":
				best = Vector2i(clampi(target.x, 1, w - 2), 0)
			"south":
				best = Vector2i(clampi(target.x, 1, w - 2), h - 1)
			"west":
				best = Vector2i(0, clampi(target.y, 1, h - 2))
			_:
				best = Vector2i(w - 1, clampi(target.y, 1, h - 2))
	return best


static func pick_best_edge_entry(world: SimWorld, target: Vector2i, avoid: Dictionary = {}) -> Dictionary:
	var best_side: String = "west"
	var best_tile: Vector2i = Vector2i(0, target.y)
	var best_score: float = INF
	for side: String in NeighbourSystem.SIDES:
		var t: Vector2i = pick_edge_entry_on_side(world, side, target, avoid)
		var water_pen: float = _shore_penalty(world.terrain, t, 90.0, 35.0)
		var steep_pen: float = 12.0 if world.terrain.is_too_steep(t.x, t.y) else 0.0
		var score: float = float(absi(t.x - target.x) + absi(t.y - target.y)) + water_pen + steep_pen
		if score < best_score:
			best_score = score
			best_side = side
			best_tile = t
	return {"side": best_side, "tile": best_tile}


static func _pick_rail_target(world: SimWorld, town_site: Vector2i, forbidden: Dictionary) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: float = -INF
	for r: int in range(TOWN_RAIL_OFFSET, TOWN_RAIL_OFFSET + 6):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var t: Vector2i = town_site + Vector2i(dx, dy)
				if not world.terrain.in_tile_bounds(t.x, t.y) or forbidden.has(t):
					continue
				if t.x <= 2 or t.x >= world.width - 3 or t.y <= 2 or t.y >= world.height - 3:
					continue
				if world.terrain.is_water_tile(t.x, t.y):
					continue
				var score: float = -float(absi(dx) + absi(dy)) - _tile_slope(world.terrain, t.x, t.y) * 2.0
				if world.terrain.is_too_steep(t.x, t.y):
					score -= 10.0
				if score > best_score:
					best_score = score
					best = t
		if best.x >= 0:
			return best
	# Fallback: any non-forbidden in-bounds tile near town_site.
	for r: int in range(2, 10):
		for d: Vector2i in DIRS:
			var t: Vector2i = town_site + d * r
			if world.terrain.in_tile_bounds(t.x, t.y) and not forbidden.has(t):
				return t
	return town_site


static func _pick_rail_entry(world: SimWorld, hw_side: String, hw_start: Vector2i, rail_target: Vector2i, forbidden: Dictionary) -> Dictionary:
	var avoid: Dictionary = forbidden.duplicate()
	# Keep railway entry clearly separated from the highway entry.
	for dy: int in range(-RAIL_SEPARATION, RAIL_SEPARATION + 1):
		for dx: int in range(-RAIL_SEPARATION, RAIL_SEPARATION + 1):
			avoid[hw_start + Vector2i(dx, dy)] = true
	var same_tile: Vector2i = pick_edge_entry_on_side(world, hw_side, rail_target, avoid)
	if not avoid.has(same_tile) and not world.terrain.is_water_tile(same_tile.x, same_tile.y):
		return {"side": hw_side, "tile": same_tile}
	return pick_best_edge_entry(world, rail_target, avoid)


## Routes a 4-connected corridor from `start` to `goal` that follows gentle land, avoids `forbidden` tiles, and crosses water when needed.
static func route_corridor(world: SimWorld, start: Vector2i, goal: Vector2i, forbidden: Dictionary = {}) -> Array[Vector2i]:
	var w: int = world.width
	var h: int = world.height
	if not world.terrain.in_tile_bounds(start.x, start.y) or not world.terrain.in_tile_bounds(goal.x, goal.y):
		return []
	if forbidden.has(start) or forbidden.has(goal):
		return []
	if start == goal:
		return [start]

	var total: int = w * h
	var g_cost: PackedFloat32Array = PackedFloat32Array()
	g_cost.resize(total)
	g_cost.fill(INF)
	var came_from: PackedInt32Array = PackedInt32Array()
	came_from.resize(total)
	came_from.fill(-1)
	var came_dir: PackedInt32Array = PackedInt32Array()
	came_dir.resize(total)
	came_dir.fill(-1)

	var start_idx: int = start.y * w + start.x
	var goal_idx: int = goal.y * w + goal.x
	g_cost[start_idx] = 0.0
	var open: MinHeap = MinHeap.new()
	open.push(float(absi(start.x - goal.x) + absi(start.y - goal.y)), start_idx)

	var found: bool = false
	while not open.is_empty():
		var cur_f: float = open.peek_key()
		var cur: int = int(open.pop())
		if cur == goal_idx:
			found = true
			break
		var cx: int = cur % w
		var cy: int = cur / w
		var cur_g: float = g_cost[cur]
		if cur_f > cur_g + float(absi(cx - goal.x) + absi(cy - goal.y)) + 0.001:
			continue
		var prev_d: int = came_dir[cur]
		var h_cur: float = world.terrain.get_tile_height(cx, cy)
		for d_idx: int in range(4):
			var d: Vector2i = DIRS[d_idx]
			var nx: int = cx + d.x
			var ny: int = cy + d.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var nt: Vector2i = Vector2i(nx, ny)
			if forbidden.has(nt) and nt != goal:
				continue
			var step_cost: float = _step_cost(world, cx, cy, h_cur, nx, ny, prev_d, d_idx)
			var next_idx: int = ny * w + nx
			var ng: float = cur_g + step_cost
			if ng < g_cost[next_idx]:
				g_cost[next_idx] = ng
				came_from[next_idx] = cur
				came_dir[next_idx] = d_idx
				var heur: float = float(absi(nx - goal.x) + absi(ny - goal.y))
				open.push(ng + heur, next_idx)

	if not found:
		return [] # Never cut through a forbidden corridor when no legal path exists.

	var rev: Array[Vector2i] = []
	var idx: int = goal_idx
	while idx >= 0:
		rev.append(Vector2i(idx % w, idx / w))
		if idx == start_idx:
			break
		idx = came_from[idx]
	rev.reverse()
	return rev


static func _step_cost(world: SimWorld, _cx: int, _cy: int, h_cur: float, nx: int, ny: int, prev_d: int, d_idx: int) -> float:
	var cost: float = 1.0
	if prev_d >= 0 and prev_d != d_idx:
		cost += TURN_PENALTY
	if world.terrain.is_water_tile(nx, ny):
		cost += WATER_STEP_COST
	else:
		var h_next: float = world.terrain.get_tile_height(nx, ny)
		var dh: float = absf(h_next - h_cur)
		var slope: float = _tile_slope(world.terrain, nx, ny)
		cost += dh * 1.4 + slope * 0.9
		if h_next < world.terrain.sea_level + SHORE_HEIGHT:
			cost += SHORE_STEP_COST
		if slope > RoadGraph.MAX_ROAD_SLOPE or dh > RoadGraph.MAX_ROAD_SLOPE:
			cost += 12.0
		elif world.terrain.is_too_steep(nx, ny):
			cost += 4.0
	return cost


## Lays a highway corridor into `world.road_graph` directly: follows the land, uses bridges over water, and marks tiles historic if requested.
## `bores` holds the tiles where the highway goes through a mountain.
static func place_highway_corridor(world: SimWorld, path: Array[Vector2i], mark_historic: bool = true, bores: Dictionary = {}) -> void:
	if path.is_empty():
		return
	var rg: RoadGraph = world.road_graph
	var def: Dictionary = rg.get_road_def("highway")
	var type_id: int = int(def.get("id", 4))

	# Mark water tiles as bridges, with ramps on adjacent dry bank tiles when available.
	var levels: PackedInt32Array = PackedInt32Array()
	levels.resize(path.size())
	levels.fill(RoadGraph.LEVEL_GROUND)
	for i: int in range(path.size()):
		var t: Vector2i = path[i]
		if world.terrain.is_water_tile(t.x, t.y):
			levels[i] = RoadGraph.LEVEL_BRIDGE
	for i: int in range(path.size()):
		if levels[i] == RoadGraph.LEVEL_GROUND:
			var next_is_bridge: bool = (i > 0 and levels[i - 1] == RoadGraph.LEVEL_BRIDGE) or (i + 1 < path.size() and levels[i + 1] == RoadGraph.LEVEL_BRIDGE)
			if next_is_bridge:
				levels[i] = RoadGraph.LEVEL_RAMP

	# Into a tunnel through a mountain, with a ramp at each mouth so that traffic can pass.
	for i: int in range(path.size()):
		if bores.has(path[i]) and levels[i] == RoadGraph.LEVEL_GROUND:
			levels[i] = RoadGraph.LEVEL_TUNNEL
	for i: int in range(path.size()):
		if levels[i] == RoadGraph.LEVEL_GROUND:
			if (i > 0 and levels[i - 1] == RoadGraph.LEVEL_TUNNEL) or (i + 1 < path.size() and levels[i + 1] == RoadGraph.LEVEL_TUNNEL):
				levels[i] = RoadGraph.LEVEL_RAMP

	# Gently smooth steep dry tiles along the highway bed so it follows the land cleanly.
	_grade_dry_bed(world, path, levels)

	for i: int in range(path.size()):
		var t: Vector2i = path[i]
		world.wide.set_forest(t, false)
		rg.road_tiles[t] = "highway"
		rg.tile_layer.set_value(t.x, t.y, float(type_id))
		if levels[i] != RoadGraph.LEVEL_GROUND:
			rg.extras.levels[t] = levels[i]
		else:
			rg.extras.levels.erase(t)
		if mark_historic:
			rg.extras.historic[t] = true
		if int(world.zone_layer.get_value(t.x, t.y)) != Zones.Type.NONE:
			world.zone_layer.set_value(t.x, t.y, float(Zones.Type.NONE))

	rg.rebuild_graph()
	world.neighbours.refresh_connections(world)
	world.road_tiles_changed.emit(path)
	world.traffic.dirty = true


static func _grade_dry_bed(world: SimWorld, path: Array[Vector2i], levels: PackedInt32Array) -> void:
	var terrain: TerrainMap = world.terrain
	var stride: int = terrain.width + 1
	var changed_any: bool = false
	for i: int in range(path.size()):
		if levels[i] == RoadGraph.LEVEL_BRIDGE or levels[i] == RoadGraph.LEVEL_TUNNEL:
			continue
		var t: Vector2i = path[i]
		if _tile_slope(terrain, t.x, t.y) <= RoadGraph.MAX_ROAD_SLOPE:
			continue
		var avg: float = maxf(terrain.sea_level + 0.5, terrain.get_tile_height(t.x, t.y))
		for oy: int in range(2):
			for ox: int in range(2):
				var cx: int = t.x + ox
				var cy: int = t.y + oy
				# Keep the shared edges of aligned plots exact; standalone maps retain the original anchor.
				if (cx == 0 and cy == 0) or (world.wide.land_from_region and (cx == 0 or cy == 0 or cx == terrain.width or cy == terrain.height)):
					continue
				terrain.heights[cy * stride + cx] = avg
				changed_any = true
	if changed_any:
		world.wide.terrain_changed.emit(Rect2i(0, 0, world.width, world.height))


static func _shore_penalty(terrain: TerrainMap, tile: Vector2i, water_cost: float, shore_cost: float) -> float:
	if terrain.is_water_tile(tile.x, tile.y):
		return water_cost
	return shore_cost if terrain.get_tile_height(tile.x, tile.y) < terrain.sea_level + SHORE_HEIGHT else 0.0


static func _tile_slope(terrain: TerrainMap, tx: int, ty: int) -> float:
	var h00: float = terrain.get_corner_height(tx, ty)
	var h10: float = terrain.get_corner_height(tx + 1, ty)
	var h01: float = terrain.get_corner_height(tx, ty + 1)
	var h11: float = terrain.get_corner_height(tx + 1, ty + 1)
	return maxf(maxf(h00, h10), maxf(h01, h11)) - minf(minf(h00, h10), minf(h01, h11))
