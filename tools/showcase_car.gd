class_name ShowcaseCar
extends RefCounted
## Original compact hatchback for the specimen review. Front is -Z.
## Sections carry the exterior shoulder and follow each wheel arch.

const Part = VehicleModels.Part
const AXLE: float = 1.28
const TYRE: float = 0.32
const ARCH: float = 0.38
# Station Z, half width, shoulder height (metres).
const PROFILE: Array[Vector3] = [
	Vector3(-2.08, 0.69, 0.58), Vector3(-1.88, 0.80, 0.69),
	Vector3(-1.28, 0.88, 0.79), Vector3(-0.54, 0.87, 0.83),
	Vector3(0.54, 0.87, 0.83), Vector3(1.28, 0.88, 0.81),
	Vector3(1.82, 0.83, 0.77), Vector3(2.02, 0.72, 0.65),
]


static func build() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stations: Array[float] = []
	for row: Vector3 in PROFILE:
		stations.append(row.x)
	for axle: float in [-AXLE, AXLE]:
		for segment: int in range(9):
			var z: float = axle + ARCH * cos(float(segment) * PI / 8.0)
			if not stations.has(z):
				stations.append(z)
	stations.sort()
	for i: int in range(stations.size() - 1):
		var lead: Vector3 = _section(stations[i])
		var tail: Vector3 = _section(stations[i + 1])
		for side: float in [-1.0, 1.0]:
			var a: Vector3 = Vector3(side * lead.y, lead.z, lead.x)
			var b: Vector3 = Vector3(side * tail.y, tail.z, tail.x)
			var low_a: Vector3 = Vector3(side * lead.y * 0.94, _sill(lead.x), lead.x)
			var low_b: Vector3 = Vector3(side * tail.y * 0.94, _sill(tail.x), tail.x)
			var belt_a: Vector3 = Vector3(a.x * 1.025, lerpf(low_a.y, a.y, 0.58), a.z)
			var belt_b: Vector3 = Vector3(b.x * 1.025, lerpf(low_b.y, b.y, 0.58), b.z)
			var side_a: Vector3 = _normal(lead.x, Vector3(side, 0.0, 0.0))
			var side_b: Vector3 = _normal(tail.x, Vector3(side, 0.0, 0.0))
			var low_normal_a: Vector3 = _normal(lead.x, Vector3(side, -0.30, 0.0))
			var low_normal_b: Vector3 = _normal(tail.x, Vector3(side, -0.30, 0.0))
			var high_normal_a: Vector3 = _normal(lead.x, Vector3(side, 0.34, 0.0))
			var high_normal_b: Vector3 = _normal(tail.x, Vector3(side, 0.34, 0.0))
			_panel(st, [low_a, low_b, belt_b, belt_a], [low_normal_a, low_normal_b, side_b, side_a])
			_panel(st, [belt_a, belt_b, b, a], [side_a, side_b, high_normal_b, high_normal_a])
			var deck_a: Vector3 = Vector3(a.x * 0.83, a.y + 0.07, a.z)
			var deck_b: Vector3 = Vector3(b.x * 0.83, b.y + 0.07, b.z)
			var deck_normal_a: Vector3 = _normal(lead.x, Vector3(side * 0.18, 1.0, 0.0))
			var deck_normal_b: Vector3 = _normal(tail.x, Vector3(side * 0.18, 1.0, 0.0))
			_panel(st, [a, b, deck_b, deck_a], [high_normal_a, high_normal_b, deck_normal_b, deck_normal_a])
			_panel(st, [deck_a, deck_b, Vector3(0, deck_b.y + 0.025, b.z), Vector3(0, deck_a.y + 0.025, a.z)],
				[deck_normal_a, deck_normal_b, _normal(tail.x, Vector3.UP), _normal(lead.x, Vector3.UP)])
	_front(st, PROFILE[0])
	_rear(st, PROFILE.back())
	_cabin(st)
	for side: float in [-1.0, 1.0]:
		VehicleModels._box(st, Vector3(side * 0.92, 1.01, -0.60), Vector3(0.19, 0.11, 0.15), Part.PAINT)
		for handle_z: float in [0.14, 0.93]:
			VehicleModels._box(st, Vector3(side * 0.89, 0.75, handle_z), Vector3(0.024, 0.028, 0.15), Part.DARK)
		VehicleModels._face(st, [Vector3(side * 0.902, 0.24, 0.34), Vector3(side * 0.902, 0.79, 0.34),
			Vector3(side * 0.902, 0.79, 0.36), Vector3(side * 0.902, 0.24, 0.36)], Vector3(side, 0, 0), Part.DARK)
		for axle: float in [-AXLE, AXLE]:
			VehicleModels._wheel(st, Vector3(side * 0.728, TYRE, axle), TYRE, side, 16)
			_wheel_face(st, side, axle)
	return st.commit()


static func _cabin(st: SurfaceTool) -> void:
	var sections: Array[float] = [-1.0, -0.91, -0.50, 0.0, 0.50, 0.91, 1.0]
	# The glass and painted margins share the curved skin and its normals.
	for i: int in range(sections.size() - 1):
		var u: float = sections[i]
		var v: float = sections[i + 1]
		var front_u: Vector3 = _cabin_edge(u, 1.0, true)
		var front_v: Vector3 = _cabin_edge(v, 1.0, true)
		var back_u: Vector3 = _cabin_edge(u, 1.0, false)
		var back_v: Vector3 = _cabin_edge(v, 1.0, false)
		var crown_u: Vector3 = Vector3(u * 0.61, 1.47 - u * u * 0.043, 0.47)
		var crown_v: Vector3 = Vector3(v * 0.61, 1.47 - v * v * 0.043, 0.47)
		var normal_u: Vector3 = Vector3(u * 0.14, 1.0, 0.0).normalized()
		var normal_v: Vector3 = Vector3(v * 0.14, 1.0, 0.0).normalized()
		_panel(st, [front_u, front_v, crown_v, crown_u], [normal_u, normal_v, normal_v, normal_u])
		_panel(st, [crown_u, crown_v, back_v, back_u], [normal_u, normal_v, normal_v, normal_u])
		for front: bool in [true, false]:
			var lengths: Array[float] = [0.0, 0.10, 0.94, 1.0]
			var tilt: float = 1.22 if front else 0.66
			var direction: float = -1.0 if front else 1.0
			var end_u: Vector3 = Vector3(u * 0.23, tilt, direction).normalized()
			var end_v: Vector3 = Vector3(v * 0.23, tilt, direction).normalized()
			for row: int in range(lengths.size() - 1):
				var lower: float = lengths[row]
				var upper: float = lengths[row + 1]
				var pane: bool = row == 1 and i > 0 and i < sections.size() - 2
				_panel(st, [_cabin_edge(u, lower, front), _cabin_edge(v, lower, front),
					_cabin_edge(v, upper, front), _cabin_edge(u, upper, front)],
					[end_u, end_v, end_v, end_u], Part.GLASS if pane else Part.PAINT)
	for side: float in [-1.0, 1.0]:
		_cabin_side(st, side)


static func _cabin_edge(across: float, height: float, front: bool) -> Vector3:
	var bow: float = 1.0 - across * across
	var belt_y: float = 0.87 + bow * 0.018 if front else 0.831 + bow * 0.036
	var belt: Vector3 = Vector3(across * 0.74, belt_y,
		-1.03 - bow * 0.09 if front else 1.77 + bow * 0.035)
	var header: Vector3 = Vector3(across * 0.585, 1.414 + bow * 0.038,
		-0.38 - bow * 0.06 if front else 1.19 + bow * 0.045)
	return belt.lerp(header, height)


static func _cabin_side(st: SurfaceTool, side: float) -> void:
	var stations: Array[float] = [0.0, 0.058, 0.48, 0.52, 0.82, 1.0]
	var elevations: Array[float] = [0.0, 0.10, 0.91, 1.0]
	var side_normal: Vector3 = Vector3(side, 0.28, 0.0).normalized()
	for i: int in range(stations.size() - 1):
		for row: int in range(elevations.size() - 1):
			var lower: float = elevations[row]
			var upper: float = elevations[row + 1]
			var belt: Vector3 = _cabin_edge(side, lower, true)
			var rail: Vector3 = _cabin_edge(side, upper, true)
			var back_belt: Vector3 = _cabin_edge(side, lower, false)
			var back_rail: Vector3 = _cabin_edge(side, upper, false)
			var front: float = stations[i]
			var rear: float = stations[i + 1]
			var part: Part = Part.PAINT
			if row == 1 and i in [1, 3]:
				part = Part.GLASS
			elif row == 1 and i == 2:
				part = Part.DARK
			VehicleModels._face(st, [belt.lerp(back_belt, front), belt.lerp(back_belt, rear),
				rail.lerp(back_rail, rear), rail.lerp(back_rail, front)], side_normal, part)
	# Join the crowned roof's outboard edge to the straight upper door rail.
	VehicleModels._face(st, [_cabin_edge(side, 1.0, true), _cabin_edge(side, 1.0, false),
		Vector3(side * 0.61, 1.427, 0.47)], side_normal, Part.PAINT)


static func _front(st: SurfaceTool, row: Vector3) -> void:
	var z: float = row.x
	var outer: float = row.y
	var middle: float = lerpf(0.19, row.z, 0.58)
	var rim: Array[Vector3] = [
		Vector3(-outer * 0.94, 0.19, z), Vector3(outer * 0.94, 0.19, z),
		Vector3(outer * 1.025, middle, z), Vector3(outer, row.z, z),
		Vector3(outer * 0.83, row.z + 0.07, z), Vector3(0, row.z + 0.095, z),
		Vector3(-outer * 0.83, row.z + 0.07, z), Vector3(-outer, row.z, z),
		Vector3(-outer * 1.025, middle, z),
	]
	var face: Array[Vector3] = []
	var opening: Array[Vector3] = [
		Vector3(-0.34, 0.265, z), Vector3(0.34, 0.265, z), Vector3(0.38, 0.30, z),
		Vector3(0.37, 0.353, z), Vector3(0.29, 0.365, z), Vector3(0, 0.367, z),
		Vector3(-0.29, 0.365, z), Vector3(-0.37, 0.353, z), Vector3(-0.38, 0.30, z),
	]
	for point: Vector3 in rim:
		face.append(Vector3(point.x * 0.91, lerpf(0.42, point.y, 0.91), _bumper_z(point.x * 0.91, z)))
	var recess: Array[Vector3] = []
	for point: Vector3 in opening:
		recess.append(Vector3(point.x * 0.94, lerpf(0.315, point.y, 0.85), _bumper_z(point.x, z) + 0.036))
	for i: int in range(opening.size()):
		opening[i].z = _bumper_z(opening[i].x, z)
	for i: int in range(rim.size()):
		var next: int = (i + 1) % rim.size()
		_bumper_strip(st, rim[i], rim[next], face[next], face[i], Part.PAINT)
		_bumper_strip(st, face[i], face[next], opening[next], opening[i], Part.PAINT)
		_bumper_strip(st, opening[i], opening[next], recess[next], recess[i], Part.DARK)
	VehicleModels._face(st, recess, Vector3.FORWARD, Part.DARK)
	VehicleModels._box(st, Vector3(0, 0.415, _bumper_z(0, z) - 0.001), Vector3(0.32, 0.068, 0.014), Part.TRIM)
	for side: float in [-1.0, 1.0]:
		_front_lamp(st, z, side)


static func _front_lamp(st: SurfaceTool, z: float, side: float) -> void:
	var housing: Array[Vector3] = [
		Vector3(side * 0.278, 0.467, _bumper_z(0.278, z) - 0.009),
		Vector3(side * 0.615, 0.482, _bumper_z(0.615, z) - 0.010),
		Vector3(side * 0.596, 0.568, _bumper_z(0.596, z) - 0.010),
		Vector3(side * 0.266, 0.534, _bumper_z(0.266, z) - 0.009),
	]
	VehicleModels._face(st, housing, Vector3.FORWARD, Part.DARK)
	var center: Vector3 = (housing[0] + housing[1] + housing[2] + housing[3]) * 0.25
	var lens: Array[Vector3] = []
	for point: Vector3 in housing:
		lens.append(center.lerp(point, 0.80) + Vector3.FORWARD * 0.004)
	VehicleModels._face(st, lens, Vector3.FORWARD, Part.HEADLIGHT)


static func _bumper_z(x: float, z: float) -> float:
	return z - lerpf(0.075, 0.027, absf(x) / 0.65)


static func _bumper_strip(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, part: VehicleModels.Part) -> void:
	var normal: Vector3 = (b - a).cross(c - a).normalized()
	if normal.z > 0.0:
		normal = -normal
	VehicleModels._face(st, [a, b, c, d], normal, part)


static func _rear(st: SurfaceTool, row: Vector3) -> void:
	var z: float = row.x
	var width: float = row.y
	var shoulder: float = row.z
	var belt: float = lerpf(0.19, shoulder, 0.58)
	var rim: Array[Vector3] = [
		Vector3(-width * 0.94, 0.19, z), Vector3(width * 0.94, 0.19, z),
		Vector3(width * 1.025, belt, z), Vector3(width, shoulder, z),
		Vector3(width * 0.83, shoulder + 0.07, z), Vector3(0, shoulder + 0.095, z),
		Vector3(-width * 0.83, shoulder + 0.07, z), Vector3(-width, shoulder, z),
		Vector3(-width * 1.025, belt, z),
	]
	var face: Array[Vector3] = []
	for point: Vector3 in rim:
		face.append(Vector3(point.x * 0.88, lerpf(0.44, point.y, 0.87), z + 0.047))
	for i: int in range(rim.size()):
		var next: int = (i + 1) % rim.size()
		var outward: Vector3 = (rim[next] - rim[i]).cross(face[i] - rim[i]).normalized()
		VehicleModels._face(st, [rim[i], rim[next], face[next], face[i]], outward, Part.PAINT)
	VehicleModels._face(st, face, Vector3.BACK, Part.PAINT)
	VehicleModels._box(st, Vector3(0, 0.43, z + 0.052), Vector3(0.43, 0.093, 0.010), Part.TRIM)
	VehicleModels._face(st, [Vector3(-0.52, 0.237, z + 0.049), Vector3(0.52, 0.237, z + 0.049),
		Vector3(0.56, 0.295, z + 0.049), Vector3(-0.56, 0.295, z + 0.049)], Vector3.BACK, Part.DARK)
	for side: float in [-1.0, 1.0]:
		var housing: Array[Vector3] = [
			Vector3(side * 0.33, 0.535, z + 0.052), Vector3(side * 0.61, 0.52, z + 0.052),
			Vector3(side * 0.58, 0.626, z + 0.052), Vector3(side * 0.34, 0.603, z + 0.052),
		]
		VehicleModels._face(st, housing, Vector3.BACK, Part.DARK)
		var middle: Vector3 = (housing[0] + housing[1] + housing[2] + housing[3]) * 0.25
		var lens: Array[Vector3] = []
		for point: Vector3 in housing:
			lens.append(middle.lerp(point, 0.84) + Vector3.BACK * 0.004)
		VehicleModels._face(st, lens, Vector3.BACK, Part.TAILLIGHT)


## Keep highlights continuous between the sampled sections of the sheet metal.
static func _normal(z: float, transverse: Vector3) -> Vector3:
	var from_z: float = maxf(PROFILE[0].x, z - 0.15)
	var to_z: float = minf(PROFILE.back().x, z + 0.15)
	var slope: Vector3 = (_section(to_z) - _section(from_z)) / (to_z - from_z)
	var along: float = -absf(transverse.x) * slope.y - transverse.y * slope.z
	return Vector3(transverse.x, transverse.y, along).normalized()


static func _panel(st: SurfaceTool, vertices: Array[Vector3], normals: Array[Vector3], part: Part = Part.PAINT) -> void:
	var inward: bool = (vertices[1] - vertices[0]).cross(vertices[2] - vertices[0]).dot(normals[0]) > 0.0
	for i: int in ([0, 2, 1, 0, 3, 2] if inward else [0, 1, 2, 0, 2, 3]):
		st.set_color(Color.WHITE)
		st.set_uv2(Vector2(float(part), 0.0))
		st.set_normal(normals[i])
		st.add_vertex(vertices[i])


static func _wheel_face(st: SurfaceTool, side: float, axle: float) -> void:
	var axis: Vector3 = Vector3(side, 0, 0)
	var center: Vector3 = Vector3(side * 0.858, TYRE, axle)
	var inset: Array[Vector3] = []
	for i: int in range(12):
		var radial: Vector3 = Vector3(0, cos(TAU * i / 12.0), sin(TAU * i / 12.0))
		inset.append(center + radial * 0.155)
	VehicleModels._face(st, inset, axis, Part.DARK)
	center += axis * 0.003
	for i: int in range(5):
		var angle: float = TAU * i / 5.0
		var spoke: Vector3 = Vector3(0, cos(angle), sin(angle))
		var edge: Vector3 = Vector3(0, -sin(angle), cos(angle))
		VehicleModels._face(st, [center + spoke * 0.040 - edge * 0.017, center + spoke * 0.149 - edge * 0.010,
			center + spoke * 0.149 + edge * 0.014, center + spoke * 0.040 + edge * 0.017], axis, Part.TRIM)
	VehicleModels._box(st, center, Vector3(0.006, 0.086, 0.086), Part.TRIM)


static func _section(z: float) -> Vector3:
	for i: int in range(1, PROFILE.size()):
		if z <= PROFILE[i].x:
			return PROFILE[i - 1].lerp(PROFILE[i], inverse_lerp(PROFILE[i - 1].x, PROFILE[i].x, z))
	return PROFILE.back()


static func _sill(z: float) -> float:
	var offset: float = absf(absf(z) - AXLE)
	if offset > ARCH:
		return 0.19
	return maxf(0.19, 0.28 + sqrt(maxf(0.0, ARCH * ARCH - offset * offset)))
