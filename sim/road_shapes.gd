class_name RoadShapes
extends RefCounted
## Turns a road gesture into the chain of tiles it covers: straight lines, quarter-turn curves, free-angle lines and roundabout rings.
## Every chain is joined edge to edge (no diagonal gaps), listed in drawing order, and has no repeats.

enum Shape { STRAIGHT, CURVE, CURVE_FLIP, FREE, BEND }

const SHAPE_NAMES: Array[String] = ["straight", "curve", "curve_flip", "free", "bend"]
## The smallest roundabout: the eight tiles round one, clockwise from the east.
const SMALL_RING: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
const BEND_TILE_M: float = 8.0 ## the tile size RoadBend's minimum sizes are written for


static func shape_from_name(shape_name: String) -> Shape:
	var idx: int = SHAPE_NAMES.find(shape_name)
	return (idx as Shape) if idx >= 0 else Shape.STRAIGHT


static func tiles_for(shape: Shape, a: Vector2i, b: Vector2i, bounds: Rect2i, via: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	match shape:
		Shape.BEND:
			# Three clicks: start, bend, end. The road bends towards the middle point without going through it.
			return _chain(bend_line(a, via, b), bounds) if via.x >= 0 else free_line(a, b, bounds)
		Shape.CURVE:
			return curve(a, b, false, bounds)
		Shape.CURVE_FLIP:
			return curve(a, b, true, bounds)
		Shape.FREE:
			return free_line(a, b, bounds)
	return TilePicking.axis_line_to_tiles(a, b, bounds)


## The true line a bent road follows, in tiles: straight from a, round an arc, straight to b. The arc is as wide as the shorter leg
## allows. Where the legs are too short for an arc, or the turn is sharper than a right angle, it is a simple curve towards the point.
static func bend_line(a: Vector2i, via: Vector2i, b: Vector2i) -> Array[Vector2]:
	var m: float = BEND_TILE_M
	var made: Dictionary = RoadBend.compute_bend((Vector2(a) * m), (Vector2(via) * m), (Vector2(b) * m), "street", 1.0e9, 32)
	# A turn sharper than a right angle would leave the arc far from the bend point, so it is drawn as a curve that reaches for it.
	if not bool(made["valid"]) or float(made["turn_angle_rad"]) > PI * 0.5 + 0.001:
		return _sample_quadratic(Vector2(a), Vector2(via), Vector2(b))
	var corners: PackedVector2Array = made["centerline"] as PackedVector2Array
	var out: Array[Vector2] = [corners[0] / m]
	for i: int in range(1, corners.size()):
		var from: Vector2 = corners[i - 1] / m
		var to: Vector2 = corners[i] / m
		var steps: int = maxi(1, int(ceil(from.distance_to(to) * 4.0)))
		for s: int in range(1, steps + 1):
			out.append(from.lerp(to, float(s) / float(steps)))
	return out


const MEET_REACH: int = 12 ## the longest run beside a road that is pulled into one join


## A road drawn at a narrow angle would creep along the road it meets, joining it tile after tile. Its end turns straight in instead,
## so there is one clean junction. A road that is beside another for its whole length, or for a long way, stays as drawn.
static func meet(tiles: Array[Vector2i], roads: RoadGraph) -> Array[Vector2i]:
	var out: Array[Vector2i] = _meet_end(tiles, roads)
	out.reverse()
	out = _meet_end(out, roads)
	out.reverse()
	return out


static func _meet_end(tiles: Array[Vector2i], roads: RoadGraph) -> Array[Vector2i]:
	var out: Array[Vector2i] = tiles.duplicate()
	var n: int = tiles.size()
	var first: int = n
	while first > 0 and _road_beside(tiles[first - 1], roads, true).x >= 0:
		first -= 1
	if first == 0 or n - first < 3 or n - first > MEET_REACH:
		return out
	# Starting from the very end of a road is a choice: it carries on from that tile, whatever the angle.
	var mask: int = roads.get_neighbor_mask(tiles[n - 1]) if roads.has_road(tiles[n - 1]) else 0
	if roads.has_road(tiles[n - 1]) and (mask & (mask - 1)) == 0:
		return out
	# A road that crosses and carries on past is a crossing, not a creeping join.
	var on_road: bool = false
	for i: int in range(first, n):
		if on_road and not roads.has_road(tiles[i]):
			return out
		on_road = roads.has_road(tiles[i])
	out = tiles.slice(0, first + 1)
	if not roads.has_road(tiles[first]):
		out.append(_road_beside(tiles[first], roads, false))
	return out


## A road tile next to this one (or this one itself, when `itself` counts), or (-1, -1).
static func _road_beside(t: Vector2i, roads: RoadGraph, itself: bool) -> Vector2i:
	if itself and roads.has_road(t):
		return t
	for d: Vector2i in RoadGraph.DIRS:
		if roads.has_road(t + d):
			return t + d
	return Vector2i(-1, -1)


## For a free-angle or bent road: where its true line passes each tile, as an offset from the tile's middle (in tiles).
## Empty for every other shape, and for a line along the grid, which needs none.
static func true_offsets(shape: Shape, a: Vector2i, b: Vector2i, via: Vector2i, tiles: Array[Vector2i]) -> Dictionary:
	var bent: bool = shape == Shape.BEND and via.x >= 0
	if not bent and shape != Shape.FREE and shape != Shape.BEND:
		return {}
	if not bent and (a.x == b.x or a.y == b.y):
		return {}
	var line: Array[Vector2] = bend_line(a, via, b) if bent else ([Vector2(a), Vector2(b)] as Array[Vector2])
	var out: Dictionary = {}
	for t: Vector2i in tiles:
		var best: Vector2 = line[0]
		for i: int in range(1, line.size()):
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(t), line[i - 1], line[i])
			if near.distance_squared_to(Vector2(t)) < best.distance_squared_to(Vector2(t)):
				best = near
		out[t] = best - Vector2(t)
	return out


## A quarter-turn: leaves a along its longer side and arrives at b along the other, or the opposite way round when flipped.
static func curve(a: Vector2i, b: Vector2i, flip: bool, bounds: Rect2i) -> Array[Vector2i]:
	if a.x == b.x or a.y == b.y:
		return TilePicking.axis_line_to_tiles(a, b, bounds)
	var long_x: bool = absi(b.x - a.x) >= absi(b.y - a.y)
	var corner: Vector2i = Vector2i(b.x, a.y) if long_x != flip else Vector2i(a.x, b.y)
	return bezier(a, corner, b, bounds)


## A straight line at any angle, laid as the smallest staircase of joined tiles.
static func free_line(a: Vector2i, b: Vector2i, bounds: Rect2i) -> Array[Vector2i]:
	var mid: Vector2 = (Vector2(a) + Vector2(b)) * 0.5
	return _chain(_sample_quadratic(Vector2(a), mid, Vector2(b)), bounds)


static func bezier(a: Vector2i, control: Vector2i, b: Vector2i, bounds: Rect2i) -> Array[Vector2i]:
	return _chain(_sample_quadratic(Vector2(a), Vector2(control), Vector2(b)), bounds)


## Tiles of a ring around a centre, in clockwise order on the map (traffic keeps left here, so a roundabout turns clockwise).
static func ring(center: Vector2i, radius: int, bounds: Rect2i) -> Array[Vector2i]:
	if radius <= 1:
		var square: Array[Vector2i] = []
		for step: Vector2i in SMALL_RING:
			if not bounds.has_point(center + step):
				return []
			square.append(center + step)
		return square
	var r: float = float(radius)
	var points: Array[Vector2] = []
	var steps: int = int(ceil(TAU * r * 3.0))
	for i: int in range(steps + 1):
		var ang: float = TAU * float(i) / float(steps)
		points.append(Vector2(center) + Vector2(cos(ang), sin(ang)) * r)
	var out: Array[Vector2i] = _chain(points, Rect2i(-100000, -100000, 200000, 200000))
	# The first and last tile of a full turn are the same place.
	while out.size() > 1 and out[out.size() - 1] == out[0]:
		out.remove_at(out.size() - 1)
	if out.size() > 2 and absi(out[out.size() - 1].x - out[0].x) + absi(out[out.size() - 1].y - out[0].y) != 1:
		var gap: Vector2i = out[out.size() - 1]
		var fill: Vector2i = Vector2i(out[0].x, gap.y)
		if not out.has(fill):
			out.append(fill)
	for t: Vector2i in out:
		if not bounds.has_point(t):
			return []
	return out


static func _sample_quadratic(p0: Vector2, p1: Vector2, p2: Vector2) -> Array[Vector2]:
	var length: float = p0.distance_to(p1) + p1.distance_to(p2)
	var steps: int = maxi(2, int(ceil(length * 4.0)))
	var out: Array[Vector2] = []
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var u: float = 1.0 - t
		out.append(p0 * (u * u) + p1 * (2.0 * u * t) + p2 * (t * t))
	return out


## Rounds points to tiles and joins them with a corner tile wherever two consecutive tiles touch only diagonally.
static func _chain(points: Array[Vector2], bounds: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary = {}
	var prev_pt: Vector2 = Vector2.ZERO
	for p: Vector2 in points:
		var t: Vector2i = Vector2i(roundi(p.x), roundi(p.y))
		if not out.is_empty():
			var last: Vector2i = out[out.size() - 1]
			if t == last:
				prev_pt = p
				continue
			var step: Vector2i = t - last
			if absi(step.x) + absi(step.y) > 1:
				# Pick the corner nearer to where the curve really passes.
				var c1: Vector2i = Vector2i(t.x, last.y)
				var c2: Vector2i = Vector2i(last.x, t.y)
				var corner: Vector2i = c1 if Vector2(c1).distance_squared_to(p) <= Vector2(c2).distance_squared_to(p) else c2
				if absi(step.x) > 1 or absi(step.y) > 1:
					# A fast-moving sample: walk it tile by tile instead.
					for w: Vector2i in _walk(last, t):
						_push(out, seen, w, bounds)
					prev_pt = p
					continue
				_push(out, seen, corner, bounds)
		_push(out, seen, t, bounds)
		prev_pt = p
	return out


static func _walk(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var cur: Vector2i = from
	while cur != to:
		var d: Vector2i = to - cur
		if absi(d.x) >= absi(d.y):
			cur.x += signi(d.x)
		else:
			cur.y += signi(d.y)
		out.append(cur)
	return out


static func _push(out: Array[Vector2i], seen: Dictionary, t: Vector2i, bounds: Rect2i) -> void:
	if not bounds.has_point(t) or seen.has(t):
		return
	seen[t] = true
	out.append(t)
