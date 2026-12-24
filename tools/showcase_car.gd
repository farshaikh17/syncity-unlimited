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
			VehicleModels._face(st, [low_a, low_b, belt_b, belt_a], Vector3(side, -0.19, 0.0).normalized(), Part.PAINT)
			VehicleModels._face(st, [belt_a, belt_b, b, a], Vector3(side, 0.20, 0.0).normalized(), Part.PAINT)
			var deck_a: Vector3 = Vector3(a.x * 0.83, a.y + 0.07, a.z)
			var deck_b: Vector3 = Vector3(b.x * 0.83, b.y + 0.07, b.z)
			VehicleModels._face(st, [a, b, deck_b, deck_a], Vector3(side * 0.42, 0.90, 0.0), Part.PAINT)
			VehicleModels._face(st, [deck_a, deck_b, Vector3(0, deck_b.y + 0.025, b.z),
				Vector3(0, deck_a.y + 0.025, a.z)], Vector3.UP, Part.PAINT)
	for z: float in [stations.front(), stations.back()]:
		var row: Vector3 = _section(z)
		var facing: Vector3 = Vector3(0.0, 0.0, signf(z))
		VehicleModels._face(st, [Vector3(-row.y * 0.94, 0.19, z), Vector3(row.y * 0.94, 0.19, z),
			Vector3(row.y, row.z, z), Vector3(row.y * 0.83, row.z + 0.07, z),
			Vector3(0, row.z + 0.095, z), Vector3(-row.y * 0.83, row.z + 0.07, z), Vector3(-row.y, row.z, z)], facing, Part.PAINT)
		var kind: VehicleModels.Part = Part.HEADLIGHT if z < 0.0 else Part.TAILLIGHT
		for side: float in [-1.0, 1.0]:
			var outer: float = side * 0.61
			var inner: float = side * 0.34
			var lamp: float = row.z - 0.08
			var front: float = z + facing.z * 0.014
			VehicleModels._face(st, [Vector3(inner, lamp - 0.035, front), Vector3(outer, lamp, front),
				Vector3(outer, lamp + 0.062, front), Vector3(inner, lamp + 0.035, front)], facing, kind)
	VehicleModels._hull(st, -1.03, 1.61, 0.74, 0.59, 0.88, 1.40, 0.70, 0.34, Part.GLASS)
	VehicleModels._hull(st, -0.36, 1.29, 0.62, 0.58, 1.38, 1.49, 0.10, 0.09, Part.PAINT)
	VehicleModels._box(st, Vector3(0, 0.43, -2.09), Vector3(0.59, 0.10, 0.06), Part.DARK)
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
