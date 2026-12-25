class_name VehicleModels
extends RefCounted
## Original low-poly vehicle and pedestrian meshes. Vehicles face -Z with wheels on y = 0; UV2.x carries the material part.

enum Body { HATCHBACK, SEDAN, SUV, ESTATE, PICKUP, VAN, TAXI, BUS, TRUCK, AUTO_RICKSHAW, SCOOTER, TANKER }
enum Part { PAINT, GLASS, DARK, HEADLIGHT, TAILLIGHT, TRIM, TAXI_SIGN, CARGO, CANOPY }

## length, width, body height, cabin height, cabin front, cabin back (fractions of length from the nose)
const SPECS: Dictionary = {
	Body.HATCHBACK: [3.7, 1.66, 0.62, 0.60, 0.26, 0.97],
	Body.SEDAN: [4.5, 1.74, 0.60, 0.54, 0.28, 0.82],
	Body.SUV: [4.6, 1.86, 0.78, 0.66, 0.26, 0.98],
	Body.ESTATE: [4.7, 1.76, 0.60, 0.56, 0.28, 0.97],
	Body.PICKUP: [5.1, 1.88, 0.78, 0.66, 0.26, 0.56],
	Body.TAXI: [4.5, 1.74, 0.60, 0.56, 0.28, 0.82],
}
const LENGTHS: Dictionary = {Body.VAN: 5.2, Body.BUS: 9.6, Body.TRUCK: 7.2, Body.AUTO_RICKSHAW: 2.8, Body.SCOOTER: 1.9, Body.TANKER: 7.4}

const BLENDER_BODIES: Dictionary = {
	Body.HATCHBACK: "hatchback", Body.SEDAN: "sedan", Body.SUV: "suv", Body.ESTATE: "estate",
	Body.PICKUP: "pickup", Body.TAXI: "taxi", Body.VAN: "van", Body.BUS: "bus",
}

## Quaternius CC0 car and public_transport models, one per Body where a close match exists.
const QUATERNIUS_BODIES: Dictionary = {
	Body.HATCHBACK: "res://assets/models/quaternius/cars/NormalCar1.obj",
	Body.SEDAN: "res://assets/models/quaternius/cars/NormalCar2.obj",
	Body.SUV: "res://assets/models/quaternius/cars/SUV.obj",
	Body.TAXI: "res://assets/models/quaternius/cars/Taxi.obj",
	Body.BUS: "res://assets/models/quaternius/public_transport/Bus.obj",
}

static var _cache: Dictionary = {}
static var _quaternius_cache: Dictionary = {}


static func body_length(body: Body) -> float:
	return float((SPECS[body] as Array)[0]) if SPECS.has(body) else float(LENGTHS[body])


## Detail 0 is the full model; 1 has the same outline and lights without wheels or trim; 2 is a plain body and cabin for far views.
static func get_mesh(body: Body, detail: int = 0) -> ArrayMesh:
	var key: int = body + detail * 100
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	# Quaternius CC0 models take priority when available and not Low quality.
	if detail == 0 and QUATERNIUS_BODIES.has(body):
		var path: String = QUATERNIUS_BODIES[body]
		if not _quaternius_cache.has(path):
			_quaternius_cache[path] = _load_quaternius_obj(path)
		var imported: ArrayMesh = _quaternius_cache[path] as ArrayMesh
		if imported != null:
			_cache[key] = imported
			return imported
	if detail == 0 and BLENDER_BODIES.has(body):
		var path: String = "res://assets/models/blender/vehicles/%s.glb" % BLENDER_BODIES[body]
		var imported: ArrayMesh = BlenderApartment.load_mesh(path)
		if imported != null:
			_cache[key] = imported
			return imported
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if detail > 0:
		_simple(st, body, detail == 1)
		_cache[key] = st.commit()
		return _cache[key] as ArrayMesh
	match body:
		Body.VAN:
			_van(st)
		Body.BUS:
			_bus(st)
		Body.TRUCK:
			_truck(st)
		Body.AUTO_RICKSHAW:
			_auto(st)
		Body.SCOOTER:
			_scooter(st)
		Body.TANKER:
			_tanker(st)
		_:
			_car(st, SPECS[body] as Array, body)
	var mesh: ArrayMesh = st.commit()
	_cache[key] = mesh
	return mesh


static func _simple(st: SurfaceTool, body: Body, lights: bool) -> void:
	var l: float = body_length(body)
	var w: float = 2.2
	var z0: float = -l * 0.5
	var lamp_y: float = 0.72
	match body:
		Body.VAN:
			w = 1.96
			_hull(st, z0, -z0, 0.98, 0.94, 0.15, 1.35, 0.12, 0.02, Part.PAINT)
			_hull(st, z0 + 0.55, -z0, 0.95, 0.86, 1.35, 2.25, 0.62, 0.04, Part.PAINT)
			_face(st, [Vector3(-0.8, 1.42, z0 + 0.56), Vector3(0.8, 1.42, z0 + 0.56), Vector3(0.75, 2.1, z0 + 1.02), Vector3(-0.75, 2.1, z0 + 1.02)], Vector3(0.0, 0.5, -0.8), Part.GLASS)
		Body.BUS:
			w = 2.44
			_hull(st, z0, -z0, 1.22, 1.22, 0.2, 1.30, 0.03, 0.03, Part.PAINT)
			_hull(st, z0 + 0.02, -z0 - 0.02, 1.20, 1.18, 1.30, 2.45, 0.10, 0.04, Part.GLASS)
			_hull(st, z0 + 0.06, -z0 - 0.04, 1.22, 1.14, 2.45, 2.95, 0.12, 0.08, Part.PAINT)
		Body.TRUCK:
			_hull(st, z0, z0 + 1.75, 1.12, 0.98, 0.25, 2.35, 0.34, 0.0, Part.PAINT)
			_box(st, Vector3(0.0, 1.80, 0.95), Vector3(2.30, 2.70, 5.10), Part.CARGO)
		Body.AUTO_RICKSHAW:
			w = 1.3
			lamp_y = 0.75
			_hull(st, z0, -z0, 0.45, 0.65, 0.30, 1.10, 0.0, 0.0, Part.PAINT)
			_hull(st, z0 + 0.45, -z0, 0.65, 0.55, 1.10, 1.85, 0.35, 0.10, Part.CANOPY)
		Body.SCOOTER:
			w = 0.6
			lamp_y = 0.75
			_hull(st, z0, -z0, 0.20, 0.18, 0.25, 0.85, 0.20, 0.15, Part.DARK)
			_hull(st, -0.20, 0.35, 0.28, 0.20, 0.80, 1.70, 0.08, 0.08, Part.PAINT)
		Body.TANKER:
			w = 2.3
			_hull(st, z0, z0 + 1.75, 1.12, 0.98, 0.25, 2.35, 0.34, 0.0, Part.PAINT)
			_box(st, Vector3(0.0, 1.55, 1.0), Vector3(2.10, 1.70, 5.10), Part.CARGO)
		_:
			var spec: Array = SPECS[body] as Array
			w = float(spec[1])
			var top: float = 0.26 + float(spec[2])
			var ch: float = float(spec[3])
			var c0: float = z0 + l * float(spec[4])
			var c1: float = z0 + l * float(spec[5])
			var steep: bool = float(spec[5]) > 0.9
			lamp_y = 0.26 + float(spec[2]) * 0.58
			_hull(st, z0, -z0, w * 0.5, w * 0.46, 0.14, top, 0.16, 0.10, Part.PAINT)
			_hull(st, c0, c1, w * 0.46, w * 0.38, top, top + ch * 0.86, ch * 0.95, 0.20 if steep else ch * 0.7, Part.GLASS)
			var r0: float = c0 + ch * 0.90
			var r1: float = c1 - (0.18 if steep else ch * 0.62)
			var y: float = top + ch * 0.93
			_face(st, [Vector3(-w * 0.4, y, r0), Vector3(w * 0.4, y, r0), Vector3(w * 0.4, y, r1), Vector3(-w * 0.4, y, r1)], Vector3.UP, Part.PAINT)
	if not lights:
		return
	for sx: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			var x0: float = sx * w * 0.26
			var x1: float = sx * w * 0.45
			var z: float = end * (l * 0.5 + 0.02)
			_face(st, [Vector3(x0, lamp_y - 0.08, z), Vector3(x1, lamp_y - 0.08, z), Vector3(x1, lamp_y + 0.09, z), Vector3(x0, lamp_y + 0.09, z)],
					Vector3(0.0, 0.0, end), Part.HEADLIGHT if end < 0.0 else Part.TAILLIGHT)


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
	_box(st, Vector3(0.0, 1.95, 0.95), Vector3(2.30, 2.40, 5.10), Part.CARGO)
	_box(st, Vector3(0.0, 1.30, 0.95), Vector3(2.33, 0.22, 5.12), Part.PAINT)
	_lights_and_wheels(st, l, 2.24, 0.82, 0.46, l * 0.31)


## Three wheels, a narrow nose, open sides and a canvas roof.
static func _auto(st: SurfaceTool) -> void:
	_hull(st, -1.40, -0.55, 0.30, 0.34, 0.42, 1.10, 0.14, 0.0, Part.PAINT)
	_hull(st, -0.55, 1.40, 0.65, 0.65, 0.36, 0.95, 0.0, 0.05, Part.PAINT)
	_box(st, Vector3(0.0, 1.38, -0.62), Vector3(0.86, 0.55, 0.05), Part.GLASS)
	_box(st, Vector3(0.0, 1.35, 1.26), Vector3(1.24, 0.82, 0.10), Part.CANOPY)
	_hull(st, -0.70, 1.36, 0.66, 0.54, 1.72, 1.92, 0.12, 0.10, Part.CANOPY)
	for sx: float in [-1.0, 1.0]:
		_box(st, Vector3(sx * 0.58, 1.33, -0.50), Vector3(0.05, 0.80, 0.05), Part.DARK)
		_wheel(st, Vector3(sx * 0.58, 0.25, 0.85), 0.25, sx)
	_wheel(st, Vector3(0.0, 0.25, -1.08), 0.25, 1.0)
	_box(st, Vector3(0.0, 0.92, -1.38), Vector3(0.18, 0.14, 0.10), Part.HEADLIGHT)
	_box(st, Vector3(0.0, 0.70, 1.40), Vector3(0.80, 0.12, 0.06), Part.TAILLIGHT)


## A scooter and its rider, who wears the paint colour.
static func _scooter(st: SurfaceTool) -> void:
	for z: float in [-0.68, 0.66]:
		_wheel(st, Vector3(0.0, 0.24, z), 0.24, 1.0)
	_hull(st, -0.50, 0.90, 0.17, 0.15, 0.30, 0.72, 0.10, 0.12, Part.PAINT)
	_box(st, Vector3(0.0, 0.76, 0.42), Vector3(0.28, 0.10, 0.70), Part.DARK)
	_box(st, Vector3(0.0, 0.88, -0.58), Vector3(0.20, 0.62, 0.14), Part.PAINT)
	_box(st, Vector3(0.0, 1.20, -0.55), Vector3(0.62, 0.06, 0.06), Part.DARK)
	_box(st, Vector3(0.0, 1.14, 0.20), Vector3(0.40, 0.60, 0.26), Part.CARGO)
	_box(st, Vector3(0.0, 0.80, -0.02), Vector3(0.34, 0.16, 0.46), Part.DARK)
	_box(st, Vector3(0.0, 1.60, 0.14), Vector3(0.26, 0.28, 0.28), Part.PAINT)
	_box(st, Vector3(0.0, 1.02, -0.66), Vector3(0.14, 0.12, 0.08), Part.HEADLIGHT)
	_box(st, Vector3(0.0, 0.66, 0.90), Vector3(0.16, 0.10, 0.06), Part.TAILLIGHT)


static func _tanker(st: SurfaceTool) -> void:
	var l: float = 7.4
	_box(st, Vector3(0.0, 0.62, 0.0), Vector3(1.5, 0.24, l - 0.4), Part.DARK)
	_hull(st, -l * 0.5, -l * 0.5 + 1.75, 1.12, 1.06, 0.40, 1.35, 0.06, 0.0, Part.PAINT)
	_hull(st, -l * 0.5 + 0.05, -l * 0.5 + 1.75, 1.08, 0.98, 1.35, 2.35, 0.34, 0.0, Part.PAINT)
	_box(st, Vector3(0.0, 1.80, -l * 0.5 + 0.22), Vector3(1.84, 0.70, 0.30), Part.GLASS)
	# The tank: eight sides along the lorry, with a band in the cab's colour.
	for band: Array in [[-1.55, 3.55, 1.05, Part.CARGO], [0.75, 1.25, 1.08, Part.PAINT]]:
		var front: Array[Vector3] = []
		var back: Array[Vector3] = []
		for i: int in range(8):
			var a: float = (float(i) + 0.5) / 8.0 * TAU
			var b: float = a + TAU / 8.0
			var p: Vector3 = Vector3(cos(a), sin(a), 0.0) * float(band[2]) + Vector3(0.0, 1.78, 0.0)
			var q: Vector3 = Vector3(cos(b), sin(b), 0.0) * float(band[2]) + Vector3(0.0, 1.78, 0.0)
			var z0: Vector3 = Vector3(0.0, 0.0, float(band[0]))
			var z1: Vector3 = Vector3(0.0, 0.0, float(band[1]))
			_face(st, [p + z0, q + z0, q + z1, p + z1], Vector3(cos((a + b) * 0.5), sin((a + b) * 0.5), 0.0), band[3] as Part)
			front.append(p + z0)
			back.append(p + z1)
		_face(st, front, Vector3(0.0, 0.0, -1.0), band[3] as Part)
		_face(st, back, Vector3(0.0, 0.0, 1.0), band[3] as Part)
	_lights_and_wheels(st, l, 2.24, 0.82, 0.46, l * 0.31)


static func _lights_and_wheels(st: SurfaceTool, l: float, w: float, y: float, wheel_r: float, wheel_z: float) -> void:
	for sx: float in [-1.0, 1.0]:
		_box(st, Vector3(sx * w * 0.35, y, -l * 0.5 + 0.03), Vector3(w * 0.20, 0.15, 0.16), Part.HEADLIGHT)
		_box(st, Vector3(sx * w * 0.37, y + 0.02, l * 0.5 - 0.03), Vector3(w * 0.17, 0.15, 0.12), Part.TAILLIGHT)
		for sz: float in [-1.0, 1.0]:
			_wheel(st, Vector3(sx * (w * 0.5 - 0.09), wheel_r, sz * wheel_z), wheel_r, sx)
	_box(st, Vector3(0.0, 0.34, 0.0), Vector3(w * 0.98, 0.14, l * 0.99), Part.DARK)


## Only the outer side of a wheel can be seen, so the inner side is left out.
static func _wheel(st: SurfaceTool, c: Vector3, r: float, side: float, sides: int = 8) -> void:
	var hx: Vector3 = Vector3(0.12, 0.0, 0.0)
	var rim: Array[Vector3] = []
	var hub: Array[Vector3] = []
	for i: int in range(sides):
		var a: float = float(i) / float(sides) * TAU
		var p: Vector3 = Vector3(0.0, cos(a), sin(a)) * r
		var q: Vector3 = Vector3(0.0, cos(a + TAU / float(sides)), sin(a + TAU / float(sides))) * r
		_face(st, [c + p - hx, c + q - hx, c + q + hx, c + p + hx], (p + q).normalized(), Part.DARK)
		rim.append(c + p + hx * side)
		hub.append(c + p * 0.55 + hx * side * 1.06)
	_face(st, rim, Vector3(side, 0.0, 0.0), Part.DARK)
	_face(st, hub, Vector3(side, 0.0, 0.0), Part.TRIM)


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


## Original pedestrian, 1.75 m tall. Parts: 0 clothes, 1 head, 2 trousers, 4 sleeves/hands.
static func get_pedestrian_mesh(simple: bool = false, quality: int = 1) -> ArrayMesh:
	# Quaternius CC0 pedestrian models for near views on Medium+ quality.
	if not simple and quality >= 2:
		var key: String = "quaternius_pedestrian"
		if _cache.has(key):
			return _cache[key] as ArrayMesh
		var path: String = _quaternius_pedestrian_path()
		if not path.is_empty():
			var m: ArrayMesh = _load_quaternius_obj(path)
			if m != null:
				_cache[key] = m
				return m
	var key: String = "pedestrian_simple" if simple else "pedestrian"
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if simple:
		# At this distance retain the shoulders and head silhouette rather than individual limbs.
		_person_taper(st, 0.0, 0.86, 1.46, Vector2(0.32, 0.19), Vector2(0.51, 0.24), 0 as Part)
		_person_taper(st, 0.0, 1.46, 1.75, Vector2(0.16, 0.18), Vector2(0.20, 0.21), 1 as Part)
		_person_taper(st, 0.0, 0.0, 0.86, Vector2(0.25, 0.15), Vector2(0.32, 0.19), 2 as Part)
	else:
		_person_taper(st, 0.0, 0.86, 1.46, Vector2(0.31, 0.19), Vector2(0.41, 0.24), 0 as Part)
		_person_taper(st, 0.0, 1.44, 1.75, Vector2(0.15, 0.19), Vector2(0.21, 0.24), 1 as Part, 0.0, 6)
		for side: float in [-1.0, 1.0]:
			_person_taper(st, side * 0.095, 0.0, 0.86, Vector2(0.115, 0.18), Vector2(0.17, 0.21), 2 as Part, side)
			_person_taper(st, side * 0.24, 0.87, 1.43, Vector2(0.085, 0.11), Vector2(0.125, 0.15), 4 as Part, -side)
	var mesh: ArrayMesh = st.commit()
	_cache[key] = mesh
	return mesh


## A tapered, closed solid. Four-sided clothing and a six-sided head give faceted depth without adding surfaces or materials.
static func _person_taper(st: SurfaceTool, x: float, y0: float, y1: float, size0: Vector2, size1: Vector2, part: Part, swing: float = 0.0, sides: int = 4) -> void:
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for i: int in range(sides):
		var angle: float = TAU * float(i) / float(sides)
		var p: Vector2 = Vector2(cos(angle), sin(angle))
		if sides == 4:
			# Square rather than diamond sections for clothes.
			p = [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)][i]
		low.append(Vector3(x + p.x * size0.x * 0.5, y0, p.y * size0.y * 0.5))
		high.append(Vector3(x + p.x * size1.x * 0.5, y1, p.y * size1.y * 0.5))
	for i: int in range(sides):
		var j: int = (i + 1) % sides
		var normal: Vector3 = (high[i] - low[i]).cross(low[j] - low[i]).normalized()
		_face(st, [low[i], low[j], high[j], high[i]], normal, part, swing)
	_face(st, low, Vector3.DOWN, part, swing)
	_face(st, high, Vector3.UP, part, swing)


## Loads a Quaternius .obj model and returns its first ArrayMesh, or null on failure.
static func _load_quaternius_obj(path: String) -> ArrayMesh:
	if not ResourceLoader.exists(path, "PackedScene") and not FileAccess.file_exists(path):
		return null
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return null
	var root: Node = scene.instantiate()
	var instance: MeshInstance3D = root as MeshInstance3D
	if instance == null:
		var children: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
		if not children.is_empty():
			instance = children[0] as MeshInstance3D
	var mesh: ArrayMesh = instance.mesh as ArrayMesh if instance != null else null
	root.free()
	return mesh


## Picks a Quaternius men/women pedestrian model path, or empty string if none available.
static func _quaternius_pedestrian_path() -> String:
	var dirs: Array[String] = [
		"res://assets/models/quaternius/men/",
		"res://assets/models/quaternius/women/",
	]
	var names: Array[String] = []
	var da: DirAccess = DirAccess.open("res://")
	for d: String in dirs:
		if da.dir_exists(d):
			var files = da.get_files_at(d)
			for i: int in range(files.size()):
				var f: String = files[i]
				if f.get_extension().to_lower() == "obj" and not f.get_file().begins_with("Smooth_"):
					names.append(d + f)
	return names[0] if not names.is_empty() else ""
