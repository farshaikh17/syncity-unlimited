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
## A line goes into a tunnel where the ground stands higher than this, in metres.
const BORE_AT: float = 10.0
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
var _road_near: PackedFloat32Array # distance to a highway, while the railway is being laid
var _rects: Array[Rect2] = []
var _extra: PackedFloat32Array
## Set on the regions made from real height data (RegionCatalog): the data, and how the land is planted.
var _real: RealRegion
var _real_profile: Dictionary = {}
var _plot_bases: Array[float] = []

static var _cache: Dictionary = {}


static func of(p_seed: int) -> RegionNatural:
	if not _cache.has(p_seed):
		remember_prepared(RegionNatural.new(p_seed))
	return _cache[p_seed] as RegionNatural


## The loading screen builds a private instance on a worker. Only the main
## thread looks in or changes this cache, after the worker has been joined.
static func is_cached(p_seed: int) -> bool:
	return _cache.has(p_seed)


static func remember_prepared(natural: RegionNatural) -> void:
	if _cache.has(natural.seed_value):
		return
	if _cache.size() > 3:
		_cache.clear()
	_cache[natural.seed_value] = natural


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
	_real = RegionCatalog.real_for_seed(p_seed)
	if _real != null:
		_real_profile = RegionCatalog.profile_for_seed(p_seed)
		_init_real(rng)
		return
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


## One main highway and one main railway cross the region in gentle curves, from one dry edge to another. A few branches
## leave them for the lands they pass by, and run on to the edge of the map. Nothing loops and nothing stops in a field.
## Of many random curves the one that runs through the most lands is kept.
func _make_routes(rng: RandomNumberGenerator) -> void:
	for kind: String in ["road", "rail"]:
		if kind == "rail":
			_road_near = _river_d.duplicate()
			_road_near.fill(FAR)
			for r: Dictionary in routes:
				for p: Vector2 in r["pts"] as PackedVector2Array:
					_stamp(_road_near, p, 0.0, 48.0)
		var served: Dictionary = {} # land -> true once a line of this kind runs through it
		var near: Dictionary = {} # places this kind already runs, so that branches do not double back or run beside it
		var mains: Array[PackedVector2Array] = []
		for n: int in range(3):
			var best: PackedVector2Array = PackedVector2Array()
			var best_score: float = -INF
			for attempt: int in range(120 if n == 0 else 160):
				var pts: PackedVector2Array = _main_curve(rng) if n == 0 else _branch_curve(rng, mains, served, near)
				if pts.is_empty():
					continue
				var score: float = _score(pts, kind, served)
				if score > best_score:
					best_score = score
					best = pts
			if best.is_empty() or (n > 0 and best_score < 50.0):
				break
			mains.append(best)
			routes.append({"kind": kind, "pts": best, "plot": -1})
			for i: int in range(plots.size()):
				if _inside(i, best) >= 48:
					served[i] = true
			for p: Vector2 in best:
				near[Vector2i(p / 32.0)] = true
			if served.size() == plots.size():
				break
	for r: Dictionary in routes:
		r["pts"] = _square_crossings(r["pts"] as PackedVector2Array)
		r["tunnels"] = _tunnels_of(r["pts"] as PackedVector2Array) # measured before any ground is cut
	_cut_beds()


## The stretches of a line that run through a mountain, as (first point, last point). Short rises are not among them: they
## are cut through.
func _tunnels_of(pts: PackedVector2Array) -> Array[Vector2i]:
	var runs: Array[Vector2i] = []
	for i: int in range(pts.size()):
		if height(int(pts[i].x), int(pts[i].y)) <= BORE_AT:
			continue
		if not runs.is_empty() and i - runs.back().y < 12:
			runs[runs.size() - 1].y = i
		else:
			runs.append(Vector2i(i, i))
	var out: Array[Vector2i] = []
	for run: Vector2i in runs:
		if run.y - run.x >= 8:
			out.append(run)
	return out


## Levels the ground along every line, except over its tunnels. Ground beyond a tunnel mouth is left standing, so the mouth
## has a hillside to open into.
func _cut_beds() -> void:
	for r: Dictionary in routes:
		var pts: PackedVector2Array = r["pts"]
		var tunnels: Array[Vector2i] = r["tunnels"]
		for i: int in range(pts.size()):
			var mouth: Vector2 = Vector2.INF
			var into: Vector2 = Vector2.ZERO
			var inside: bool = false
			for t: Vector2i in tunnels:
				if i > t.x and i < t.y:
					inside = true
				if t.x > 0 and i <= t.x and i > t.x - 12:
					mouth = pts[t.x]
					into = (pts[mini(t.x + 3, pts.size() - 1)] - pts[t.x]).normalized()
				elif t.y < pts.size() - 1 and i >= t.y and i < t.y + 12:
					mouth = pts[t.y]
					into = (pts[maxi(t.y - 3, 0)] - pts[t.y]).normalized()
			if not inside:
				_stamp_bed(pts[i], mouth, into)


func _stamp_bed(p: Vector2, mouth: Vector2, into: Vector2) -> void:
	var r: int = int(ceil(40.0 / FINE))
	var cx: int = roundi(p.x / FINE)
	var cy: int = roundi(p.y / FINE)
	for y: int in range(maxi(0, cy - r), mini(FINE_N - 1, cy + r) + 1):
		for x: int in range(maxi(0, cx - r), mini(FINE_N - 1, cx + r) + 1):
			var cell: Vector2 = Vector2(x * FINE, y * FINE)
			if mouth != Vector2.INF and (cell - mouth).dot(into) > 6.0:
				continue
			var at: int = y * FINE_N + x
			_road_d[at] = minf(_road_d[at], cell.distance_to(p))


## True where a line of this kind runs inside a tunnel at this spot.
func bore_at(kind: String, p: Vector2) -> bool:
	for r: Dictionary in routes:
		if str(r["kind"]) != kind:
			continue
		var pts: PackedVector2Array = r["pts"]
		for t: Vector2i in r["tunnels"] as Array[Vector2i]:
			for i: int in range(t.x, t.y):
				if Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1]).distance_squared_to(p) < 2.25:
					return true
	return false


## A curve from one dry edge to the one opposite, the way the coast runs, bending through a few lands.
func _main_curve(rng: RandomNumberGenerator) -> PackedVector2Array:
	var down: bool = coast != SOUTH # north to south beside a west or east coast, west to east along a south one
	var dry: Vector2 = Vector2(float(TILES), float(TILES))
	var along: Array[float] = [-40.0, 0.27, 0.5, 0.73, float(TILES) + 40.0]
	var knots: PackedVector2Array = PackedVector2Array()
	var across: float = rng.randf_range(0.25, 0.75) * TILES
	for k: int in range(along.size()):
		var at: float = along[k] if k == 0 or k == along.size() - 1 else along[k] * TILES + rng.randf_range(-90.0, 90.0)
		if k > 0:
			var choice: Array[float] = [clampf(across + rng.randf_range(-260.0, 260.0), 200.0, dry.x - 200.0)]
			for r: Rect2 in _rects:
				var c: Vector2 = r.get_center()
				if absf((c.y if down else c.x) - at) < 220.0 and absf((c.x if down else c.y) - across) < 500.0:
					choice.append((c.x if down else c.y) + rng.randf_range(-0.3, 0.3) * (r.size.x if down else r.size.y))
					choice.append(choice.back())
			across = choice[rng.randi_range(0, choice.size() - 1)]
		knots.append(Vector2(across, at) if down else Vector2(at, across))
	knots.insert(0, knots[0] * 2.0 - knots[1])
	knots.append(knots[knots.size() - 1] * 2.0 - knots[knots.size() - 2])
	return _spline(knots)


## A branch: it leaves a line already there the way that line is heading, bends through a land or two that have none yet,
## and runs on off the map. Empty when this try doubles back, runs beside another line or would cross water badly.
func _branch_curve(rng: RandomNumberGenerator, lines: Array[PackedVector2Array], served: Dictionary, near: Dictionary) -> PackedVector2Array:
	var line: PackedVector2Array = lines[rng.randi_range(0, lines.size() - 1)]
	var left: Array[int] = []
	for i: int in range(plots.size()):
		if not served.has(i):
			left.append(i)
	if left.is_empty() or line.size() < 80:
		return PackedVector2Array()
	var way: int = 1 if rng.randf() < 0.5 else -1
	var k: int = rng.randi_range(30, line.size() - 31)
	var fork: Vector2 = line[k]
	var ahead: Vector2 = (line[k + way * 25] - fork).normalized()
	var first: Rect2 = _rects[left[rng.randi_range(0, left.size() - 1)]]
	var mid: Vector2 = first.get_center() + Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25)) * first.size
	if (mid - fork).normalized().dot(ahead) < 0.25 or fork.distance_to(mid) < 140.0:
		return PackedVector2Array()
	var knots: PackedVector2Array = PackedVector2Array([fork - ahead * 200.0, fork, mid])
	var heading: Vector2 = (mid - fork).normalized()
	for i: int in left:
		var next: Vector2 = _rects[i].get_center()
		if (next - mid).normalized().dot(heading) > 0.75 and next.distance_to(mid) > 180.0 and rng.randf() < 0.6:
			knots.append(next)
			heading = (next - mid).normalized()
			break
	# Out over the edge of the map.
	var end: Vector2 = knots[knots.size() - 1]
	heading = heading.rotated(rng.randf_range(-0.5, 0.5))
	while end.x > -40.0 and end.y > -40.0 and end.x < TILES + 40.0 and end.y < TILES + 40.0:
		end += heading * 40.0
	knots.append(end)
	knots.append(end + heading * 200.0)
	var pts: PackedVector2Array = _spline(knots)
	for i: int in range(40, pts.size()):
		if near.has(Vector2i(pts[i] / 32.0)):
			return PackedVector2Array()
	return pts


## A smooth curve through all the knots but the first and last, which only set how it starts and ends. Points every FINE tiles.
static func _spline(knots: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array([knots[1]])
	for i: int in range(1, knots.size() - 2):
		var steps: int = maxi(2, int(knots[i].distance_to(knots[i + 1]) / 2.0))
		for s: int in range(1, steps + 1):
			out.append(knots[i].cubic_interpolate(knots[i + 1], knots[i - 1], knots[i + 2], float(s) / float(steps)))
	out = _resample(out, float(FINE))
	# Only what is on the map.
	var inside: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in out:
		if p.x >= 0.0 and p.y >= 0.0 and p.x <= TILES and p.y <= TILES:
			inside.append(p)
		elif inside.size() > 1:
			break
	return inside


## How good a line is: lands it newly runs through, less for tight bends, river crossings and lying beside the highway.
## Lines into the sea or a lake, or with a hairpin, are not wanted at all.
func _score(pts: PackedVector2Array, kind: String, served: Dictionary) -> float:
	if pts.size() < 60:
		return -INF
	var bend: float = 0.0
	var crossings: int = 0
	var wet: bool = false
	var beside: int = 0
	var high: int = 0
	for i: int in range(pts.size()):
		var p: Vector2 = pts[i]
		if i % 4 == 0 and height(int(p.x), int(p.y)) > BORE_AT:
			high += 1 # a mountain: better gone round than tunnelled
		if shore_distance(p.x, p.y) < 30.0 or lakes.any(func(l: Vector3) -> bool: return p.distance_to(Vector2(l.x, l.y)) < l.z + 16.0):
			return -INF
		var water: bool = _sample(_river_d, p.x, p.y) < 6.0
		if water and not wet:
			crossings += 1
		wet = water
		if kind == "rail" and _sample(_road_near, p.x, p.y) < 40.0:
			beside += 1
		if i >= 33 and i % 8 == 1:
			var turn: float = absf((pts[i - 25] - pts[i - 33]).angle_to(pts[i] - pts[i - 8]))
			if turn > 1.15:
				return -INF
			bend += turn
	var gain: int = 0
	for i: int in range(plots.size()):
		if not served.has(i) and _inside(i, pts) >= 48:
			gain += 1
	return 100.0 * gain - 9.0 * crossings - 1.5 * bend - 0.4 * beside - 1.0 * high - 0.02 * pts.size()


## True when a line of this kind runs a fair way inside the land.
func _served(plot: int, kind: String) -> bool:
	var n: int = 0
	for r: Dictionary in routes:
		if str(r["kind"]) == kind:
			n += _inside(plot, r["pts"])
	return n >= 48


## Tiles of a line that lie inside a land.
func _inside(plot: int, pts: PackedVector2Array) -> int:
	var poly: PackedVector2Array = plots[plot]["poly"] as PackedVector2Array
	var rect: Rect2 = _rects[plot]
	var n: int = 0
	for p: Vector2 in pts:
		if rect.has_point(p) and Geometry2D.is_point_in_polygon(p, poly):
			n += 1
	return n * FINE



# ---------------------------------------------------------------------------------------------------------------- land

## Tiles inland from the shore; below zero is sea.
func shore_distance(x: float, y: float) -> float:
	if _real != null:
		return 999.0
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
	if _real != null:
		return _real_height(float(gx), float(gy))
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
	if _real != null:
		return _real_forest_at(x, y)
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


# ---------------------------------------------------------------------------------------------------------- real data

## The land of a region made from real data: its own height, water and lines. City lands are put on dry, fairly flat ground
## that no line crosses, and the ground inside them is calmed so that a city can be built there.
func _init_real(rng: RandomNumberGenerator) -> void:
	coast = WEST
	routes = _real.routes(int(_real_profile.get("max_roads", 10)), int(_real_profile.get("max_rails", 6)))
	_place_real_plots(rng)
	_keep_routes_off_plots()
	_real_water_distance()
	_plot_bases.clear()
	for i: int in range(plots.size()):
		_plot_bases.append(_plot_mean_height(i))
	_cut_beds()


func _real_height(x: float, y: float) -> float:
	var h: float = _real.height(x, y)
	if h <= 0.0:
		return h
	var best: float = 0.0
	var at: int = -1
	for i: int in range(_rects.size()):
		var r: Rect2 = _rects[i]
		var dx: float = maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
		var dy: float = maxf(maxf(r.position.y - y, y - r.end.y), 0.0)
		if dx < 90.0 and dy < 90.0:
			var m: float = 1.0 - smoothstep(6.0, 90.0, sqrt(dx * dx + dy * dy))
			if m > best:
				best = m
				at = i
	if at < 0:
		return h
	var k: float = best * smoothstep(0.0, 6.0, h)
	var base: float = _plot_bases[at] if at < _plot_bases.size() else h
	return lerpf(h, base + (h - base) * 0.3, k)


func _plot_mean_height(i: int) -> float:
	var r: Rect2 = _rects[i]
	var sum: float = 0.0
	var n: int = 0
	var y: float = r.position.y
	while y < r.end.y:
		var x: float = r.position.x
		while x < r.end.x:
			var h: float = _real.height(x, y)
			if h > 0.3:
				sum += h
				n += 1
			x += 16.0
		y += 16.0
	return sum / float(n) if n > 0 else 2.0


func _real_forest_at(x: float, y: float) -> bool:
	var f: float = _forest.get_noise_2d(x, y)
	var h: float = _real_height(x, y)
	if h < 0.6 or h > float(_real_profile.get("tree_line", 1000.0)):
		return false
	if f < float(_real_profile.get("forest_threshold", 0.17)) or _sample(_road_d, x, y) < 7.0 or _sample(_river_d, x, y) < 3.0:
		return false
	if bool(_real_profile.get("trees_by_water_only", false)) and _sample(_river_d, x, y) > 36.0:
		return false
	for i: int in range(plots.size()):
		if _rects[i].has_point(Vector2(x, y)) and Geometry2D.is_point_in_polygon(Vector2(x, y), plots[i]["poly"] as PackedVector2Array):
			return f > float(_real_profile.get("forest_threshold", 0.17)) + 0.2
	return true


## Fine grid of the distance to the nearest water: below zero in the water, in tiles on the land.
func _real_water_distance() -> void:
	var wet: PackedByteArray = PackedByteArray()
	wet.resize(FINE_N * FINE_N)
	for j: int in range(FINE_N):
		for i: int in range(FINE_N):
			wet[j * FINE_N + i] = 1 if _real.height(float(i * FINE), float(j * FINE)) < 0.0 else 0
	var d: PackedFloat32Array = PackedFloat32Array()
	d.resize(FINE_N * FINE_N)
	for k: int in range(d.size()):
		d[k] = 0.0 if wet[k] == 1 else FAR
	var diag: float = 1.4142
	for j: int in range(FINE_N):
		for i: int in range(FINE_N):
			var k: int = j * FINE_N + i
			var v: float = d[k]
			if i > 0:
				v = minf(v, d[k - 1] + 1.0)
			if j > 0:
				v = minf(v, d[k - FINE_N] + 1.0)
				if i > 0:
					v = minf(v, d[k - FINE_N - 1] + diag)
				if i < FINE_N - 1:
					v = minf(v, d[k - FINE_N + 1] + diag)
			d[k] = v
	for j: int in range(FINE_N - 1, -1, -1):
		for i: int in range(FINE_N - 1, -1, -1):
			var k: int = j * FINE_N + i
			var v: float = d[k]
			if i < FINE_N - 1:
				v = minf(v, d[k + 1] + 1.0)
			if j < FINE_N - 1:
				v = minf(v, d[k + FINE_N] + 1.0)
				if i < FINE_N - 1:
					v = minf(v, d[k + FINE_N + 1] + diag)
				if i > 0:
					v = minf(v, d[k + FINE_N - 1] + diag)
			d[k] = v
	for k: int in range(d.size()):
		_river_d[k] = -6.0 if wet[k] == 1 else d[k] * float(FINE)


## City lands on dry, fairly flat ground that no highway or railway crosses, largest first. Each land is the best place left
## for its size, within reach of the lines.
func _place_real_plots(rng: RandomNumberGenerator) -> void:
	var step: int = 16
	var n: int = TILES / step + 1
	var grid: PackedFloat32Array = PackedFloat32Array()
	grid.resize(n * n)
	for j: int in range(n):
		for i: int in range(n):
			grid[j * n + i] = _real.height(float(i * step), float(j * step))
	var line_pts: PackedVector2Array = PackedVector2Array()
	for r: Dictionary in routes:
		for p: Vector2 in r["pts"] as PackedVector2Array:
			line_pts.append(p)
	var rects: Array[Rect2i] = []
	for pass_no: int in range(3):
		rects.clear()
		var need_dry: float = [0.85, 0.7, 0.5][pass_no]
		var keep_out: float = [30.0, 14.0, 0.0][pass_no]
		for size: Vector2i in SIZES:
			var best: Rect2i = Rect2i()
			var best_score: float = -INF
			for cy: int in range(1, CELLS - size.y):
				for cx: int in range(1, CELLS - size.x):
					var r: Rect2i = Rect2i(Vector2i(cx, cy), size)
					var clear: bool = true
					for other: Rect2i in rects:
						if other.grow(1).intersects(r):
							clear = false
							break
					if not clear:
						continue
					var score: float = _real_rect_score(grid, n, step, r, line_pts, need_dry, keep_out)
					if score > best_score:
						best_score = score
						best = r
			if best_score > -INF:
				rects.append(best)
		if rects.size() >= 7:
			break
	for r: Rect2i in rects:
		var px: Rect2 = Rect2(Vector2(r.position * CELL), Vector2(r.size * CELL))
		_rects.append(px)
		plots.append({"rect": r, "poly": _outline(px, rng)})


func _real_rect_score(grid: PackedFloat32Array, n: int, step: int, r: Rect2i, line_pts: PackedVector2Array, need_dry: float, keep_out: float) -> float:
	var x0: int = r.position.x * CELL / step
	var y0: int = r.position.y * CELL / step
	var x1: int = r.end.x * CELL / step
	var y1: int = r.end.y * CELL / step
	var dry: int = 0
	var total: int = 0
	var slope: float = 0.0
	for j: int in range(y0, y1):
		for i: int in range(x0, x1):
			var h: float = grid[j * n + i]
			total += 1
			if h > 0.5:
				dry += 1
				slope += absf(grid[j * n + i + 1] - h) + absf(grid[(j + 1) * n + i] - h)
	if total == 0 or float(dry) / float(total) < need_dry:
		return -INF
	var px: Rect2 = Rect2(Vector2(r.position * CELL), Vector2(r.size * CELL))
	var near: float = 9999.0
	for p: Vector2 in line_pts:
		var dx: float = maxf(maxf(px.position.x - p.x, p.x - px.end.x), 0.0)
		var dy: float = maxf(maxf(px.position.y - p.y, p.y - px.end.y), 0.0)
		near = minf(near, sqrt(dx * dx + dy * dy))
	if near < keep_out:
		return -INF
	var reach: float = 1.0 - clampf((near - 40.0) / 240.0, 0.0, 1.0)
	return 100.0 * float(dry) / float(total) - 3.0 * slope / float(maxi(dry, 1)) + 25.0 * reach


## Highways and railways run between the city lands, never over them: a line that crosses a land is cut where it enters and
## where it leaves, and only the stretches outside every land (and a little beside it) are kept.
func _keep_routes_off_plots() -> void:
	var kept: Array[Dictionary] = []
	for r: Dictionary in routes:
		var run: PackedVector2Array = PackedVector2Array()
		var runs: Array[PackedVector2Array] = []
		for p: Vector2 in r["pts"] as PackedVector2Array:
			var inside: bool = false
			for i: int in range(plots.size()):
				var rect: Rect2 = _rects[i]
				if rect.grow(6.0).has_point(p) and Geometry2D.is_point_in_polygon(p, plots[i]["poly"] as PackedVector2Array):
					inside = true
					break
			if inside:
				if run.size() > 0:
					runs.append(run)
				run = PackedVector2Array()
			else:
				run.append(p)
		if run.size() > 0:
			runs.append(run)
		for piece: PackedVector2Array in runs:
			if piece.size() >= 20:
				var copy: Dictionary = r.duplicate()
				copy["pts"] = piece
				kept.append(copy)
	routes = kept
