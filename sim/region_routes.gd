class_name RegionRoutes
extends RefCounted
## Routes on the region map. The land is the one RegionLand the cities are cut from, so a route is found over real terrain:
## it goes round the sea, keeps off steep slopes and crosses rivers where it must (a bridge). Pure simulation.

const STEP: int = 16
## Share of a plot that must be dry and buildable before the map offers it for a new city.
const MIN_BUILDABLE: float = 0.2
## And at least this share of it must be dry land (no square that is mostly sea or river).
const MIN_DRY: float = 0.7

var land: RegionLand
var cols: int
var rows: int
var _h: PackedFloat32Array = PackedFloat32Array()


func _init(p_land: RegionLand, tiles: Vector2i = Vector2i(RegionMap.COLS * RegionLand.CELL_TILES, RegionMap.ROWS * RegionLand.CELL_TILES)) -> void:
	land = p_land
	cols = tiles.x / STEP + 1
	rows = tiles.y / STEP + 1
	_h.resize(cols * rows)
	for y: int in range(rows):
		for x: int in range(cols):
			_h[y * cols + x] = land.height(x * STEP, y * STEP)


## Whether a plot may be offered: a city of the player's, or land that is dry and flat enough in places.
func eligible(region: RegionMap, id: int) -> bool:
	var p: Dictionary = region.plots[id]
	if not (p["rect"] as Rect2i).has_area():
		return false
	if str(p["status"]) == "player":
		return true
	return dry_share(region, id) >= MIN_DRY and land.buildable_share(region.plot_origin(id), region.plot_dims(id), STEP) >= MIN_BUILDABLE


func dry_share(region: RegionMap, id: int) -> float:
	var o: Vector2i = region.plot_origin(id)
	var dims: Vector2i = region.plot_dims(id)
	var dry: int = 0
	var total: int = 0
	for y: int in range(0, dims.y, STEP):
		for x: int in range(0, dims.x, STEP):
			total += 1
			if land.height(o.x + x, o.y + y) > 0.0:
				dry += 1
	return float(dry) / float(maxi(total, 1))


func _cost(x: int, y: int, nx: int, ny: int) -> float:
	var h: float = _h[ny * cols + nx]
	var h0: float = _h[y * cols + x]
	var diag: float = 1.414 if x != nx and y != ny else 1.0
	var c: float = 1.0 + absf(h - h0) * 0.9 + maxf(0.0, h - 30.0) * 0.12
	if h <= 0.2:
		c += 9.0
	return c * diag


## A line of tile coordinates from a to b over the land, smoothed. Both ends are tile positions on the region.
func path(a: Vector2i, b: Vector2i) -> PackedVector2Array:
	var start: Vector2i = Vector2i(clampi(a.x / STEP, 0, cols - 1), clampi(a.y / STEP, 0, rows - 1))
	var goal: Vector2i = Vector2i(clampi(b.x / STEP, 0, cols - 1), clampi(b.y / STEP, 0, rows - 1))
	var best: Dictionary = {start: 0.0}
	var from: Dictionary = {}
	var open: Array = [[0.0, start]]
	var done: Dictionary = {}
	while not open.is_empty():
		var lowest: int = 0
		for i: int in range(1, open.size()):
			if float(open[i][0]) < float(open[lowest][0]):
				lowest = i
		var cur: Vector2i = open[lowest][1]
		open.remove_at(lowest)
		if done.has(cur):
			continue
		done[cur] = true
		if cur == goal:
			break
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var n: Vector2i = Vector2i(cur.x + dx, cur.y + dy)
				if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows or done.has(n):
					continue
				var g: float = float(best[cur]) + _cost(cur.x, cur.y, n.x, n.y)
				if g < float(best.get(n, INF)):
					best[n] = g
					from[n] = cur
					var heur: float = Vector2(n - goal).length()
					open.append([g + heur, n])
	var cells: Array[Vector2i] = []
	var at: Vector2i = goal
	while at != start and from.has(at):
		cells.append(at)
		at = from[at]
	cells.append(start)
	cells.reverse()
	var pts: PackedVector2Array = PackedVector2Array()
	pts.append(Vector2(a))
	for c: Vector2i in cells:
		pts.append(Vector2(c * STEP))
	pts.append(Vector2(b))
	return _smooth(_smooth(pts))


static func _smooth(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var out: PackedVector2Array = PackedVector2Array()
	out.append(pts[0])
	for i: int in range(pts.size() - 1):
		out.append(pts[i].lerp(pts[i + 1], 0.25))
		out.append(pts[i].lerp(pts[i + 1], 0.75))
	out.append(pts[pts.size() - 1])
	return out


static func centre(region: RegionMap, id: int) -> Vector2i:
	return region.plot_origin(id) + region.plot_dims(id) / 2


## The roads and railways that are on the map from the start: every offered plot is reached by a highway, and the
## larger places also by rail. Returns [{"a", "b", "kind": "road"|"rail", "pts"}] with plot ids and a line of tile coordinates.
func network(region: RegionMap) -> Array[Dictionary]:
	if region.layout == "nine":
		return nine_network(region)
	if region.layout == "natural":
		var found: Array[Dictionary] = []
		for r: Dictionary in RegionNatural.of(region.seed_value).routes:
			var plot: int = int(r["plot"])
			var entry: Dictionary = {"a": maxi(plot, 0), "b": maxi(plot, 0), "kind": str(r["kind"]), "pts": r["pts"], "tunnels": r["tunnels"]}
			if plot < 0:
				entry["corridor"] = true
			else:
				entry["plot"] = plot
				entry["jam"] = region.jam_of(plot) if str(r["kind"]) == "road" else 0.0
			found.append(entry)
		return found
	var ids: Array[int] = []
	for p: Dictionary in region.plots:
		if eligible(region, int(p["id"])):
			ids.append(int(p["id"]))
	var out: Array[Dictionary] = []
	if ids.size() < 2:
		return out
	var rail_ids: Array[int] = []
	for id: int in ids:
		var p: Dictionary = region.plots[id]
		if str(p["status"]) != "free" or (p["rect"] as Rect2i).get_area() >= 2:
			rail_ids.append(id)
	for set: Array in [[ids, "road"], [rail_ids, "rail"]]:
		var group: Array[int] = []
		group.assign(set[0])
		var kind: String = str(set[1])
		if group.size() < 2:
			continue
		# Shortest tree over the plot centres, then one extra link for the plots with only one.
		var inside: Dictionary = {group[0]: true}
		var degree: Dictionary = {}
		var edges: Dictionary = {}
		while inside.size() < group.size():
			var pick: Vector3i = Vector3i(-1, -1, 1 << 30)
			for a: int in inside:
				for b: int in group:
					if inside.has(b):
						continue
					var d: int = int((Vector2(centre(region, a)) - Vector2(centre(region, b))).length())
					if d < pick.z:
						pick = Vector3i(a, b, d)
			inside[pick.y] = true
			edges[Vector2i(mini(pick.x, pick.y), maxi(pick.x, pick.y))] = true
			degree[pick.x] = int(degree.get(pick.x, 0)) + 1
			degree[pick.y] = int(degree.get(pick.y, 0)) + 1
		for a: int in group:
			if int(degree.get(a, 0)) != 1:
				continue
			var near: int = -1
			var near_d: float = INF
			for b: int in group:
				var key: Vector2i = Vector2i(mini(a, b), maxi(a, b))
				if b == a or edges.has(key):
					continue
				var d: float = (Vector2(centre(region, a)) - Vector2(centre(region, b))).length()
				if d < near_d:
					near_d = d
					near = b
			if near >= 0 and near_d < 420.0:
				edges[Vector2i(mini(a, near), maxi(a, near))] = true
		for e: Vector2i in edges:
			out.append({"a": e.x, "b": e.y, "kind": kind, "pts": path(centre(region, e.x), centre(region, e.y))})
	return out


## The nine-plot region: the highways and railways of the corridors (fixed, outside every plot), and the exits of each city.
## Entries: {"kind": "road"|"rail", "pts", "corridor": bool, "plot": id (exits), "jam": 0..1 (exits)}.
func nine_network(region: RegionMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line: Dictionary in RegionLayout.corridor_lines():
		var a: Vector2 = line["a"]
		var b: Vector2 = line["b"]
		# Cut the ends that run out over the sea; short water gaps in between stay as bridges.
		var first: int = -1
		var last: int = -1
		var n: int = 112
		for i: int in range(n + 1):
			var p: Vector2 = a.lerp(b, float(i) / float(n))
			if land.height(roundi(p.x), roundi(p.y)) > 0.6:
				if first < 0:
					first = i
				last = i
		if first < 0:
			continue
		out.append({"a": -1, "b": -1, "kind": str(line["kind"]), "corridor": true, "pts": PackedVector2Array([a.lerp(b, float(first) / float(n)), a.lerp(b, float(last) / float(n))])})
	var ct: float = float(RegionLand.CELL_TILES)
	for p: Dictionary in region.plots:
		var id: int = int(p["id"])
		var rect: Rect2 = Rect2(Vector2((p["rect"] as Rect2i).position) * ct, Vector2((p["rect"] as Rect2i).size) * ct)
		var e: Dictionary = region.exits_of(id)
		var jam: float = region.jam_of(id)
		for kind: String in ["road", "rail"]:
			for k: int in range(int(e[kind])):
				# Exits leave on the side towards the nearest corridor; every other one takes the other direction.
				var horizontal: bool = (k + (1 if kind == "rail" else 0)) % 2 == 0
				var at: float = RegionLayout.HIGHWAY_AT if kind == "road" else RegionLayout.RAIL_AT
				var centre: Vector2 = rect.get_center()
				var lines: Array[float] = []
				for c: int in RegionLayout.CORRIDOR_CELLS:
					lines.append(float(c) * ct + at)
				var best: float = lines[0]
				var axis_value: float = centre.x if horizontal else centre.y
				for l: float in lines:
					if absf(l - axis_value) < absf(best - axis_value):
						best = l
				var slot: float = (0.3 + 0.2 * float(k / 2) + (0.0 if kind == "road" else 0.5 + 0.0)) 
				slot = clampf(slot, 0.1, 0.9)
				var a: Vector2
				var b: Vector2
				if horizontal:
					var y: float = rect.position.y + rect.size.y * slot
					var edge: float = rect.end.x if best > centre.x else rect.position.x
					a = Vector2(edge, y)
					b = Vector2(best, y)
				else:
					var x: float = rect.position.x + rect.size.x * slot
					var edge_y: float = rect.end.y if best > centre.y else rect.position.y
					a = Vector2(x, edge_y)
					b = Vector2(x, best)
				out.append({"a": id, "b": -1, "kind": kind, "corridor": false, "plot": id, "jam": jam, "pts": PackedVector2Array([a, b])})
	return out
