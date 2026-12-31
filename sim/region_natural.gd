class_name RegionNatural
extends RefCounted
## The random region of the menu map (docs/design/region-map): a sea on the west, south or east, mountains, rivers, city lands
## of different sizes and shapes, and highways and railways that curve between them. Everything is a pure function of the
## region seed, so the region map and the city on a plot are cut from the very same land, rivers and routes. Pure simulation.

const TILES: int = RegionLayout.TILES
const CELL: int = RegionLayout.CELL_TILES
const CELLS: int = RegionLayout.CELLS
## Coarse grid the routes are found on, in tiles, and the fine grid of distances to them.
const STEP: int = 16
const ROUTE_N: int = TILES / STEP
const FINE: int = 4
const FINE_N: int = TILES / FINE + 1
const FAR: float = 999.0

const WEST: int = 0
const SOUTH: int = 1
const EAST: int = 2

## Sizes of the city lands in cells of 128 tiles, largest first.
const SIZES: Array[Vector2i] = [Vector2i(3, 3), Vector2i(3, 2), Vector2i(2, 3), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 2), Vector2i(2, 1), Vector2i(1, 2), Vector2i(1, 1)]

var seed_value: int
var coast: int
## [{"rect": Rect2i in cells, "poly": PackedVector2Array in region tiles}]
var plots: Array[Dictionary] = []
var rivers: Array[PackedVector2Array] = []
var lakes: Array[Vector3] = []
## [{"kind": "road"|"rail", "pts": PackedVector2Array, "plot": -1 or the plot this exit belongs to}]
var routes: Array[Dictionary] = []

var _hills: FastNoiseLite
var _roll: FastNoiseLite
var _ridge: FastNoiseLite
var _shore: FastNoiseLite
var _forest: FastNoiseLite
var _bend: FastNoiseLite
var _river_d: PackedFloat32Array
var _road_d: PackedFloat32Array
var _rects: Array[Rect2] = []
var _extra: PackedFloat32Array

static var _cache: Dictionary = {}


static func of(p_seed: int) -> RegionNatural:
	if not _cache.has(p_seed):
		if _cache.size() > 3:
			_cache.clear()
		_cache[p_seed] = RegionNatural.new(p_seed)
	return _cache[p_seed] as RegionNatural


static func coast_for_seed(p_seed: int) -> int:
	return posmod(p_seed, 3)


func _init(p_seed: int) -> void:
	seed_value = p_seed
	coast = coast_for_seed(p_seed)
	_hills = LandGen._noise(p_seed + 3, 0.0050, 3)
	_roll = LandGen._noise(p_seed + 13, 0.0042, 3)
	_ridge = LandGen._noise(p_seed + 41, 0.0038, 3)
	_shore = LandGen._noise(p_seed + 7, 0.0040, 4)
	_forest = LandGen._noise(p_seed + 23, 0.0065, 3)
	_bend = LandGen._noise(p_seed + 61, 0.0060, 2)
	_river_d = PackedFloat32Array()
	_river_d.resize(FINE_N * FINE_N)
	_river_d.fill(FAR)
	_road_d = _river_d.duplicate()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = p_seed * 6151 + 17
	_place_plots(rng)
	_make_rivers(rng)
	_make_lakes(rng)
	_make_routes(rng)


# ---------------------------------------------------------------------------------------------------------------- plots

func _place_plots(rng: RandomNumberGenerator) -> void:
	# The sea and the mountains keep a margin of cells; a few whole tries until every land has found room.
	var lo: Vector2i = Vector2i(2 if coast == WEST else 1, 2)
	var hi: Vector2i = Vector2i(CELLS - (2 if coast == EAST else 1), CELLS - (2 if coast == SOUTH else 1))
	var rects: Array[Rect2i] = []
	for attempt: int in range(60):
		rects.clear()
		for size: Vector2i in SIZES:
			for _i: int in range(300):
				var at: Vector2i = Vector2i(rng.randi_range(lo.x, hi.x - size.x), rng.randi_range(lo.y, hi.y - size.y))
				var r: Rect2i = Rect2i(at, size)
				var clear: bool = true
				for other: Rect2i in rects:
					if other.grow(1).intersects(r):
						clear = false
						break
				if clear:
					rects.append(r)
					break
		if rects.size() == SIZES.size():
			break
	for r: Rect2i in rects:
		var px: Rect2 = Rect2(Vector2(r.position * CELL), Vector2(r.size * CELL))
		_rects.append(px)
		plots.append({"rect": r, "poly": _outline(px, rng)})


## An irregular outline inside the rectangle: corners cut by different amounts and sides that bend in.
static func _outline(r: Rect2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var m: float = minf(r.size.x, r.size.y)
	var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var out: PackedVector2Array = PackedVector2Array()
	for k: int in range(4):
		var here: Vector2 = corners[k]
		var prev: Vector2 = corners[(k + 3) % 4]
		var next: Vector2 = corners[(k + 1) % 4]
		var inward: Vector2 = (next - here).normalized().orthogonal()
		if inward.dot(r.get_center() - here) < 0.0:
			inward = -inward
		out.append(here.move_toward(prev, m * rng.randf_range(0.06, 0.34)))
		out.append(here.move_toward(next, m * rng.randf_range(0.06, 0.34)))
		out.append(here.lerp(next, rng.randf_range(0.4, 0.6)) + inward * m * rng.randf_range(0.0, 0.09))
	return out


# --------------------------------------------------------------------------------------------------------------- routes

func _grid() -> AStarGrid2D:
	var grid: AStarGrid2D = AStarGrid2D.new()
	grid.region = Rect2i(0, 0, ROUTE_N, ROUTE_N)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	return grid


func _base_weight(cx: int, cy: int) -> float:
	var p: Vector2 = Vector2(cx + 0.5, cy + 0.5) * STEP
	var w: float = 1.0 + 2.0 * smoothstep(-0.15, 0.45, _bend.get_noise_2d(p.x, p.y))
	if shore_distance(p.x, p.y) < 40.0:
		w += 60.0
	w += 30.0 * _mountain(p.x, p.y)
	return w


static func _cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x) / STEP, 0, ROUTE_N - 1), clampi(int(p.y) / STEP, 0, ROUTE_N - 1))


## A route on the coarse grid between two places, smoothed into curves with a point every few tiles.
func _find(grid: AStarGrid2D, a: Vector2, b: Vector2, via: Vector2 = Vector2.INF) -> PackedVector2Array:
	var cells: Array[Vector2i] = grid.get_id_path(_cell_of(a), _cell_of(b if via == Vector2.INF else via))
	if via != Vector2.INF:
		cells.append_array(grid.get_id_path(_cell_of(via), _cell_of(b)).slice(1))
	if cells.size() < 2:
		return PackedVector2Array()
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(a)
	for i: int in range(3, cells.size() - 2, 4):
		pts.append((Vector2(cells[i]) + Vector2(0.5, 0.5)) * STEP)
	pts.append(b)
	return _resample(_chaikin(pts, 4), float(FINE))


## A route that goes by each of the places on its way.
func _find_past(grid: AStarGrid2D, a: Vector2, past: PackedVector2Array, b: Vector2) -> PackedVector2Array:
	var legs: PackedVector2Array = past.duplicate()
	legs.append(b)
	var cells: Array[Vector2i] = [_cell_of(a)]
	var keep: Dictionary = {}
	for leg: Vector2 in legs:
		for c: Vector2i in grid.get_id_path(cells.back(), _cell_of(leg)).slice(1):
			var seen: int = cells.find(c)
			if seen >= 0 and cells.size() - seen < 4:
				cells = cells.slice(0, seen + 1) # no running out and back
			else:
				cells.append(c)
		keep[cells.back()] = true
	if cells.size() < 2:
		return PackedVector2Array()
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(a)
	var since: int = 0
	for i: int in range(1, cells.size() - 1):
		since += 1
		if keep.has(cells[i]) or since >= 4:
			pts.append((Vector2(cells[i]) + Vector2(0.5, 0.5)) * STEP)
			since = 0
	pts.append(b)
	return _resample(_chaikin(pts, 4), float(FINE))


## Where each main route has to pass so that every land has a highway and a railway running through it: a spot just inside
## one side of the land, on the route of that kind that runs nearest to it, in the order they come. The railway takes
## another side than the highway, and nothing stops in open country: the main lines run from one map edge to another.
func _stops(plan: Array) -> Array[PackedVector2Array]:
	var picked: Array[Array] = []
	for _n: int in range(plan.size()):
		picked.append([])
	var highway_side: Dictionary = {} # land -> the way its highway lies, so the railway takes another side
	for kind: String in ["road", "rail"]:
		for i: int in range(_rects.size()):
			var rect: Rect2 = _rects[i]
			var best: int = -1
			var near: Vector2 = Vector2.ZERO
			var best_d: float = INF
			for n: int in range(plan.size()):
				if str(plan[n][0]) != kind:
					continue
				var p: Vector2 = Geometry2D.get_closest_point_to_segment(rect.get_center(), plan[n][1], plan[n][2])
				var d: float = p.distance_to(rect.get_center()) + 90.0 * float(picked[n].size())
				if d < best_d:
					best_d = d
					best = n
					near = p
			# The side of the land that faces the route, or the nearest other side that is dry and clear. Highways and
			# railways keep to slightly different places so that they do not lie on top of each other.
			var off: float = -28.0 if kind == "road" else -40.0
			var slide: float = -0.18 if kind == "road" else 0.18
			var spots: Array[Vector2] = [
				Vector2(rect.position.x - off, rect.get_center().y + rect.size.y * slide), Vector2(rect.end.x + off, rect.get_center().y + rect.size.y * slide),
				Vector2(rect.get_center().x + rect.size.x * slide, rect.position.y - off), Vector2(rect.get_center().x + rect.size.x * slide, rect.end.y + off)]
			spots.sort_custom(func(u: Vector2, v: Vector2) -> bool: return u.distance_squared_to(near) < v.distance_squared_to(near))
			for spot: Vector2 in spots:
				var from: Vector2 = spot - rect.get_center()
				var side: Vector2 = Vector2(signf(from.x), 0.0) if absf(from.x) / rect.size.x > absf(from.y) / rect.size.y else Vector2(0.0, signf(from.y))
				if kind == "rail" and highway_side.get(i, Vector2.ZERO) == side:
					continue
				if shore_distance(spot.x, spot.y) < 24.0 or spot.x < 24.0 or spot.y < 24.0 or spot.x > TILES - 24.0 or spot.y > TILES - 24.0:
					continue
				if lakes.any(func(l: Vector3) -> bool: return spot.distance_to(Vector2(l.x, l.y)) < l.z + 20.0):
					continue
				# Two places along that side, so the line runs through the land instead of going in and coming back.
				var lie: Vector2 = side.orthogonal()
				var reach: float = minf(rect.size.x, rect.size.y) * 0.3
				picked[best].append(spot - lie * reach)
				picked[best].append(spot + lie * reach)
				if kind == "road":
					highway_side[i] = side
				break
	var out: Array[PackedVector2Array] = []
	for n: int in range(plan.size()):
		var a: Vector2 = plan[n][1]
		var along: Vector2 = (plan[n][2] as Vector2) - a
			# Keep each pair together, whichever way round the route meets it.
		var pairs: Array[Array] = []
		for k: int in range(0, picked[n].size(), 2):
			var u: Vector2 = picked[n][k]
			var v: Vector2 = picked[n][k + 1]
			pairs.append([u, v] if (u - a).dot(along) <= (v - a).dot(along) else [v, u])
		pairs.sort_custom(func(x: Array, y: Array) -> bool: return ((x[0] + x[1]) * 0.5 - a).dot(along) < ((y[0] + y[1]) * 0.5 - a).dot(along))
		var line: PackedVector2Array = PackedVector2Array()
		for pair: Array in pairs:
			line.append(pair[0])
			line.append(pair[1])
		out.append(line)
	return out


## Rivers are crossed due north-south or east-west, so that a city draws a straight bridge and not a flight of steps.
func _square_crossings(pts: PackedVector2Array) -> PackedVector2Array:
	const EASE: int = 12 # points on each bank over which the line swings into the crossing
	var out: PackedVector2Array = pts.duplicate()
	var i: int = 0
	while i < pts.size():
		if _sample(_river_d, pts[i].x, pts[i].y) >= 6.0:
			i += 1
			continue
		var first: int = maxi(0, i - 2)
		while i < pts.size() and _sample(_river_d, pts[i].x, pts[i].y) < 6.0:
			i += 1
		var last: int = mini(pts.size() - 1, i + 1)
		var over: Vector2 = pts[last] - pts[first]
		var axis: int = 0 if absf(over.x) >= absf(over.y) else 1
		var hold: float = floorf((pts[first][1 - axis] + pts[last][1 - axis]) * 0.5) + 0.5
		for k: int in range(maxi(1, first - EASE), mini(pts.size() - 1, last + EASE + 1)):
			var away: int = maxi(maxi(first - k, k - last), 0)
			var share: float = smoothstep(0.0, 1.0, 1.0 - float(away) / float(EASE))
			var p: Vector2 = out[k]
			p[1 - axis] = lerpf(p[1 - axis], hold, share)
			out[k] = p
	return out


## A land that a main line passes by gets a side line: it leaves the main line, runs along one side of the land and
## joins the main line again further on.
func _serve_missed_lands(grid: AStarGrid2D) -> void:
	var taken: Dictionary = {} # land -> the side its highway side line runs along
	for kind: String in ["road", "rail"]:
		for i: int in range(plots.size()):
			if _served(i, kind):
				continue
			var rect: Rect2 = _rects[i]
			var line: PackedVector2Array = PackedVector2Array()
			var at: int = 0
			var best: float = INF
			for r: Dictionary in routes:
				if str(r["kind"]) != kind:
					continue
				var pts: PackedVector2Array = r["pts"]
				for k: int in range(pts.size()):
					var d: float = pts[k].distance_squared_to(rect.get_center())
					if d < best:
						best = d
						line = pts
						at = k
			if line.is_empty():
				continue
			var from: Vector2 = line[maxi(0, at - 60)]
			var to: Vector2 = line[mini(line.size() - 1, at + 60)]
			var inset: float = 28.0 if kind == "road" else 40.0
			var mid: Vector2 = rect.get_center()
			var spots: Array[Vector2] = [Vector2(rect.position.x + inset, mid.y), Vector2(rect.end.x - inset, mid.y), Vector2(mid.x, rect.position.y + inset), Vector2(mid.x, rect.end.y - inset)]
			spots.sort_custom(func(u: Vector2, v: Vector2) -> bool: return u.distance_squared_to(line[at]) < v.distance_squared_to(line[at]))
			for n: int in range(spots.size()):
				if kind == "rail" and taken.get(i, -1) == _side_of(rect, spots[n]):
					continue
				if shore_distance(spots[n].x, spots[n].y) < 24.0:
					continue
				var lie: Vector2 = (spots[n] - mid).orthogonal().normalized()
				var reach: float = minf(rect.size.x, rect.size.y) * 0.3
				var u: Vector2 = spots[n] - lie * reach
				var v: Vector2 = spots[n] + lie * reach
				if (u - from).dot(to - from) > (v - from).dot(to - from):
					var swap: Vector2 = u
					u = v
					v = swap
				var branch: PackedVector2Array = _find_past(grid, from, PackedVector2Array([u, v]), to)
				if branch.is_empty():
					continue
				routes.append({"kind": kind, "pts": branch, "plot": -1})
				if _served(i, kind):
					_crowd(grid, branch, 8.0)
					if kind == "road":
						taken[i] = _side_of(rect, spots[n])
					break
				routes.pop_back()


func _side_of(rect: Rect2, spot: Vector2) -> int:
	var d: Array[float] = [spot.x - rect.position.x, rect.end.x - spot.x, spot.y - rect.position.y, rect.end.y - spot.y]
	return d.find(d.min())


## True when a line of this kind runs a fair way inside the land.
func _served(plot: int, kind: String) -> bool:
	var poly: PackedVector2Array = plots[plot]["poly"] as PackedVector2Array
	var inside: int = 0
	for r: Dictionary in routes:
		if str(r["kind"]) != kind:
			continue
		for p: Vector2 in r["pts"] as PackedVector2Array:
			if _rects[plot].has_point(p) and Geometry2D.is_point_in_polygon(p, poly):
				inside += 1
	return inside * FINE >= 48


static func _chaikin(pts: PackedVector2Array, times: int) -> PackedVector2Array:
	var cur: PackedVector2Array = pts
	for _t: int in range(times):
		if cur.size() < 3:
			return cur
		var next: PackedVector2Array = PackedVector2Array()
		next.append(cur[0])
		for i: int in range(cur.size() - 1):
			next.append(cur[i].lerp(cur[i + 1], 0.25))
			next.append(cur[i].lerp(cur[i + 1], 0.75))
		next.append(cur[cur.size() - 1])
		cur = next
	return cur


static func _resample(pts: PackedVector2Array, spacing: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	out.append(pts[0])
	var left: float = spacing
	for i: int in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d: float = a.distance_to(b)
		while d >= left:
			a = a.move_toward(b, left)
			out.append(a)
			d -= left
			left = spacing
		left -= d
	out.append(pts[pts.size() - 1])
	return out


func _crowd(grid: AStarGrid2D, pts: PackedVector2Array, extra: float) -> void:
	var done: Dictionary = {}
	for p: Vector2 in pts:
		var c: Vector2i = _cell_of(p)
		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				var n: Vector2i = c + Vector2i(dx, dy)
				if not done.has(n) and grid.is_in_boundsv(n):
					done[n] = true
					grid.set_point_weight_scale(n, grid.get_point_weight_scale(n) + extra)


## Writes the distance to a line (less `half`) into one of the fine grids.
func _stamp(into: PackedFloat32Array, p: Vector2, half: float, reach: float) -> void:
	var r: int = int(ceil((half + reach) / FINE))
	var cx: int = roundi(p.x / FINE)
	var cy: int = roundi(p.y / FINE)
	for y: int in range(maxi(0, cy - r), mini(FINE_N, cy + r + 1)):
		for x: int in range(maxi(0, cx - r), mini(FINE_N, cx + r + 1)):
			var d: float = Vector2(x * FINE, y * FINE).distance_to(p) - half
			if d < into[y * FINE_N + x]:
				into[y * FINE_N + x] = d


## A point on one side of the region, `f` of the way along it.
static func _edge_point(side: String, f: float) -> Vector2:
	var v: float = f * float(TILES)
	var last: float = float(TILES - 1)
	match side:
		"west":
			return Vector2(0.0, v)
		"east":
			return Vector2(last, v)
		"south":
			return Vector2(v, last)
	return Vector2(v, 0.0)


func _make_rivers(rng: RandomNumberGenerator) -> void:
	var grid: AStarGrid2D = _grid()
	for y: int in range(ROUTE_N):
		for x: int in range(ROUTE_N):
			var p: Vector2 = Vector2(x + 0.5, y + 0.5) * STEP
			var w: float = 1.0 + 8.0 * smoothstep(-0.2, 0.4, _bend.get_noise_2d(p.x * 1.7 + 500.0, p.y * 1.7))
			# A river may run into a land but not through the middle of it, where the town starts.
			for r: Rect2 in _rects:
				if r.grow(-minf(r.size.x, r.size.y) * 0.3).has_point(p):
					w += 60.0
					break
			grid.set_point_weight_scale(Vector2i(x, y), w)
	var count: int = 1 + rng.randi() % 2
	var sides: Array[float] = [rng.randf_range(0.2, 0.42), rng.randf_range(0.6, 0.82)]
	if rng.randf() < 0.5:
		sides.reverse()
	var visited: Array[int] = []
	for i: int in range(count):
		var from: Vector2 = _edge_point("north", sides[i])
		var to: Vector2
		match coast:
			WEST:
				to = _edge_point("west", rng.randf_range(0.45, 0.92) if i == 0 else rng.randf_range(0.25, 0.7))
			EAST:
				to = _edge_point("east", rng.randf_range(0.45, 0.92) if i == 0 else rng.randf_range(0.25, 0.7))
			_:
				to = _edge_point("south", clampf(sides[i] + rng.randf_range(-0.2, 0.2), 0.12, 0.88))
		var pts: PackedVector2Array = _find(grid, from, to, _river_visit(from, to, visited) if i == 0 else Vector2.INF)
		if pts.is_empty():
			continue
		rivers.append(pts)
		_crowd(grid, pts, 40.0)
		for k: int in range(pts.size()):
			_stamp(_river_d, pts[k], lerpf(7.0, 15.0, float(k) / float(pts.size())), 36.0)


## The first river runs into one of the roomy lands on its way, so that city has water of its own: a spot inside that
## land, off its middle, on the side the river comes by.
func _river_visit(from: Vector2, to: Vector2, visited: Array[int]) -> Vector2:
	var best: int = -1
	var best_d: float = INF
	for i: int in range(mini(4, _rects.size())):
		var c: Vector2 = _rects[i].get_center()
		var d: float = c.distance_to(Geometry2D.get_closest_point_to_segment(c, from, to))
		if d < best_d and not visited.has(i):
			best_d = d
			best = i
	if best < 0:
		return Vector2.INF
	visited.append(best)
	var rect: Rect2 = _rects[best]
	var near: Vector2 = Geometry2D.get_closest_point_to_segment(rect.get_center(), from, to)
	var off: Vector2 = near - rect.get_center()
	if absf(off.x) / rect.size.x > absf(off.y) / rect.size.y:
		return rect.get_center() + Vector2(signf(off.x) * rect.size.x * 0.36, 0.0)
	return rect.get_center() + Vector2(0.0, signf(off.y if off.y != 0.0 else 1.0) * rect.size.y * 0.36)


func _make_lakes(rng: RandomNumberGenerator) -> void:
	for _i: int in range(200):
		if lakes.size() >= 2:
			return
		var p: Vector2 = Vector2(rng.randf_range(160.0, TILES - 160.0), rng.randf_range(260.0, TILES - 160.0))
		var r: float = rng.randf_range(30.0, 55.0)
		if shore_distance(p.x, p.y) < r + 80.0:
			continue
		if _rects.any(func(rect: Rect2) -> bool: return rect.grow(r + 30.0).has_point(p)):
			continue
		lakes.append(Vector3(p.x, p.y, r))


func _make_routes(rng: RandomNumberGenerator) -> void:
	var grid: AStarGrid2D = _grid()
	for y: int in range(ROUTE_N):
		for x: int in range(ROUTE_N):
			var p: Vector2 = Vector2(x + 0.5, y + 0.5) * STEP
			var w: float = _base_weight(x, y)
			if _sample(_river_d, p.x, p.y) < 14.0:
				w += 9.0 # crossing a river costs a bridge, running along it is not wanted
			for lake: Vector3 in lakes:
				if p.distance_to(Vector2(lake.x, lake.y)) < lake.z + 24.0:
					w += 80.0
			grid.set_point_weight_scale(Vector2i(x, y), w)
	var land: Array[String] = ["west", "north", "east", "south"]
	land.erase(["west", "south", "east"][coast])
	# land[] now holds the three dry sides; the middle one of the list is opposite neither end.
	var a: String = land[0]
	var b: String = land[1]
	var c: String = land[2]
	var plan: Array = [
		["road", _edge_point(a, rng.randf_range(0.25, 0.45)), _edge_point(c, rng.randf_range(0.55, 0.8))],
		["road", _edge_point(b, rng.randf_range(0.3, 0.7)), _edge_point(c if rng.randf() < 0.5 else a, rng.randf_range(0.12, 0.3))],
		["rail", _edge_point(a, rng.randf_range(0.6, 0.82)), _edge_point(c, rng.randf_range(0.18, 0.42))],
		["rail", _edge_point(b, rng.randf_range(0.15, 0.85)), _edge_point(a if rng.randf() < 0.5 else c, rng.randf_range(0.45, 0.6))],
	]
	var stops: Array[PackedVector2Array] = _stops(plan)
	for n: int in range(plan.size()):
		var entry: Array = plan[n]
		var pts: PackedVector2Array = _find_past(grid, entry[1] as Vector2, stops[n], entry[2] as Vector2)
		if pts.is_empty():
			continue
		routes.append({"kind": str(entry[0]), "pts": pts, "plot": -1})
		_crowd(grid, pts, 14.0)
	_serve_missed_lands(grid)
	for r: Dictionary in routes:
		r["pts"] = _square_crossings(r["pts"] as PackedVector2Array)
	for r: Dictionary in routes:
		for p: Vector2 in r["pts"] as PackedVector2Array:
			_stamp(_road_d, p, 0.0, 40.0)


# ---------------------------------------------------------------------------------------------------------------- land

## Tiles inland from the shore; below zero is sea.
func shore_distance(x: float, y: float) -> float:
	var d: float
	var along: float
	match coast:
		WEST:
			d = x
			along = y
		EAST:
			d = float(TILES) - x
			along = y
		_:
			d = float(TILES) - y
			along = x
	return d - 150.0 - _shore.get_noise_2d(along * 0.8, 77.0) * 100.0 - _shore.get_noise_2d(x * 2.6, y * 2.6) * 34.0


## 0 to 1: how much this is mountain country. High in the north, lower hills along the other dry sides.
func _mountain(x: float, y: float) -> float:
	var wob: float = _shore.get_noise_2d(x * 1.3 + 900.0, y * 1.3) * 130.0
	var m: float = 1.0 - smoothstep(40.0, 330.0, y + wob)
	if coast != WEST:
		m = maxf(m, 0.6 * (1.0 - smoothstep(0.0, 210.0, x + wob)))
	if coast != EAST:
		m = maxf(m, 0.6 * (1.0 - smoothstep(0.0, 210.0, float(TILES) - x + wob)))
	return m


static func _sample(grid: PackedFloat32Array, x: float, y: float) -> float:
	var fx: float = clampf(x / FINE, 0.0, float(FINE_N - 1) - 0.001)
	var fy: float = clampf(y / FINE, 0.0, float(FINE_N - 1) - 0.001)
	var i: int = int(fx)
	var j: int = int(fy)
	var u: float = fx - i
	var v: float = fy - j
	var at: int = j * FINE_N + i
	return lerpf(lerpf(grid[at], grid[at + 1], u), lerpf(grid[at + FINE_N], grid[at + FINE_N + 1], u), v)


## 1 on a city land, falling to 0 around it.
func _plot_mask(x: float, y: float) -> float:
	var best: float = 0.0
	for r: Rect2 in _rects:
		var dx: float = maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
		var dy: float = maxf(maxf(r.position.y - y, y - r.end.y), 0.0)
		if dx < 90.0 and dy < 90.0:
			best = maxf(best, 1.0 - smoothstep(6.0, 90.0, sqrt(dx * dx + dy * dy)))
	return best


## Height in metres of the corner at region tile (gx, gy).
func height(gx: int, gy: int) -> float:
	var x: float = float(gx)
	var y: float = float(gy)
	var shore: float = shore_distance(x, y)
	if shore < 0.0:
		return -minf(8.0, 0.8 - shore * 0.09)
	var calm: float = _plot_mask(x, y)
	var n: float = _hills.get_noise_2d(x, y)
	var h: float = 2.0 + n * 1.6
	h += maxf(0.0, _roll.get_noise_2d(x, y) + 0.02) * 42.0 * (1.0 - calm)
	var ridge: float = 1.0 - absf(_ridge.get_noise_2d(x, y))
	h += ridge * ridge * (0.55 + 0.45 * ridge) * 66.0 * _mountain(x, y) * (1.0 - calm)
	h = lerpf(h, 1.7 + n * 0.7, calm)
	h = lerpf(0.5, h, smoothstep(2.0, 46.0, shore))
	var road: float = _sample(_road_d, x, y)
	if road < 34.0:
		h = lerpf(h, clampf(h, 0.9, 2.6), 1.0 - smoothstep(8.0, 34.0, road))
	var river: float = _sample(_river_d, x, y)
	if river <= -5.0:
		return -1.6 - minf(2.4, -river * 0.3)
	var across: float = river
	river = maxf(river, 0.0)
	if river < 34.0:
		h = minf(h, lerpf(0.35, h, smoothstep(0.0, 34.0, river)) if h < 6.0 else lerpf(0.35, h, smoothstep(2.0, 34.0, river)))
	for lake: Vector3 in lakes:
		var d: float = Vector2(x - lake.x, y - lake.y).length() - lake.z - n * 20.0
		if d <= -5.0:
			return -2.5
		if d < 30.0:
			h = minf(h, lerpf(0.35, h, smoothstep(0.0, 30.0, maxf(d, 0.0))))
		# The bed slopes down evenly, so the water's edge is a smooth line and not steps from corner to corner.
		if d < 4.0:
			h = lerpf(-2.5, h, smoothstep(-5.0, 4.0, d))
	if across < 4.0:
		h = lerpf(-1.9, h, smoothstep(-5.0, 4.0, across))
	return h


## Tiles to the nearest river bank, below zero in the water; far away it is only "large".
func river_distance(x: float, y: float) -> float:
	return _sample(_river_d, x, y)


## True where the wild forest stands. The same trees are drawn on the map and planted in the city.
func forest_at(x: float, y: float) -> bool:
	var f: float = _forest.get_noise_2d(x, y)
	if f < 0.17 or _sample(_road_d, x, y) < 7.0 or _sample(_river_d, x, y) < 3.0:
		return false
	# Thinner on the city lands, so there is room to start.
	for i: int in range(plots.size()):
		if _rects[i].has_point(Vector2(x, y)) and Geometry2D.is_point_in_polygon(Vector2(x, y), plots[i]["poly"] as PackedVector2Array):
			return f > 0.38
	return true


## One byte for each tile of the city map on a plot: 1 where it lies outside the city limits. `bought` is the region tiles
## the city map covers now. On every side where it reaches past the land the city started with, the limits open out on that
## side until they meet a highway, a railway or another land.
func outside_mask(plot: int, width: int, height_tiles: int, bought: Rect2i = Rect2i()) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(width * height_tiles)
	var poly: PackedVector2Array = plots[plot]["poly"] as PackedVector2Array
	var first: Rect2 = _rects[plot]
	var origin: Vector2 = first.position if bought.size == Vector2i.ZERO else Vector2(bought.position)
	for y: int in range(height_tiles):
		for x: int in range(width):
			if not Geometry2D.is_point_in_polygon(origin + Vector2(x + 0.5, y + 0.5), poly):
				out[y * width + x] = 1
	if bought.size != Vector2i.ZERO:
		_open_bought(plot, out, width, height_tiles, Rect2i(Vector2i(origin), Vector2i(width, height_tiles)))
	return out


func _open_bought(plot: int, out: PackedByteArray, width: int, height_tiles: int, area: Rect2i) -> void:
	var first: Rect2 = _rects[plot]
	var middle: Vector2 = first.get_center()
	var west: bool = area.position.x < first.position.x
	var east: bool = area.end.x > first.end.x
	var north: bool = area.position.y < first.position.y
	var south: bool = area.end.y > first.end.y
	if not (west or east or north or south):
		return
	var barrier: PackedByteArray = PackedByteArray()
	barrier.resize(out.size())
	for piece: Dictionary in tile_paths(area):
		for t: Vector2i in piece["path"] as Array[Vector2i]:
			if t.x >= 0 and t.y >= 0 and t.x < width and t.y < height_tiles:
				barrier[t.y * width + t.x] = 1
	var open: PackedInt32Array = PackedInt32Array()
	for i: int in range(out.size()):
		if out[i] == 0:
			open.append(i)
	var head: int = 0
	while head < open.size():
		var i: int = open[head]
		head += 1
		var x: int = i % width
		var y: int = i / width
		for n: Vector2i in [Vector2i(x - 1, y), Vector2i(x + 1, y), Vector2i(x, y - 1), Vector2i(x, y + 1)]:
			if n.x < 0 or n.y < 0 or n.x >= width or n.y >= height_tiles:
				continue
			var j: int = n.y * width + n.x
			if out[j] == 0 or barrier[j] == 1:
				continue
			var at: Vector2 = Vector2(area.position + n) + Vector2(0.5, 0.5)
			if not ((west and at.x < middle.x) or (east and at.x >= middle.x) or (north and at.y < middle.y) or (south and at.y >= middle.y)):
				continue
			var taken: bool = false
			for other: int in range(plots.size()):
				if other != plot and _rects[other].has_point(at) and Geometry2D.is_point_in_polygon(at, plots[other]["poly"] as PackedVector2Array):
					taken = true
			if taken:
				continue
			out[j] = 0
			open.append(j)


## The routes inside a rectangle of the region, as paths of tiles of that rectangle that only step straight on, never across
## a corner. Each is {"kind", "path": Array[Vector2i]} and begins at the edge of the rectangle when it touches one.
func tile_paths(area: Rect2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used: Dictionary = {"road": {}, "rail": {}}
	for r: Dictionary in routes:
		var kind: String = str(r["kind"])
		var mine: Dictionary = used[kind]
		var run: Array[Vector2i] = []
		var last: Vector2i = Vector2i.ZERO
		var have: bool = false
		for p: Vector2 in _resample(r["pts"] as PackedVector2Array, 1.0):
			var t: Vector2i = Vector2i(floori(p.x), floori(p.y))
			if have and t == last:
				continue
			var steps: Array[Vector2i] = []
			if have:
				var at: Vector2i = last
				while at != t:
					var d: Vector2i = t - at
					at += Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
					steps.append(at)
			else:
				steps.append(t)
			last = t
			have = true
			for s: Vector2i in steps:
				if area.has_point(s):
					var local: Vector2i = s - area.position
					# A route that runs onto one already laid ends there: they join.
					if mine.has(local) and not run.is_empty():
						run.append(local)
						_keep(out, kind, run, mine)
					elif not mine.has(local):
						run.append(local)
				else:
					_keep(out, kind, run, mine)
		_keep(out, kind, run, mine)
	for piece: Dictionary in out:
		var path: Array[Vector2i] = piece["path"]
		if not _on_edge(path.front(), area.size) and _on_edge(path.back(), area.size):
			path.reverse()
	return out


static func _on_edge(t: Vector2i, size: Vector2i) -> bool:
	return t.x == 0 or t.y == 0 or t.x == size.x - 1 or t.y == size.y - 1


static func _keep(out: Array[Dictionary], kind: String, run: Array[Vector2i], mine: Dictionary) -> void:
	if run.size() >= 2:
		var path: Array[Vector2i] = run.duplicate()
		for t: Vector2i in path:
			mine[t] = true
		out.append({"kind": kind, "path": path})
	run.clear()
