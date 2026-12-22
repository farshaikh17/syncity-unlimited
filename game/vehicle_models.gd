class_name VehicleModels
extends RefCounted
## Original low-poly vehicle and pedestrian meshes. Vehicles face -Z with wheels on y = 0; UV2.x carries the material part.

enum Body { HATCHBACK, SEDAN, SUV, ESTATE, PICKUP, VAN, TAXI, BUS, TRUCK }
enum Part { PAINT, GLASS, DARK, HEADLIGHT, TAILLIGHT, TRIM, TAXI_SIGN }

## length, width, body height, cabin height, cabin front, cabin back (fractions of length from the nose)
const SPECS: Dictionary = {
	Body.HATCHBACK: [3.7, 1.66, 0.62, 0.60, 0.26, 0.97],
	Body.SEDAN: [4.5, 1.74, 0.60, 0.54, 0.28, 0.82],
	Body.SUV: [4.6, 1.86, 0.78, 0.66, 0.26, 0.98],
	Body.ESTATE: [4.7, 1.76, 0.60, 0.56, 0.28, 0.97],
	Body.PICKUP: [5.1, 1.88, 0.78, 0.66, 0.26, 0.56],
	Body.TAXI: [4.5, 1.74, 0.60, 0.56, 0.28, 0.82],
}
const LENGTHS: Dictionary = {Body.VAN: 5.2, Body.BUS: 9.6, Body.TRUCK: 7.2}

static var _cache: Dictionary = {}


static func body_length(body: Body) -> float:
	return float((SPECS[body] as Array)[0]) if SPECS.has(body) else float(LENGTHS[body])


static func get_mesh(body: Body) -> ArrayMesh:
	if _cache.has(body):
		return _cache[body] as ArrayMesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match body:
		Body.VAN:
			_van(st)
		Body.BUS:
			_bus(st)
		Body.TRUCK:
			_truck(st)
		_:
			_car(st, SPECS[body] as Array, body)
	var mesh: ArrayMesh = st.commit()
	_cache[body] = mesh
	return mesh


static func _car(st: SurfaceTool, spec: Array, body: Body) -> void:
	var l: float = float(spec[0])
	var w: float = float(spec[1])
	var bh: float = float(spec[2])
	var ch: float = float(spec[3])
	var z0: float = -l * 0.5
	var base: float = 0.26
	var top: float = base + bh
	# Lower body with tapered nose and tail
	_hull(st, z0, z0 + l, w * 0.5, w * 0.46, base, top, 0.16, 0.10, Part.PAINT)
	# Glasshouse, then a painted roof cap
	var c0: float = z0 + l * float(spec[4])
	var c1: float = z0 + l * float(spec[5])
	_hull(st, c0, c1, w * 0.46, w * 0.37, top, top + ch * 0.86, ch * 0.95, 0.20 if c1 > z0 + l * 0.9 else ch * 0.7, Part.GLASS)
	var roof0: float = c0 + ch * 0.90
	var roof1: float = c1 - (0.18 if c1 > z0 + l * 0.9 else ch * 0.62)
	_box(st, Vector3(0.0, top + ch * 0.89, (roof0 + roof1) * 0.5), Vector3(w * 0.76, ch * 0.14, roof1 - roof0), Part.PAINT)
	for sx: float in [-1.0, 1.0]:
		_box(st, Vector3(sx * w * 0.415, top + ch * 0.40, (roof0 + roof1) * 0.5), Vector3(0.08, ch * 0.86, 0.10), Part.PAINT)
	if body == Body.PICKUP:
		var b0: float = c1 + 0.08
		_box(st, Vector3(0.0, top + 0.005, (b0 + z0 + l - 0.1) * 0.5), Vector3(w * 0.80, 0.03, z0 + l - 0.1 - b0), Part.DARK)
	if body == Body.TAXI:
		_box(st, Vector3(0.0, top + ch + 0.10, (roof0 + roof1) * 0.5), Vector3(0.62, 0.18, 0.24), Part.TAXI_SIGN)
	_lights_and_wheels(st, l, w, base + bh * 0.58, 0.32, l * 0.31)


static func _van(st: SurfaceTool) -> void:
	var l: float = 5.2
	_hull(st, -l * 0.5, l * 0.5, 0.98, 0.94, 0.30, 1.15, 0.12, 0.02, Part.PAINT)
	_hull(st, -l * 0.5 + 0.55, l * 0.5, 0.95, 0.86, 1.15, 2.25, 0.72, 0.04, Part.PAINT)
	_box(st, Vector3(0.0, 1.62, -l * 0.5 + 0.88), Vector3(1.66, 0.62, 0.52), Part.GLASS)
	_box(st, Vector3(0.0, 1.62, -l * 0.5 + 1.55), Vector3(1.88, 0.52, 0.80), Part.GLASS)
	_lights_and_wheels(st, l, 1.96, 0.82, 0.35, l * 0.31)


static func _bus(st: SurfaceTool) -> void:
	var l: float = 9.6
	_hull(st, -l * 0.5, l * 0.5, 1.22, 1.22, 0.36, 1.30, 0.03, 0.03, Part.PAINT)
	_hull(st, -l * 0.5 + 0.02, l * 0.5 - 0.02, 1.20, 1.18, 1.30, 2.45, 0.10, 0.04, Part.GLASS)
	_hull(st, -l * 0.5 + 0.06, l * 0.5 - 0.04, 1.22, 1.14, 2.45, 2.95, 0.12, 0.08, Part.PAINT)
	for i: int in range(6):
		for sx: float in [-1.0, 1.0]:
			_box(st, Vector3(sx * 1.19, 1.88, -l * 0.5 + 1.5 + float(i) * 1.5), Vector3(0.06, 1.16, 0.12), Part.PAINT)
	_box(st, Vector3(0.0, 2.68, -l * 0.5 + 0.05), Vector3(1.5, 0.30, 0.10), Part.TAXI_SIGN)
	_box(st, Vector3(0.0, 3.05, 1.2), Vector3(1.4, 0.24, 2.0), Part.TRIM)
	_lights_and_wheels(st, l, 2.44, 0.80, 0.46, l * 0.31)


static func _truck(st: SurfaceTool) -> void:
	var l: float = 7.2
	_box(st, Vector3(0.0, 0.62, 0.0), Vector3(1.5, 0.24, l - 0.4), Part.DARK)
	_hull(st, -l * 0.5, -l * 0.5 + 1.75, 1.12, 1.06, 0.40, 1.35, 0.06, 0.0, Part.PAINT)
	_hull(st, -l * 0.5 + 0.05, -l * 0.5 + 1.75, 1.08, 0.98, 1.35, 2.35, 0.34, 0.0, Part.PAINT)
	_box(st, Vector3(0.0, 1.80, -l * 0.5 + 0.22), Vector3(1.84, 0.70, 0.30), Part.GLASS)
	_box(st, Vector3(0.0, 1.80, -l * 0.5 + 0.95), Vector3(2.10, 0.60, 0.70), Part.GLASS)
	_box(st, Vector3(0.0, 1.95, 0.95), Vector3(2.30, 2.40, 5.10), Part.TRIM)
	_box(st, Vector3(0.0, 1.30, 0.95), Vector3(2.33, 0.22, 5.12), Part.PAINT)
	_lights_and_wheels(st, l, 2.24, 0.82, 0.46, l * 0.31)


static func _lights_and_wheels(st: SurfaceTool, l: float, w: float, y: float, wheel_r: float, wheel_z: float) -> void:
	for sx: float in [-1.0, 1.0]:
		_box(st, Vector3(sx * w * 0.35, y, -l * 0.5 + 0.03), Vector3(w * 0.20, 0.15, 0.16), Part.HEADLIGHT)
		_box(st, Vector3(sx * w * 0.37, y + 0.02, l * 0.5 - 0.03), Vector3(w * 0.17, 0.15, 0.12), Part.TAILLIGHT)
		for sz: float in [-1.0, 1.0]:
			_wheel(st, Vector3(sx * (w * 0.5 - 0.09), wheel_r, sz * wheel_z), wheel_r)
	_box(st, Vector3(0.0, 0.34, 0.0), Vector3(w * 0.98, 0.14, l * 0.99), Part.DARK)


static func _wheel(st: SurfaceTool, c: Vector3, r: float) -> void:
	const SIDES: int = 10
	for i: int in range(SIDES):
		var a0: float = float(i) / float(SIDES) * TAU
		var a1: float = float(i + 1) / float(SIDES) * TAU
		var p0: Vector3 = Vector3(0.0, cos(a0), sin(a0)) * r
		var p1: Vector3 = Vector3(0.0, cos(a1), sin(a1)) * r
		var hx: Vector3 = Vector3(0.12, 0.0, 0.0)
		_face(st, [c + p0 - hx, c + p1 - hx, c + p1 + hx, c + p0 + hx], (p0 + p1).normalized(), Part.DARK)
		for s: float in [-1.0, 1.0]:
			_face(st, [c + hx * s, c + p0 + hx * s, c + p1 + hx * s], Vector3(s, 0.0, 0.0), Part.DARK)
			_face(st, [c + hx * s * 1.06, c + p0 * 0.55 + hx * s * 1.06, c + p1 * 0.55 + hx * s * 1.06], Vector3(s, 0.0, 0.0), Part.TRIM)


## Box whose top is narrower and pulled in at the front and rear, which gives bonnets, windscreens and tailgates their slope.
static func _hull(st: SurfaceTool, z0: float, z1: float, hw0: float, hw1: float, y0: float, y1: float, front_in: float, back_in: float, part: Part) -> void:
	var b: Array[Vector3] = [Vector3(-hw0, y0, z0), Vector3(hw0, y0, z0), Vector3(hw0, y0, z1), Vector3(-hw0, y0, z1)]
	var t: Array[Vector3] = [Vector3(-hw1, y1, z0 + front_in), Vector3(hw1, y1, z0 + front_in), Vector3(hw1, y1, z1 - back_in), Vector3(-hw1, y1, z1 - back_in)]
	var centre: Vector3 = Vector3(0.0, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	for i: int in range(4):
		var j: int = (i + 1) % 4
		var mid: Vector3 = (b[i] + b[j] + t[i] + t[j]) * 0.25
		var n: Vector3 = (b[j] - b[i]).cross(t[i] - b[i]).normalized()
		_face(st, [b[i], b[j], t[j], t[i]], n if n.dot(mid - centre) > 0.0 else -n, part)
	_face(st, [t[0], t[1], t[2], t[3]], Vector3.UP, part)


static func _box(st: SurfaceTool, c: Vector3, s: Vector3, part: Part, swing: float = 0.0) -> void:
	var h: Vector3 = s * 0.5
	for axis: int in range(3):
		for sgn: float in [-1.0, 1.0]:
			var n: Vector3 = Vector3.ZERO
			n[axis] = sgn
			var u: Vector3 = Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			var v: Vector3 = Vector3.ZERO
			v[(axis + 2) % 3] = h[(axis + 2) % 3]
			var o: Vector3 = c + n * h[axis]
			_face(st, [o - u - v, o + u - v, o + u + v, o - u + v], n, part, swing)


## Emits a convex polygon as a fan, wound clockwise as seen from the side its normal points to.
static func _face(st: SurfaceTool, pts: Array, n: Vector3, part: Part, swing: float = 0.0) -> void:
	var flip: bool = ((pts[1] as Vector3) - (pts[0] as Vector3)).cross((pts[2] as Vector3) - (pts[0] as Vector3)).dot(n) > 0.0
	for i: int in range(1, pts.size() - 1):
		for k: int in ([0, i + 1, i] if flip else [0, i, i + 1]):
			st.set_color(Color.WHITE)
			st.set_uv2(Vector2(float(part), swing))
			st.set_normal(n)
			st.add_vertex(pts[k] as Vector3)


## Pedestrian about 1.75 m tall. Parts: 0 clothes, 1 skin, 2 trousers, 3 hair (see pedestrian.gdshader).
static func get_pedestrian_mesh() -> ArrayMesh:
	if _cache.has("pedestrian"):
		return _cache["pedestrian"] as ArrayMesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.0, 1.14, 0.0), Vector3(0.42, 0.60, 0.24), 0 as Part)
	_box(st, Vector3(0.0, 1.57, 0.0), Vector3(0.20, 0.25, 0.21), 1 as Part)
	_box(st, Vector3(0.0, 1.70, 0.02), Vector3(0.22, 0.10, 0.23), 3 as Part)
	for s: float in [-1.0, 1.0]:
		_box(st, Vector3(s * 0.11, 0.43, 0.0), Vector3(0.17, 0.86, 0.19), 2 as Part, s)
		_box(st, Vector3(s * 0.27, 1.10, 0.0), Vector3(0.11, 0.58, 0.13), 0 as Part, -s)
	var mesh: ArrayMesh = st.commit()
	_cache["pedestrian"] = mesh
	return mesh
