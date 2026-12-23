class_name StreetEdges
extends RefCounted
## Where the kerb runs on a road tile: straight sides, rounded street corners, bends and turning circles.
## Everything is flat (x, z) in metres from the middle of the tile. Each line is a pair of rows: the kerb, and the edge of the plot behind it.

## The pavement stands this high above the ground; the road surface lies at ROAD_TOP.
const ROAD_TOP: float = 0.20
const WALK_TOP: float = 0.33
const KERB_W: float = 0.20
const CORNER_RADIUS: float = 1.25
const CIRCLE: float = 0.42 ## radius of the turning circle at a dead end, as a share of the tile

const HALF_WIDTH: Dictionary = {"highway": 0.46, "avenue": 0.40, "road": 0.34, "street": 0.30, "boulevard": 0.43, "grand_boulevard": 0.45, "expressway": 0.48}


## Half the width of the road surface, in metres.
static func half_width(road_type: String, tile_size: float) -> float:
	return tile_size * float(HALF_WIDTH.get(road_type, 0.30))


## All kerb lines of a tile. `widths` is the half width where each arm (north, east, south, west) leaves the tile, or 0 for a closed side.
static func lines(widths: PackedFloat32Array, own: float, tile_size: float) -> Array[Array]:
	var h: float = tile_size * 0.5
	var open: Array[int] = []
	for i: int in range(4):
		if widths[i] > 0.0:
			open.append(i)
	var out: Array[Array] = []
	if open.size() < 2:
		out.append(_turning_circle(open[0] if not open.is_empty() else -1, widths[open[0]] if not open.is_empty() else 0.0, h))
		return out
	if open.size() == 2 and (open[1] - open[0]) % 2 == 1:
		var first: int = open[1] if open[1] - open[0] == 3 else open[0]
		return _bend(first, own, h)
	for i: int in range(4):
		var next: int = (i + 1) % 4
		if widths[i] > 0.0 and widths[next] > 0.0:
			out.append(_corner(i, widths[i], widths[next], h))
		if widths[i] <= 0.0:
			# A closed side: the kerb runs straight past it, from the arm before to the arm after.
			var side: Vector2 = Vector2(RoadGraph.DIRS[i])
			var along: Vector2 = Vector2(RoadGraph.DIRS[next])
			var a: float = widths[(i + 3) % 4]
			var b: float = widths[next]
			out.append([PackedVector2Array([side * a - along * h, side * b + along * h]), PackedVector2Array([side * h - along * h, side * h + along * h])])
	return out


## The rounded corner between arm i and the next one clockwise.
static func _corner(i: int, width_a: float, width_b: float, h: float) -> Array:
	var da: Vector2 = Vector2(RoadGraph.DIRS[i])
	var db: Vector2 = Vector2(RoadGraph.DIRS[(i + 1) % 4])
	var r: float = minf(CORNER_RADIUS, minf(h - width_a, h - width_b) * 0.92)
	var centre: Vector2 = da * (width_b + r) + db * (width_a + r)
	var kerb: PackedVector2Array = PackedVector2Array([da * h + db * width_a])
	for k: int in range(5):
		var a: float = PI * 0.5 * float(k) / 4.0
		kerb.append(centre - db * r * cos(a) - da * r * sin(a))
	kerb.append(da * width_b + db * h)
	return [kerb, _same(da * h + db * h, kerb.size())]


static func _bend(i: int, own: float, h: float) -> Array[Array]:
	var pivot: Vector2 = (Vector2(RoadGraph.DIRS[i]) + Vector2(RoadGraph.DIRS[(i + 1) % 4])) * h
	var from: float = (-pivot).angle() - PI * 0.25
	var near: PackedVector2Array = PackedVector2Array()
	var far: PackedVector2Array = PackedVector2Array()
	var rim: PackedVector2Array = PackedVector2Array()
	for k: int in range(9):
		var d: Vector2 = Vector2.from_angle(from + PI * 0.5 * float(k) / 8.0)
		near.append(pivot + d * (h - own))
		far.append(pivot + d * (h + own))
		rim.append(pivot + d * h * 2.0)
	return [[near, _same(pivot, near.size())], [far, rim]]


static func _turning_circle(arm: int, width: float, h: float) -> Array:
	var r: float = h * 2.0 * CIRCLE
	var kerb: PackedVector2Array = PackedVector2Array()
	var rim: PackedVector2Array = PackedVector2Array()
	var gap: float = 0.0
	var start: float = 0.0
	if arm >= 0:
		var d: Vector2 = Vector2(RoadGraph.DIRS[arm])
		var side: Vector2 = Vector2(-d.y, d.x)
		gap = asin(minf(width / r, 0.96))
		start = d.angle()
		kerb.append(d * h + side * width)
		rim.append(d * h + side * h)
	for k: int in range(17):
		var out: Vector2 = Vector2.from_angle(start + gap + (TAU - gap * 2.0) * float(k) / 16.0)
		kerb.append(out * r)
		rim.append(out * (h / maxf(absf(out.x), absf(out.y))))
	if arm >= 0:
		var d: Vector2 = Vector2(RoadGraph.DIRS[arm])
		var side: Vector2 = Vector2(-d.y, d.x)
		kerb.append(d * h - side * width)
		rim.append(d * h - side * h)
	return [kerb, rim]


static func _same(p: Vector2, n: int) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(n)
	out.fill(p)
	return out
