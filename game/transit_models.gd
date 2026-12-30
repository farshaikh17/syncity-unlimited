class_name TransitModels
extends RefCounted
## The shapes of stops, stations, railway track and public transport vehicles.
## Local space: x runs along the street or track, y is up, z points out to the side.

const STEEL: Color = Color(0.34, 0.36, 0.39)
const DARK: Color = Color(0.17, 0.18, 0.20)
const GLASS: Color = Color(0.45, 0.60, 0.68)
const WINDOW: Color = Color(0.16, 0.24, 0.31)
const PAVING: Color = Color(0.66, 0.65, 0.62)
const EDGE: Color = Color(0.93, 0.92, 0.86)
const WHITE: Color = Color(0.92, 0.93, 0.94)
const BRICK: Color = Color(0.62, 0.32, 0.24)
const SLATE: Color = Color(0.29, 0.31, 0.36)
const TIMBER: Color = Color(0.46, 0.34, 0.23)


## A stop or station. `at` is the middle of its spot at ground height and `along` the way the line runs there.
static func stop(st: SurfaceTool, mode: String, at: Vector3, along: Vector3, out: Vector3, col: Color) -> void:
	var b: Basis = Basis(along, Vector3.UP, out)
	var xf: Transform3D = Transform3D(b, at)
	match mode:
		"bus":
			_shelter(st, xf, 3.2, col)
			_sign(st, xf, Vector3(2.1, 0.0, -0.4), col)
		"tram":
			box(st, xf, Vector3(0.0, 0.2, 0.0), Vector3(7.6, 0.4, 2.0), PAVING)
			box(st, xf, Vector3(0.0, 0.41, -0.9), Vector3(7.6, 0.05, 0.2), EDGE)
			_shelter(st, xf * Transform3D(Basis.IDENTITY, Vector3(-1.7, 0.3, 0.1)), 3.4, col)
			_shelter(st, xf * Transform3D(Basis.IDENTITY, Vector3(1.9, 0.3, 0.1)), 2.6, col)
			# Bright roof and tall sign read at normal camera distance, without widening the platform.
			box(st, xf, Vector3(0.0, 3.14, 0.15), Vector3(7.1, 0.12, 1.55), Color("#edbf43"))
			_sign(st, xf, Vector3(3.6, 0.3, -0.5), col)
			box(st, xf, Vector3(3.6, 3.9, -0.5), Vector3(0.95, 0.50, 0.22), Color("#edbf43"))
		"metro":
			_metro(st, xf, col)
		"train", "highspeed":
			_station(st, xf, col)
		"ferry":
			_pier(st, xf, col)


static func _shelter(st: SurfaceTool, xf: Transform3D, length: float, col: Color) -> void:
	var half: float = length * 0.5
	box(st, xf, Vector3(0.0, 0.07, 0.1), Vector3(length + 0.6, 0.14, 1.9), PAVING)
	for x: float in [-half, 0.0, half]:
		box(st, xf, Vector3(x, 1.4, 0.75), Vector3(0.1, 2.6, 0.1), STEEL)
	box(st, xf, Vector3(0.0, 1.45, 0.78), Vector3(length, 1.7, 0.05), GLASS)
	for x: float in [-half, half]:
		box(st, xf, Vector3(x, 1.45, 0.3), Vector3(0.05, 1.7, 0.85), GLASS)
	box(st, xf, Vector3(0.0, 2.76, 0.15), Vector3(length + 0.4, 0.14, 1.7), WHITE)
	box(st, xf, Vector3(0.0, 2.72, -0.72), Vector3(length + 0.42, 0.24, 0.08), col)
	box(st, xf, Vector3(0.0, 0.62, 0.45), Vector3(length - 0.8, 0.1, 0.45), TIMBER)


static func _sign(st: SurfaceTool, xf: Transform3D, at: Vector3, col: Color) -> void:
	box(st, xf, at + Vector3(0.0, 1.5, 0.0), Vector3(0.12, 3.0, 0.12), STEEL)
	box(st, xf, at + Vector3(0.0, 3.25, 0.0), Vector3(0.8, 0.8, 0.14), col)
	box(st, xf, at + Vector3(0.0, 3.25, 0.0), Vector3(0.5, 0.18, 0.18), WHITE)


## Stairs going down under a glass canopy, with a tall sign beside them.
static func _metro(st: SurfaceTool, xf: Transform3D, col: Color) -> void:
	box(st, xf, Vector3(0.0, 0.1, 0.0), Vector3(7.0, 0.2, 6.0), PAVING)
	box(st, xf, Vector3(0.0, 0.22, 0.0), Vector3(4.6, 0.05, 2.8), DARK)
	for i: int in range(5):
		box(st, xf, Vector3(1.8 - float(i) * 0.75, 0.25, 0.0), Vector3(0.3, 0.04, 2.6), PAVING.darkened(0.12 * float(i)))
	for z: float in [-1.55, 1.55]:
		box(st, xf, Vector3(0.0, 0.75, z), Vector3(4.8, 1.1, 0.16), WHITE)
		box(st, xf, Vector3(0.0, 1.36, z), Vector3(4.9, 0.14, 0.22), col)
		for x: float in [-2.3, 2.3]:
			box(st, xf, Vector3(x, 1.9, z), Vector3(0.14, 1.6, 0.14), STEEL)
	box(st, xf, Vector3(-2.35, 0.75, 0.0), Vector3(0.16, 1.1, 3.1), WHITE)
	roof(st, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.7, 0.0)), 5.4, 3.8, 0.75, GLASS)
	box(st, xf, Vector3(0.0, 3.47, 0.0), Vector3(5.5, 0.1, 0.18), col)
	box(st, xf, Vector3(3.0, 2.2, -2.3), Vector3(0.22, 4.2, 0.22), STEEL)
	box(st, xf, Vector3(3.0, 4.8, -2.3), Vector3(1.2, 1.2, 0.3), col)
	for x: float in [-0.3, 0.3]:
		box(st, xf, Vector3(3.0 + x, 4.8, -2.3), Vector3(0.16, 0.8, 0.34), WHITE)
	box(st, xf, Vector3(3.0, 4.95, -2.3), Vector3(0.5, 0.18, 0.34), WHITE)


## A platform on each side of the track under its own roof, a footbridge across and a small brick hall.
static func _station(st: SurfaceTool, xf: Transform3D, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		box(st, xf, Vector3(0.0, 0.4, s * 2.9), Vector3(14.0, 0.8, 2.4), PAVING)
		box(st, xf, Vector3(0.0, 0.82, s * 1.82), Vector3(14.0, 0.06, 0.22), EDGE)
		for x: float in [-3.0, 0.5, 4.0]:
			box(st, xf, Vector3(x, 2.2, s * 3.4), Vector3(0.16, 2.8, 0.16), STEEL)
		box(st, xf, Vector3(0.5, 3.68, s * 3.0), Vector3(9.0, 0.14, 2.5), SLATE)
		box(st, xf, Vector3(0.5, 3.58, s * 1.76), Vector3(9.05, 0.3, 0.08), col)
		box(st, xf, Vector3(2.4, 1.05, s * 3.4), Vector3(1.6, 0.45, 0.5), TIMBER)
		# Footbridge stair tower at one end of the platform.
		box(st, xf, Vector3(-5.4, 2.9, s * 3.3), Vector3(1.8, 4.2, 1.6), BRICK)
		box(st, xf, Vector3(-5.4, 3.6, s * 4.13), Vector3(0.9, 1.6, 0.08), WINDOW)
		box(st, xf, Vector3(-5.4, 6.5, s * 3.3), Vector3(2.1, 0.2, 1.9), SLATE)
		box(st, xf, Vector3(-5.4, 5.65, s * 3.3), Vector3(1.7, 1.5, 1.5), GLASS)
	box(st, xf, Vector3(-5.4, 4.95, 0.0), Vector3(1.5, 0.22, 5.0), STEEL)
	box(st, xf, Vector3(-5.4, 5.65, 0.0), Vector3(1.4, 1.1, 5.0), GLASS)
	box(st, xf, Vector3(-5.4, 6.28, 0.0), Vector3(1.7, 0.16, 5.0), col)
	# Ticket hall behind the far platform.
	var hall: Transform3D = xf * Transform3D(Basis.IDENTITY, Vector3(1.0, 0.0, 5.6))
	box(st, hall, Vector3(0.0, 2.1, 0.0), Vector3(7.0, 4.2, 3.0), BRICK)
	box(st, hall, Vector3(0.0, 4.3, 0.0), Vector3(7.3, 0.2, 3.3), EDGE)
	roof(st, hall * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.4, 0.0)), 7.2, 3.4, 1.7, SLATE)
	for x: float in [-2.6, -1.3, 1.3, 2.6]:
		for z: float in [-1.52, 1.52]:
			box(st, hall, Vector3(x, 2.2, z), Vector3(0.75, 1.5, 0.08), WINDOW)
			box(st, hall, Vector3(x, 3.05, z), Vector3(0.95, 0.14, 0.12), EDGE)
	box(st, hall, Vector3(0.0, 1.2, 1.54), Vector3(1.3, 2.4, 0.08), DARK)
	box(st, hall, Vector3(0.0, 2.65, 1.9), Vector3(2.2, 0.14, 0.9), col)
	box(st, hall, Vector3(0.0, 3.4, 1.56), Vector3(0.9, 0.9, 0.08), WHITE)
	box(st, hall, Vector3(0.0, 3.5, 1.62), Vector3(0.08, 0.35, 0.04), DARK)


static func _pier(st: SurfaceTool, xf: Transform3D, col: Color) -> void:
	box(st, xf, Vector3(0.0, 0.45, 0.0), Vector3(7.4, 0.3, 7.4), TIMBER)
	for i: int in range(6):
		box(st, xf, Vector3(-3.0 + float(i) * 1.2, 0.62, 0.0), Vector3(0.06, 0.02, 7.4), TIMBER.darkened(0.3))
	for x: float in [-3.5, 0.0, 3.5]:
		for z: float in [-3.5, 3.5]:
			box(st, xf, Vector3(x, -0.4, z), Vector3(0.35, 2.0, 0.35), TIMBER.darkened(0.35))
			box(st, xf, Vector3(x, 0.85, z), Vector3(0.3, 0.5, 0.3), DARK)
	box(st, xf, Vector3(0.0, 1.9, 0.6), Vector3(4.2, 2.6, 2.8), WHITE)
	box(st, xf, Vector3(0.0, 1.9, -0.82), Vector3(3.2, 1.2, 0.08), WINDOW)
	box(st, xf, Vector3(0.0, 3.1, 0.6), Vector3(4.4, 0.24, 3.0), col)
	roof(st, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.22, 0.6)), 4.8, 3.4, 1.2, SLATE)


## Railway: a stone bed, sleepers and two steel rails along the route. The route points are rail height.
static func railway(st: SurfaceTool, pts: PackedVector3Array) -> void:
	var run: float = 0.0
	var next_sleeper: float = 0.6
	for i: int in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var seg: float = a.distance_to(b)
		if seg < 0.001:
			continue
		var along: Vector3 = (b - a) / seg
		var side: Vector3 = Vector3(-along.z, 0.0, along.x).normalized()
		var bed: Color = Color(0.50, 0.47, 0.43)
		_strip(st, a, b, side, -1.35, 1.35, -0.06, -0.06, bed)
		_strip(st, a, b, side, -1.9, -1.35, -0.4, -0.06, bed.darkened(0.18))
		_strip(st, a, b, side, 1.35, 1.9, -0.06, -0.4, bed.darkened(0.18))
		for s: float in [-0.72, 0.72]:
			_strip(st, a, b, side, s - 0.08, s + 0.08, 0.1, 0.1, Color(0.74, 0.75, 0.78))
			_strip(st, a, b, side, s - 0.16, s - 0.08, -0.04, -0.04, Color(0.36, 0.25, 0.19))
			_strip(st, a, b, side, s + 0.08, s + 0.16, -0.04, -0.04, Color(0.36, 0.25, 0.19))
		while next_sleeper < run + seg:
			var at: Vector3 = a + along * (next_sleeper - run)
			_strip(st, at - along * 0.16, at + along * 0.16, side, -1.15, 1.15, -0.03, -0.03, Color(0.27, 0.20, 0.15))
			next_sleeper += 0.85
		run += seg


static func _strip(st: SurfaceTool, a: Vector3, b: Vector3, side: Vector3, from: float, to: float, y_from: float, y_to: float, col: Color) -> void:
	var p: Vector3 = side * from + Vector3(0.0, y_from, 0.0)
	var q: Vector3 = side * to + Vector3(0.0, y_to, 0.0)
	quad(st, a + p, a + q, b + q, b + p, Vector3.UP, col)


## A bus, tram car set or train. +Z is the way it drives and the floor of the road or rail is y = 0.
static func vehicle(st: SurfaceTool, mode: String, col: Color) -> void:
	var xf: Transform3D = Transform3D.IDENTITY
	match mode:
		"bus":
			_car(st, xf, 0.0, 9.0, 2.4, col, true)
		"tram":
			for k: int in range(2):
				_car(st, xf, -4.6 + float(k) * 9.2, 8.8, 2.3, col, false)
			box(st, xf, Vector3(0.0, 1.8, 0.0), Vector3(2.0, 2.2, 0.6), DARK)
			box(st, xf, Vector3(0.0, 3.55, 2.0), Vector3(0.12, 0.9, 0.12), DARK)
			box(st, xf, Vector3(0.0, 4.0, 2.0), Vector3(1.6, 0.08, 0.12), DARK)
		"train", "highspeed":
			for k: int in range(4):
				_car(st, xf, -14.4 + float(k) * 9.6, 9.1, 2.7, col, false)
			for s: float in [-1.0, 1.0]:
				box(st, xf, Vector3(0.0, 1.45, s * 19.05), Vector3(2.5, 1.0, 0.25), Color(0.95, 0.76, 0.18))


static func _car(st: SurfaceTool, xf: Transform3D, z: float, length: float, width: float, col: Color, tyres: bool) -> void:
	box(st, xf, Vector3(0.0, 1.25, z), Vector3(width, 1.5, length), col)
	box(st, xf, Vector3(0.0, 2.4, z), Vector3(width - 0.06, 0.85, length - 0.1), WINDOW)
	for i: int in range(5):
		box(st, xf, Vector3(0.0, 2.4, z - length * 0.5 + 0.15 + float(i) * (length - 0.3) * 0.25), Vector3(width, 0.85, 0.2), col)
	box(st, xf, Vector3(0.0, 2.98, z), Vector3(width, 0.36, length), WHITE)
	box(st, xf, Vector3(0.0, 3.26, z), Vector3(width * 0.55, 0.2, length * 0.55), STEEL)
	for end: float in [-0.34, 0.34]:
		if tyres:
			box(st, xf, Vector3(0.0, 0.45, z + end * length), Vector3(width + 0.08, 0.8, 1.0), DARK)
		else:
			box(st, xf, Vector3(0.0, 0.35, z + end * length), Vector3(width - 0.6, 0.55, 2.0), DARK)


## A gable roof on a rectangle `length` by `depth`, ridge along x.
static func roof(st: SurfaceTool, xf: Transform3D, length: float, depth: float, rise: float, col: Color) -> void:
	var x: float = length * 0.5
	var z: float = depth * 0.5
	var r0: Vector3 = xf * Vector3(-x, rise, 0.0)
	var r1: Vector3 = xf * Vector3(x, rise, 0.0)
	for s: float in [-1.0, 1.0]:
		var e0: Vector3 = xf * Vector3(-x, 0.0, z * s)
		var e1: Vector3 = xf * Vector3(x, 0.0, z * s)
		quad(st, e0, e1, r1, r0, xf.basis * Vector3(0.0, depth * 0.5, rise * s), col)
		_tri(st, xf * Vector3(x * s, 0.0, -z), xf * Vector3(x * s, 0.0, z), xf * Vector3(x * s, rise, 0.0), xf.basis * Vector3(s, 0.0, 0.0), col.darkened(0.25))


static func box(st: SurfaceTool, xf: Transform3D, center: Vector3, size: Vector3, col: Color) -> void:
	var h: Vector3 = size * 0.5
	var p: Array[Vector3] = []
	for y: float in [-h.y, h.y]:
		for c: Vector2 in [Vector2(-h.x, -h.z), Vector2(h.x, -h.z), Vector2(h.x, h.z), Vector2(-h.x, h.z)]:
			p.append(xf * (center + Vector3(c.x, y, c.y)))
	var up: Vector3 = xf.basis.y
	quad(st, p[4], p[5], p[6], p[7], up, col)
	quad(st, p[3], p[2], p[6], p[7], xf.basis.z, col.darkened(0.08))
	quad(st, p[1], p[0], p[4], p[5], -xf.basis.z, col.darkened(0.08))
	quad(st, p[2], p[1], p[5], p[6], xf.basis.x, col.darkened(0.14))
	quad(st, p[0], p[3], p[7], p[4], -xf.basis.x, col.darkened(0.14))


## Corners go round the quad; `normal` says which side is seen.
static func quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, normal: Vector3, col: Color) -> void:
	_tri(st, p0, p1, p2, normal, col)
	_tri(st, p0, p2, p3, normal, col)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, col: Color) -> void:
	# Godot shows the side from which the corners run clockwise.
	var flip: bool = (b - a).cross(c - a).dot(normal) > 0.0
	for p: Vector3 in ([a, c, b] if flip else [a, b, c]):
		st.set_color(col)
		st.add_vertex(p)
