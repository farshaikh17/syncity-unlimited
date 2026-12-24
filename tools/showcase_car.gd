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
	var rear: Vector3 = PROFILE.back()
	var z: float = rear.x
	VehicleModels._face(st, [Vector3(-rear.y * 0.94, 0.19, z), Vector3(rear.y * 0.94, 0.19, z),
		Vector3(rear.y, rear.z, z), Vector3(rear.y * 0.83, rear.z + 0.07, z),
		Vector3(0, rear.z + 0.095, z), Vector3(-rear.y * 0.83, rear.z + 0.07, z),
		Vector3(-rear.y, rear.z, z)], Vector3.BACK, Part.PAINT)
	for side: float in [-1.0, 1.0]:
		VehicleModels._face(st, [Vector3(side * 0.34, rear.z - 0.115, z + 0.014),
			Vector3(side * 0.61, rear.z - 0.08, z + 0.014), Vector3(side * 0.61, rear.z - 0.018, z + 0.014),
			Vector3(side * 0.34, rear.z - 0.045, z + 0.014)], Vector3.BACK, Part.TAILLIGHT)

	VehicleModels._hull(st, -1.03, 1.61, 0.74, 0.59, 0.88, 1.40, 0.70, 0.34, Part.GLASS)
	VehicleModels._hull(st, -0.36, 1.29, 0.62, 0.58, 1.38, 1.49, 0.10, 0.09, Part.PAINT)
	VehicleModels._box(st, Vector3(0, 0.47, 2.03), Vector3(0.46, 0.10, 0.045), Part.TRIM)
	for side: float in [-1.0, 1.0]:
		# Lean the pillar with the pane rather than putting a box outside it.
		VehicleModels._face(st, [Vector3(side * 0.744, 0.885, 0.23), Vector3(side * 0.594, 1.40, 0.29),
			Vector3(side * 0.594, 1.40, 0.39), Vector3(side * 0.744, 0.885, 0.34)], Vector3(side, 0.23, 0).normalized(), Part.DARK)
		VehicleModels._face(st, [Vector3(side * 0.744, 0.885, -1.03), Vector3(side * 0.594, 1.40, -0.33),
			Vector3(side * 0.559, 1.40, -0.332), Vector3(side * 0.700, 0.885, -1.032)], Vector3(side, 0.45, -0.52).normalized(), Part.TRIM)
		VehicleModels._box(st, Vector3(side * 0.92, 1.01, -0.60), Vector3(0.19, 0.11, 0.15), Part.PAINT)
		for handle_z: float in [0.14, 0.93]:
			VehicleModels._box(st, Vector3(side * 0.89, 0.75, handle_z), Vector3(0.024, 0.028, 0.15), Part.DARK)
		VehicleModels._face(st, [Vector3(side * 0.902, 0.24, 0.34), Vector3(side * 0.902, 0.79, 0.34),
			Vector3(side * 0.902, 0.79, 0.36), Vector3(side * 0.902, 0.24, 0.36)], Vector3(side, 0, 0), Part.DARK)
		for axle: float in [-AXLE, AXLE]:
			VehicleModels._wheel(st, Vector3(side * 0.728, TYRE, axle), TYRE, side, 16)
			_wheel_face(st, side, axle)
	return st.commit()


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
		Vector3(side * 0.366, 0.467, _bumper_z(0.366, z) - 0.008),
		Vector3(side * 0.584, 0.479, _bumper_z(0.584, z) - 0.008),
		Vector3(side * 0.561, 0.558, _bumper_z(0.561, z) - 0.008),
		Vector3(side * 0.349, 0.529, _bumper_z(0.349, z) - 0.008),
	]
	VehicleModels._face(st, housing, Vector3.FORWARD, Part.DARK)
	var center: Vector3 = (housing[0] + housing[1] + housing[2] + housing[3]) * 0.25
	var lens: Array[Vector3] = []
	for point: Vector3 in housing:
		lens.append(center.lerp(point, 0.76) + Vector3.FORWARD * 0.004)
	VehicleModels._face(st, lens, Vector3.FORWARD, Part.HEADLIGHT)


static func _bumper_z(x: float, z: float) -> float:
	return z - lerpf(0.075, 0.027, absf(x) / 0.65)


static func _bumper_strip(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, part: VehicleModels.Part) -> void:
	var normal: Vector3 = (b - a).cross(c - a).normalized()
	if normal.z > 0.0:
		normal = -normal
	VehicleModels._face(st, [a, b, c, d], normal, part)


## Keep highlights continuous between the sampled sections of the sheet metal.
static func _normal(z: float, transverse: Vector3) -> Vector3:
	var from_z: float = maxf(PROFILE[0].x, z - 0.15)
	var to_z: float = minf(PROFILE.back().x, z + 0.15)
	var slope: Vector3 = (_section(to_z) - _section(from_z)) / (to_z - from_z)
	var along: float = -absf(transverse.x) * slope.y - transverse.y * slope.z
	return Vector3(transverse.x, transverse.y, along).normalized()


static func _panel(st: SurfaceTool, vertices: Array[Vector3], normals: Array[Vector3]) -> void:
	var inward: bool = (vertices[1] - vertices[0]).cross(vertices[2] - vertices[0]).dot(normals[0]) > 0.0
	for i: int in ([0, 2, 1, 0, 3, 2] if inward else [0, 1, 2, 0, 2, 3]):
		st.set_color(Color.WHITE)
		st.set_uv2(Vector2.ZERO)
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
