class_name SkyTrain
extends RefCounted
## The shapes of the sky train: a rail on tall legs above the streets, stations over the road and the train that hugs the rail.

const HEIGHT_M: float = 9.0 # over the road, or over the bridge the road is on; lamps, trucks and street trees fit under it
const BEAM: Color = Color(0.86, 0.88, 0.90)
const LEG: Color = Color(0.70, 0.73, 0.76)
const GLASS: Color = Color(0.14, 0.22, 0.28)
const LEG_EVERY: int = 3


## The height of the rail over every tile of a route. It keeps clear of the highest road near it, and climbs and drops gently.
static func rail_heights(ground: PackedFloat32Array) -> PackedFloat32Array:
	var high: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(ground.size()):
		var top: float = -INF
		for k: int in range(maxi(0, i - 4), mini(ground.size(), i + 5)):
			top = maxf(top, ground[k])
		high.append(top)
	var out: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(high.size()):
		var total: float = 0.0
		var count: int = 0
		for k: int in range(maxi(0, i - 3), mini(high.size(), i + 4)):
			total += high[k]
			count += 1
		out.append(total / float(count) + HEIGHT_M)
	return out


## The rail along smoothed route points, with a strip in the line's own colour on both sides.
static func rail(st: SurfaceTool, pts: PackedVector3Array, col: Color) -> void:
	for i: int in range(1, pts.size()):
		var flat: Vector3 = Vector3(pts[i].x - pts[i - 1].x, 0.0, pts[i].z - pts[i - 1].z)
		if flat.length_squared() < 0.0001:
			continue
		var side: Vector3 = Vector3(-flat.z, 0.0, flat.x).normalized()
		_bar(st, pts[i - 1], pts[i], side, 0.45, 0.0, -1.1, BEAM)
		_bar(st, pts[i - 1], pts[i], side, 0.48, -0.45, -0.7, col)


## A frame over the road: a leg on each pavement and a beam across, so cars drive through.
static func legs(st: SurfaceTool, rail_at: Vector3, ground_y: float, along: Vector3, reach: float) -> void:
	var side: Vector3 = Vector3(-along.z, 0.0, along.x)
	var top: float = rail_at.y - 1.1
	_block(st, Vector3(rail_at.x, top - 0.35, rail_at.z), along, Vector3(reach * 2.0 + 0.6, 0.7, 0.7), LEG)
	for s: float in [-1.0, 1.0]:
		var foot: Vector3 = Vector3(rail_at.x, 0.0, rail_at.z) + side * reach * s
		_block(st, Vector3(foot.x, (ground_y + top) * 0.5 - 0.2, foot.z), along, Vector3(0.55, top - ground_y + 0.2, 0.55), LEG)


## A station over the road: a platform on each side of the rail, a glass roof and stairs down to both pavements.
static func station(st: SurfaceTool, rail_at: Vector3, ground_y: float, along: Vector3, reach: float, col: Color) -> void:
	var side: Vector3 = Vector3(-along.z, 0.0, along.x)
	for end: float in [-6.5, 6.5]:
		legs(st, rail_at + along * end - Vector3(0.0, 1.0, 0.0), ground_y, along, reach)
	for s: float in [-1.0, 1.0]:
		var mid: Vector3 = rail_at + side * s * 2.95
		_block(st, mid + Vector3(0.0, -0.75, 0.0), along, Vector3(2.5, 0.5, 18.0), BEAM)
		_block(st, mid + side * s * 1.2 + Vector3(0.0, 0.35, 0.0), along, Vector3(0.12, 1.7, 18.0), GLASS.lightened(0.35))
		_block(st, mid + side * s * 1.2 + Vector3(0.0, -0.75, 0.0), along, Vector3(0.16, 0.56, 18.1), col)
		for end: float in [-7.0, 0.0, 7.0]:
			_block(st, mid + side * s * 1.1 + along * end + Vector3(0.0, 1.9, 0.0), along, Vector3(0.2, 4.8, 0.2), LEG)
		# Stairs along the pavement, from one end of the platform down to the street.
		var high: Vector3 = mid + side * s * 0.4 + along * 9.0 * s + Vector3(0.0, -0.6, 0.0)
		var low: Vector3 = Vector3(high.x, ground_y + 0.1, high.z) + along * 9.0 * s
		_bar(st, high, low, side, 0.6, 0.0, -0.35, LEG)
	_block(st, rail_at + Vector3(0.0, 4.45, 0.0), along, Vector3(8.6, 0.25, 18.6), BEAM)
	_block(st, rail_at + Vector3(0.0, 4.62, 0.0), along, Vector3(3.2, 0.2, 18.8), col)


## Three rounded cars that hang over both sides of the rail. The floor is at the origin, which runs on top of the rail.
static func train(st: SurfaceTool, col: Color) -> void:
	var white: Color = Color(0.94, 0.95, 0.96)
	var ahead: Vector3 = Vector3(0.0, 0.0, 1.0)
	for k: int in range(3):
		var z: float = -5.7 + float(k) * 5.7
		_block(st, Vector3(0.0, 1.25, z), ahead, Vector3(2.3, 2.0, 5.5), white)
		_block(st, Vector3(0.0, 2.35, z), ahead, Vector3(1.7, 0.25, 5.3), white)
		_block(st, Vector3(0.0, 1.55, z), ahead, Vector3(2.36, 0.8, 4.9), GLASS)
		_block(st, Vector3(0.0, 0.75, z), ahead, Vector3(2.38, 0.28, 5.52), col)
		for s: float in [-1.0, 1.0]:
			_block(st, Vector3(0.82 * s, -0.1, z), ahead, Vector3(0.5, 0.8, 5.2), Color(0.32, 0.35, 0.38))
	for s: float in [-1.0, 1.0]:
		_block(st, Vector3(0.0, 1.1, s * 8.9), ahead, Vector3(1.9, 1.5, 1.0), white)
		_block(st, Vector3(0.0, 1.5, s * 9.0), ahead, Vector3(1.6, 0.6, 1.0), GLASS)


## A beam from one point to another, `half` wide to each side, between two heights measured from the points.
static func _bar(st: SurfaceTool, a: Vector3, b: Vector3, side: Vector3, half: float, top: float, bottom: float, col: Color) -> void:
	var up: Vector3 = Vector3(0.0, top, 0.0)
	var down: Vector3 = Vector3(0.0, bottom, 0.0)
	var w: Vector3 = side * half
	_quad(st, a - w + up, a + w + up, b + w + up, b - w + up, col)
	_quad(st, a + w + down, a - w + down, b - w + down, b + w + down, col.darkened(0.35))
	_quad(st, a + w + up, a + w + down, b + w + down, b + w + up, col.darkened(0.12))
	_quad(st, a - w + down, a - w + up, b - w + up, b - w + down, col.darkened(0.12))


## A box turned along the route: size is (across, high, along).
static func _block(st: SurfaceTool, mid: Vector3, along: Vector3, size: Vector3, col: Color) -> void:
	var side: Vector3 = Vector3(-along.z, 0.0, along.x)
	var half: Vector3 = along * size.z * 0.5
	var a: Vector3 = mid - half
	var b: Vector3 = mid + half
	_bar(st, a, b, side, size.x * 0.5, size.y * 0.5, -size.y * 0.5, col)
	var w: Vector3 = side * size.x * 0.5
	var up: Vector3 = Vector3(0.0, size.y * 0.5, 0.0)
	_quad(st, a - w - up, a + w - up, a + w + up, a - w + up, col.darkened(0.2))
	_quad(st, b + w - up, b - w - up, b - w + up, b + w + up, col.darkened(0.2))


static func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color) -> void:
	for p: Vector3 in [p0, p2, p1, p0, p3, p2]:
		st.set_color(col)
		st.add_vertex(p)
