class_name CivicLandmarks
extends RefCounted
## Meshes for the bigger schools, stations, parks and reward buildings. Same rules as LandmarkBuilder: +Z is the street front, meters.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")
const TRIM: float = OPS.MAT_TRIM
const STONE: float = OPS.MAT_STONE
const BRICK: float = OPS.MAT_BRICK
const LAWN: float = OPS.MAT_LAWN
const ROOF: float = OPS.MAT_ROOF
const GLASS: float = OPS.MAT_GLASS
const SIGN: float = OPS.MAT_SIGN
const PAVING: Color = Color(0.66, 0.61, 0.53)
const SANDSTONE: Color = Color(0.76, 0.69, 0.56)
const ROOF_GREY: Color = Color(0.36, 0.36, 0.36)
const COPPER: Color = Color(0.32, 0.50, 0.44)
const POOL: Color = Color(0.20, 0.46, 0.58)


## Returns false when this file has no model for def_id.
static func build(st: SurfaceTool, def_id: String, w: float, d: float) -> bool:
	match def_id:
		"police_hq":
			_police_hq(st, w, d)
		"fire_hq":
			_fire_hq(st, w, d)
		"hospital":
			_hospital(st, w, d)
		"care_home", "day_centre":
			_care_building(st, w, d, def_id == "care_home")
		"cemetery":
			_cemetery(st, w, d)
		"crematorium":
			_crematorium(st, w, d)
		"library":
			_library(st, w, d)
		"high_school":
			_high_school(st, w, d)
		"college":
			_college(st, w, d)
		"plaza":
			_plaza(st, w, d)
		"sports_field":
			_sports_field(st, w, d)
		"large_park":
			_large_park(st, w, d)
		"mayor_house":
			_mayor_house(st, w, d)
		"city_hall":
			_city_hall(st, w, d)
		"clock_tower":
			_clock_tower(st, w, d)
		"stadium":
			_stadium(st, w, d)
		"museum":
			_museum(st, w, d)
		"observation_tower":
			_observation_tower(st, w, d)
		_:
			return TransportLandmarks.build(st, def_id, w, d)
	return true


## A plain wing with windows and a flat roof; c is the middle of its footprint on the ground.
static func wing(st: SurfaceTool, c: Vector3, sz: Vector3, col: Color, mat_id: float, trim: Color) -> void:
	var style: float = 0.0 if mat_id == BRICK else 0.85
	OPS.add_box(st, c + Vector3(0.0, sz.y * 0.5, 0.0), sz, col, mat_id, style, 0.52, ROOF)
	OPS.add_box(st, c + Vector3(0.0, 0.35, 0.0), Vector3(sz.x + 0.3, 0.9, sz.z + 0.3), LB.CONCRETE.darkened(0.15), STONE, 1.0, 0.2)
	OPS.add_parapet_roof(st, c + Vector3(0.0, sz.y, 0.0), sz.x, sz.z, ROOF_GREY, trim, 0.8, 1.0, 0.2)


static func columns(st: SurfaceTool, c: Vector3, span: float, count: int, height: float, radius: float, col: Color) -> void:
	for i: int in range(count):
		var x: float = c.x + lerpf(-0.5, 0.5, float(i) / float(count - 1)) * span
		OPS.add_box(st, Vector3(x, c.y + 0.15, c.z), Vector3(radius * 2.6, 0.3, radius * 2.6), col, TRIM, 1.0, 0.2)
		LB.add_frustum(st, Vector3(x, c.y + 0.3, c.z), radius, radius * 0.84, height - 0.6, 10, col, TRIM, false)
		OPS.add_box(st, Vector3(x, c.y + height - 0.15, c.z), Vector3(radius * 2.6, 0.3, radius * 2.6), col, TRIM, 1.0, 0.2)


static func steps(st: SurfaceTool, c: Vector3, width: float, count: int, col: Color) -> void:
	for i: int in range(count):
		OPS.add_box(st, c + Vector3(0.0, 0.15 + float(i) * 0.25, -float(i) * 0.45), Vector3(width, 0.3, float(count - i) * 0.45 + 0.5), col, STONE, 1.0, 0.2)


## Greek-style front: steps, columns and a triangular gable. c is the middle of the wall it stands against.
static func portico(st: SurfaceTool, c: Vector3, width: float, height: float, depth: float, col: Color) -> void:
	OPS.add_box(st, c + Vector3(0.0, 0.6, depth * 0.5), Vector3(width, 1.2, depth), col, STONE, 1.0, 0.2)
	steps(st, c + Vector3(0.0, 0.0, depth + 1.0), width * 0.8, 4, col.darkened(0.06))
	columns(st, c + Vector3(0.0, 1.2, depth - 0.7), width - 1.4, 6, height - 1.2, 0.42, col.lightened(0.12))
	OPS.add_box(st, c + Vector3(0.0, height + 0.5, depth * 0.5), Vector3(width + 0.4, 1.0, depth + 0.4), col.lightened(0.06), TRIM, 1.0, 0.2)
	pediment(st, c + Vector3(0.0, height + 1.0, depth * 0.5), width + 0.4, depth + 0.4, 2.4, col.lightened(0.06))
	OPS.add_box(st, c + Vector3(0.0, height * 0.45, 0.1), Vector3(2.6, height * 0.62, 0.2), Color(0.28, 0.19, 0.12), TRIM, 1.0, 0.2)


## Triangular gable facing the street, with a roof behind it.
static func pediment(st: SurfaceTool, c: Vector3, width: float, depth: float, rise: float, col: Color) -> void:
	var hx: float = width * 0.5
	var hz: float = depth * 0.5
	var inside: Vector3 = c + Vector3(0.0, rise * 0.3, 0.0)
	var wall: Color = Color(col.r, col.g, col.b, TRIM)
	var tiles: Color = Color(ROOF_GREY.r, ROOF_GREY.g, ROOF_GREY.b, ROOF)
	var peak_f: Vector3 = c + Vector3(0.0, rise, hz)
	var peak_b: Vector3 = c + Vector3(0.0, rise, -hz)
	for s: float in [-1.0, 1.0]:
		var front: Vector3 = c + Vector3(s * hx, 0.0, hz)
		var back: Vector3 = c + Vector3(s * hx, 0.0, -hz)
		LB._oriented_quad(st, front, peak_f, peak_b, back, inside, tiles)
		LB._oriented_quad(st, c + Vector3(0.0, 0.0, s * hz), c + Vector3(hx, 0.0, s * hz), c + Vector3(0.0, rise, s * hz), c + Vector3(-hx, 0.0, s * hz), inside, wall)
		LB.add_beam(st, front, peak_f, 0.3, col.lightened(0.1))


static func clock_face(st: SurfaceTool, c: Vector3, size: float, along_x: bool) -> void:
	# along_x: the face looks to the side instead of the street.
	var out: Vector3 = Vector3(signf(c.x), 0.0, 0.0) if along_x else Vector3(0.0, 0.0, signf(c.z) if absf(c.z) > 0.01 else 1.0)
	var flat: Vector3 = Vector3(0.12, size, size) if along_x else Vector3(size, size, 0.12)
	OPS.add_box(st, c, flat, Color(0.97, 0.94, 0.82), SIGN, 1.0, 0.3)
	var side: Vector3 = Vector3(0.0, 0.0, 1.0) if along_x else Vector3(1.0, 0.0, 0.0)
	LB.add_beam(st, c + out * 0.1, c + out * 0.1 + Vector3(0.0, size * 0.40, 0.0), 0.12, LB.DARK)
	LB.add_beam(st, c + out * 0.1, c + out * 0.1 + side * size * 0.28, 0.14, LB.DARK)


static func tree_row(st: SurfaceTool, a: Vector3, b: Vector3, count: int, height: float) -> void:
	for i: int in range(count):
		var t: float = float(i) / float(maxi(1, count - 1))
		LB._tree(st, a.lerp(b, t), height * (0.9 + 0.06 * float((i * 5) % 4)), LB.LEAF.lerp(Color(0.34, 0.40, 0.14), 0.25 * float(i % 3)))


static func fountain(st: SurfaceTool, c: Vector3, r: float) -> void:
	OPS.add_oct_prism(st, c, r, 0.55, 20, SANDSTONE, STONE, 1.0, 0.2)
	OPS.add_oct_prism(st, c, r * 0.86, 0.62, 20, POOL, TRIM, 1.0, 0.2)
	LB.add_frustum(st, c + Vector3(0.0, 0.6, 0.0), r * 0.16, r * 0.10, 1.4, 10, SANDSTONE, STONE)
	LB.add_frustum(st, c + Vector3(0.0, 1.9, 0.0), r * 0.10, r * 0.46, 0.3, 14, SANDSTONE, STONE)
	LB.add_frustum(st, c + Vector3(0.0, 2.2, 0.0), r * 0.07, r * 0.03, 1.1, 8, Color(0.80, 0.88, 0.92), TRIM)


static func _cemetery(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.37, 0.43, 0.29), LAWN)
	OPS.add_flat_slab(st, Vector3(0.0, 0.12, 0.0), w * 0.13, d * 0.96, PAVING, STONE, 1.0, 0.2)
	for side: float in [-1.0, 1.0]:
		var gate_x: float = side * w * 0.09
		OPS.add_box(st, Vector3(gate_x, 0.72, d * 0.44), Vector3(0.32, 1.35, 0.36), SANDSTONE, STONE, 1.0, 0.2)
		for row: int in range(4):
			for column: int in range(3):
				var x: float = side * w * (0.17 + float(column) * 0.10)
				var z: float = d * (-0.33 + float(row) * 0.18)
				var stone: Color = SANDSTONE.lerp(ROOF_GREY, float((row + column) % 3) * 0.25)
				OPS.add_box(st, Vector3(x, 0.17, z), Vector3(0.68, 0.18, 1.5), stone, STONE, 1.0, 0.2)
				OPS.add_box(st, Vector3(x, 0.45, z - 0.59), Vector3(0.58, 0.76, 0.16), stone, STONE, 1.0, 0.2)
	tree_row(st, Vector3(-w * 0.38, 0.05, -d * 0.43), Vector3(w * 0.38, 0.05, -d * 0.43), 4, 3.5)


static func _crematorium(st: SurfaceTool, w: float, d: float) -> void:
	var brick: Color = Color(0.52, 0.35, 0.28)
	LB._slab(st, w, d, Color(0.39, 0.45, 0.32), LAWN)
	wing(st, Vector3(-w * 0.08, 0.0, -d * 0.13), Vector3(w * 0.63, 4.1, d * 0.58), brick, BRICK, SANDSTONE)
	wing(st, Vector3(w * 0.30, 0.0, -d * 0.25), Vector3(w * 0.24, 3.3, d * 0.38), brick.darkened(0.12), BRICK, SANDSTONE)
	OPS.add_flat_slab(st, Vector3(0.0, 0.12, d * 0.32), w * 0.40, d * 0.34, PAVING, STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 1.28, d * 0.165), Vector3(2.3, 2.48, 0.18), Color(0.24, 0.31, 0.31), GLASS, 0.5, 0.4)
	OPS.add_box(st, Vector3(w * 0.30, 4.45, -d * 0.29), Vector3(0.75, 2.5, 0.75), brick, BRICK, 1.0, 0.2)
	OPS.add_box(st, Vector3(w * 0.30, 5.76, -d * 0.29), Vector3(0.91, 0.20, 0.91), ROOF_GREY, ROOF, 1.0, 0.2)


static func _care_building(st: SurfaceTool, w: float, d: float, overnight: bool) -> void:
	var brick: Color = Color(0.56, 0.36, 0.27)
	var trim: Color = Color(0.59, 0.62, 0.57)
	var height: float = 6.5 if overnight else 3.6
	var front: float = d * 0.16
	LB._slab(st, w, d, Color(0.36, 0.43, 0.29), LAWN)
	wing(st, Vector3(-w * 0.09, 0.0, -d * 0.12), Vector3(w * 0.66, height, d * 0.56), brick, BRICK, trim)
	wing(st, Vector3(w * 0.26, 0.0, -d * 0.18), Vector3(w * 0.25, 3.6, d * 0.44), SANDSTONE, STONE, trim)
	OPS.add_flat_slab(st, Vector3(0.0, 0.12, d * 0.33), w * 0.18, d * 0.33, PAVING, STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 1.2, front + 0.08), Vector3(1.8, 2.35, 0.18), Color(0.22, 0.32, 0.38), GLASS, 0.5, 0.4)
	var canopy_depth: float = minf(d * 0.16, 2.4)
	OPS.add_box(st, Vector3(0.0, 2.7, front + canopy_depth * 0.5), Vector3(w * 0.24, 0.24, canopy_depth), trim, TRIM, 1.0, 0.2)
	for side: float in [-1.0, 1.0]:
		OPS.add_box(st, Vector3(side * w * 0.10, 1.34, front + canopy_depth * 0.88), Vector3(0.13, 2.65, 0.13), trim, TRIM, 1.0, 0.2)
	var garden_z: float = d * 0.34
	if overnight:
		tree_row(st, Vector3(-w * 0.35, 0.05, garden_z), Vector3(-w * 0.16, 0.05, garden_z), 2, 3.2)
	else:
		OPS.add_flat_slab(st, Vector3(-w * 0.26, 0.12, garden_z), w * 0.25, d * 0.20, PAVING, STONE, 1.0, 0.2)
		OPS.add_box(st, Vector3(-w * 0.26, 0.43, garden_z), Vector3(w * 0.16, 0.42, 0.40), Color(0.43, 0.32, 0.21), TRIM, 1.0, 0.2)


static func _police_hq(st: SurfaceTool, w: float, d: float) -> void:
	var blue: Color = Color(0.13, 0.25, 0.52)
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	OPS.add_flat_slab(st, Vector3(0.0, 0.115, d * 0.33), w - 0.4, d * 0.30, LB.ASPHALT, STONE, 1.0, 0.2)
	wing(st, Vector3(-w * 0.16, 0.0, -d * 0.16), Vector3(w * 0.56, 18.0, d * 0.52), Color(0.68, 0.65, 0.59), STONE, blue)
	wing(st, Vector3(w * 0.29, 0.0, -d * 0.16), Vector3(w * 0.34, 8.0, d * 0.56), Color(0.60, 0.57, 0.52), STONE, blue)
	var fz: float = d * 0.105
	OPS.add_box(st, Vector3(-w * 0.16, 9.0, fz + 0.1), Vector3(3.4, 17.0, 0.4), Color(0.20, 0.30, 0.42), GLASS, 0.5, 0.4)
	OPS.add_box(st, Vector3(-w * 0.16, 3.8, fz + 1.4), Vector3(7.0, 0.4, 3.0), blue, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(-w * 0.16, 16.4, fz + 0.4), Vector3(6.4, 1.5, 0.2), Color(0.30, 0.48, 0.90), SIGN, 1.0, 0.2)
	for i: int in range(3):
		OPS.add_box(st, Vector3(w * 0.29 + (float(i) - 1.0) * w * 0.10, 1.9, d * 0.125), Vector3(w * 0.08, 3.4, 0.14), Color(0.32, 0.36, 0.42), TRIM, 1.0, 0.2)
	# Landing pad and radio mast on the roof
	OPS.add_oct_prism(st, Vector3(-w * 0.22, 18.4, -d * 0.18), 3.4, 0.4, 16, LB.DARK, TRIM, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(-w * 0.22, 18.82, -d * 0.18), 0.5, 3.4, LB.WHITE, TRIM, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(-w * 0.22, 18.82, -d * 0.18), 2.6, 0.5, LB.WHITE, TRIM, 1.0, 0.2)
	LB.add_frustum(st, Vector3(w * 0.04, 18.0, -d * 0.34), 0.22, 0.05, 10.0, 6, LB.STEEL, TRIM)
	OPS.add_box(st, Vector3(w * 0.04, 28.0, -d * 0.34), Vector3(0.3, 0.3, 0.3), Color(0.95, 0.2, 0.15), SIGN, 1.0, 0.2)
	for i: int in range(6):
		var x: float = lerpf(-w * 0.40, w * 0.40, float(i) / 5.0)
		LB._vehicle(st, Vector3(x, 0.1, d * 0.34), 4.4, 1.8, 1.4, LB.WHITE, blue, Color(0.35, 0.55, 1.0))
	LB._stall_lines(st, -w * 0.46, w * 0.46, d * 0.34, 4.8, 6)


static func _fire_hq(st: SurfaceTool, w: float, d: float) -> void:
	var red: Color = Color(0.66, 0.13, 0.10)
	var brick: Color = Color(0.54, 0.26, 0.18)
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	var bz: float = -d * 0.14
	wing(st, Vector3(w * 0.08, 0.0, bz), Vector3(w * 0.78, 6.6, d * 0.54), brick, BRICK, LB.WHITE)
	wing(st, Vector3(w * 0.08, 6.6, bz - d * 0.08), Vector3(w * 0.60, 5.2, d * 0.34), brick.lightened(0.06), BRICK, LB.WHITE)
	var fz: float = bz + d * 0.27
	for i: int in range(5):
		var x: float = w * 0.08 + (float(i) - 2.0) * w * 0.148
		OPS.add_box(st, Vector3(x, 2.4, fz + 0.06), Vector3(w * 0.13, 4.6, 0.16), LB.WHITE, TRIM, 1.0, 0.3)
		OPS.add_box(st, Vector3(x, 2.25, fz + 0.12), Vector3(w * 0.112, 4.2, 0.16), red, TRIM, 1.0, 0.3)
		OPS.add_box(st, Vector3(x, 3.1, fz + 0.22), Vector3(w * 0.095, 0.6, 0.05), LB.DARK, TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(w * 0.08, 5.6, fz + 0.12), Vector3(w * 0.40, 1.0, 0.16), Color(0.95, 0.34, 0.24), SIGN, 1.0, 0.3)
	# Training and hose tower
	var t: Vector3 = Vector3(-w * 0.39, 0.0, -d * 0.24)
	OPS.add_box(st, t + Vector3(0.0, 10.0, 0.0), Vector3(4.4, 20.0, 4.4), brick.darkened(0.08), BRICK, 1.0, 0.5, ROOF)
	for i: int in range(5):
		OPS.add_box(st, t + Vector3(0.0, 3.0 + float(i) * 3.6, 2.24), Vector3(1.6, 1.8, 0.12), LB.DARK, TRIM, 1.0, 0.5)
	OPS.add_hip_roof(st, t + Vector3(0.0, 20.0, 0.0), 4.4, 4.4, 2.4, ROOF_GREY, 1.0, 0.5, 0.5)
	for x: float in [-0.05, 0.10, 0.25]:
		LB._vehicle(st, Vector3(w * x, 0.1, d * 0.34), 7.6, 2.5, 2.9, red, LB.WHITE, Color(1.0, 0.35, 0.25))
		LB.add_beam(st, Vector3(w * x, 3.5, d * 0.34 - 3.4), Vector3(w * x, 3.5, d * 0.34 + 2.4), 0.3, LB.STEEL)
	LB._flagpole(st, Vector3(-w * 0.42, 0.1, d * 0.40), red)


static func _hospital(st: SurfaceTool, w: float, d: float) -> void:
	var wall: Color = Color(0.86, 0.85, 0.81)
	var teal: Color = Color(0.28, 0.52, 0.56)
	var cross: Color = Color(0.90, 0.16, 0.15)
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	OPS.add_flat_slab(st, Vector3(w * 0.20, 0.115, d * 0.36), w * 0.56, d * 0.24, LB.ASPHALT, STONE, 1.0, 0.2)
	wing(st, Vector3(-w * 0.20, 0.0, -d * 0.18), Vector3(w * 0.44, 27.0, d * 0.40), wall, 0.0, teal)
	wing(st, Vector3(w * 0.22, 0.0, -d * 0.20), Vector3(w * 0.42, 15.0, d * 0.46), wall.darkened(0.05), 0.0, teal)
	wing(st, Vector3(-w * 0.10, 0.0, d * 0.09), Vector3(w * 0.70, 5.0, d * 0.20), wall.darkened(0.08), 0.0, teal)
	OPS.add_box(st, Vector3(-w * 0.20, 23.0, d * 0.03), Vector3(4.4, 4.4, 0.2), LB.WHITE, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(-w * 0.20, 23.0, d * 0.03 + 0.16), Vector3(1.1, 3.4, 0.16), cross, SIGN, 1.0, 0.2)
	OPS.add_box(st, Vector3(-w * 0.20, 23.0, d * 0.03 + 0.16), Vector3(3.4, 1.1, 0.16), cross, SIGN, 1.0, 0.2)
	# Emergency entrance
	OPS.add_box(st, Vector3(w * 0.24, 4.2, d * 0.22), Vector3(w * 0.36, 0.5, d * 0.12), cross, TRIM, 1.0, 0.2)
	for sx: float in [0.08, 0.40]:
		OPS.add_box(st, Vector3(w * sx, 2.0, d * 0.27), Vector3(0.4, 4.0, 0.4), LB.STEEL, TRIM, 1.0, 0.2)
	for sx: float in [0.16, 0.30]:
		LB._vehicle(st, Vector3(w * sx, 0.1, d * 0.34), 5.4, 2.0, 2.3, LB.WHITE, cross, Color(1.0, 0.3, 0.25))
	# Helicopter pad with a parked helicopter
	var pad: Vector3 = Vector3(w * 0.22, 15.3, -d * 0.20)
	OPS.add_oct_prism(st, pad, 4.0, 0.5, 18, Color(0.30, 0.36, 0.38), TRIM, 1.0, 0.2)
	LB._blob(st, pad + Vector3(0.0, 1.7, 0.6), 1.2, cross, TRIM)
	LB.add_beam(st, pad + Vector3(0.0, 1.9, 0.0), pad + Vector3(0.0, 2.2, -3.6), 0.4, cross)
	LB.add_beam(st, pad + Vector3(-3.2, 3.1, 0.6), pad + Vector3(3.2, 3.1, 0.6), 0.18, LB.DARK)
	for sx: float in [-0.8, 0.8]:
		LB.add_beam(st, pad + Vector3(sx, 0.7, -1.0), pad + Vector3(sx, 0.7, 2.0), 0.16, LB.DARK)
	OPS.add_flat_slab(st, Vector3(-w * 0.34, 0.12, d * 0.36), w * 0.28, d * 0.22, LB.GRASS, LAWN, 1.0, 0.2)
	tree_row(st, Vector3(-w * 0.43, 0.1, d * 0.38), Vector3(-w * 0.25, 0.1, d * 0.38), 3, 5.0)


static func _library(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, PAVING, STONE)
	wing(st, Vector3(0.0, 0.0, -d * 0.18), Vector3(w * 0.86, 9.0, d * 0.50), SANDSTONE, STONE, SANDSTONE.lightened(0.1))
	portico(st, Vector3(0.0, 0.0, d * 0.07), w * 0.52, 7.4, d * 0.13, SANDSTONE)
	LB.add_frustum(st, Vector3(0.0, 9.2, -d * 0.18), 3.3, 3.1, 1.6, 16, SANDSTONE.lightened(0.06), STONE, false)
	LB.add_frustum(st, Vector3(0.0, 10.8, -d * 0.18), 3.2, 2.2, 1.5, 16, COPPER, TRIM, false)
	LB.add_frustum(st, Vector3(0.0, 12.3, -d * 0.18), 2.2, 0.2, 0.9, 16, COPPER.lightened(0.05), TRIM)
	for sx: float in [-1.0, 1.0]:
		LB._tree(st, Vector3(sx * w * 0.38, 0.1, d * 0.34), 5.0)
		LB._bench(st, Vector3(sx * w * 0.24, 0.1, d * 0.42))
		# Rows of books as a sculpture beside the door
		for i: int in range(4):
			OPS.add_box(st, Vector3(sx * (w * 0.36 + float(i) * 0.34 - 0.5), 1.0, d * 0.16), Vector3(0.28, 1.6 + 0.2 * float(i % 2), 1.1), [Color(0.58, 0.22, 0.18), Color(0.18, 0.36, 0.52), Color(0.72, 0.56, 0.20), Color(0.24, 0.42, 0.28)][i] as Color, TRIM, 1.0, 0.2)


static func _high_school(st: SurfaceTool, w: float, d: float) -> void:
	var brick: Color = Color(0.60, 0.34, 0.24)
	LB._slab(st, w, d, LB.GRASS, LAWN)
	wing(st, Vector3(0.0, 0.0, -d * 0.30), Vector3(w * 0.90, 11.0, d * 0.26), brick, BRICK, LB.WHITE)
	wing(st, Vector3(-w * 0.34, 0.0, -d * 0.02), Vector3(w * 0.22, 7.6, d * 0.34), brick.lightened(0.05), BRICK, LB.WHITE)
	# Sports hall with a barrel roof
	OPS.add_box(st, Vector3(w * 0.31, 4.0, d * 0.02), Vector3(w * 0.28, 8.0, d * 0.40), Color(0.74, 0.70, 0.62), STONE, 1.0, 0.3, ROOF)
	OPS.add_gable_roof(st, Vector3(w * 0.31, 8.0, d * 0.02), w * 0.28, d * 0.40, 2.4, Color(0.26, 0.38, 0.44), Color(0.74, 0.70, 0.62), TRIM, 1.0, 0.3, 0.3)
	var ez: float = -d * 0.15
	OPS.add_box(st, Vector3(0.0, 6.8, ez), Vector3(5.4, 13.6, 3.0), LB.WHITE.darkened(0.04), STONE, 1.0, 0.3, ROOF)
	OPS.add_box(st, Vector3(0.0, 4.6, ez + 1.55), Vector3(3.4, 8.4, 0.16), Color(0.20, 0.32, 0.44), GLASS, 0.5, 0.4)
	clock_face(st, Vector3(0.0, 11.4, ez + 1.6), 2.2, false)
	OPS.add_flat_slab(st, Vector3(0.0, 0.12, d * 0.20), 4.0, d * 0.56, LB.CONCRETE, STONE, 1.0, 0.2)
	# Basketball court
	OPS.add_flat_slab(st, Vector3(-w * 0.28, 0.12, d * 0.33), w * 0.36, d * 0.24, Color(0.56, 0.30, 0.20), STONE, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(-w * 0.28, 0.13, d * 0.33), 0.12, d * 0.23, LB.WHITE, TRIM, 1.0, 0.2)
	for sx: float in [-0.44, -0.12]:
		OPS.add_box(st, Vector3(w * sx, 1.6, d * 0.33), Vector3(0.14, 3.2, 0.14), LB.STEEL, TRIM, 1.0, 0.2)
		OPS.add_box(st, Vector3(w * sx, 3.2, d * 0.33), Vector3(0.10, 1.0, 1.6), LB.WHITE, TRIM, 1.0, 0.2)
	LB._vehicle(st, Vector3(w * 0.14, 0.1, d * 0.38), 8.6, 2.4, 2.8, Color(0.86, 0.62, 0.12), LB.DARK, Color(1.0, 0.5, 0.2))
	tree_row(st, Vector3(w * 0.24, 0.1, d * 0.38), Vector3(w * 0.44, 0.1, d * 0.38), 3, 5.4)
	LB._flagpole(st, Vector3(3.4, 0.1, d * 0.12), Color(0.80, 0.58, 0.16))


static func _college(st: SurfaceTool, w: float, d: float) -> void:
	var brick: Color = Color(0.56, 0.30, 0.22)
	LB._slab(st, w, d, LB.GRASS.lightened(0.03), LAWN)
	# Paths crossing a green courtyard
	OPS.add_flat_slab(st, Vector3(0.0, 0.12, d * 0.12), 3.0, d * 0.76, PAVING, STONE, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(0.0, 0.125, d * 0.06), w * 0.52, 3.0, PAVING, STONE, 1.0, 0.2)
	wing(st, Vector3(0.0, 0.0, -d * 0.35), Vector3(w * 0.92, 12.0, d * 0.20), brick, BRICK, SANDSTONE)
	for sx: float in [-1.0, 1.0]:
		wing(st, Vector3(sx * w * 0.37, 0.0, d * 0.05), Vector3(w * 0.18, 9.0, d * 0.56), brick.lightened(0.05), BRICK, SANDSTONE)
		OPS.add_gable_roof(st, Vector3(sx * w * 0.26, 12.6, -d * 0.35), w * 0.36, d * 0.19, 3.2, Color(0.30, 0.34, 0.36), brick, TRIM, 1.0, 0.3, 0.2)
		OPS.add_box(st, Vector3(sx * w * 0.37, 11.0, d * 0.31), Vector3(3.6, 22.0 * 0.5, 3.6), SANDSTONE, STONE, 1.0, 0.3, ROOF)
		OPS.add_hip_roof(st, Vector3(sx * w * 0.37, 16.5, d * 0.31), 3.6, 3.6, 3.4, COPPER, 1.0, 0.3, 0.3)
	# Great hall with a dome
	portico(st, Vector3(0.0, 0.0, -d * 0.25), w * 0.30, 10.0, d * 0.09, SANDSTONE)
	OPS.add_box(st, Vector3(0.0, 13.6, -d * 0.35), Vector3(9.0, 3.4, 6.0), SANDSTONE, STONE, 1.0, 0.3, ROOF)
	dome(st, Vector3(0.0, 15.2, -d * 0.35), 3.6, COPPER)
	fountain(st, Vector3(0.0, 0.1, d * 0.12), 2.4)
	for sx: float in [-1.0, 1.0]:
		tree_row(st, Vector3(sx * w * 0.15, 0.1, -d * 0.04), Vector3(sx * w * 0.15, 0.1, d * 0.40), 4, 6.4)
		LB._bench(st, Vector3(sx * 3.4, 0.1, d * 0.30))


## Drum, dome and lantern.
static func dome(st: SurfaceTool, c: Vector3, r: float, col: Color) -> void:
	LB.add_frustum(st, c, r, r, r * 0.7, 20, SANDSTONE.lightened(0.05), STONE, false)
	var y: float = c.y + r * 0.7
	var rings: int = 6
	for i: int in range(rings):
		var a0: float = float(i) / float(rings) * PI * 0.5
		var a1: float = float(i + 1) / float(rings) * PI * 0.5
		LB.add_frustum(st, Vector3(c.x, y + sin(a0) * r, c.z), cos(a0) * r, cos(a1) * r, (sin(a1) - sin(a0)) * r, 20, col, TRIM, i == rings - 1)
	LB.add_frustum(st, Vector3(c.x, y + r * 0.98, c.z), r * 0.2, r * 0.17, r * 0.4, 8, SANDSTONE.lightened(0.1), TRIM)
	LB.add_frustum(st, Vector3(c.x, y + r * 1.38, c.z), r * 0.22, 0.02, r * 0.45, 8, col, TRIM)


static func _plaza(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, PAVING, STONE)
	for i: int in range(4):
		var x: float = (float(i) - 1.5) * w * 0.24
		OPS.add_flat_slab(st, Vector3(x, 0.115, 0.0), 0.5, d - 0.4, PAVING.darkened(0.16), STONE, 1.0, 0.2)
		OPS.add_flat_slab(st, Vector3(0.0, 0.12, x), w - 0.4, 0.5, PAVING.darkened(0.16), STONE, 1.0, 0.2)
	fountain(st, Vector3(0.0, 0.1, 0.0), 2.6)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p: Vector3 = Vector3(sx * w * 0.36, 0.1, sz * d * 0.36)
			OPS.add_box(st, p + Vector3(0.0, 0.3, 0.0), Vector3(2.4, 0.6, 2.4), SANDSTONE, STONE, 1.0, 0.2)
			LB._tree(st, p + Vector3(0.0, 0.5, 0.0), 5.0)
			# Lamp
			var l: Vector3 = Vector3(sx * w * 0.20, 0.1, sz * d * 0.42)
			LB.add_frustum(st, l, 0.10, 0.06, 3.6, 6, LB.DARK, TRIM)
			OPS.add_box(st, l + Vector3(0.0, 3.8, 0.0), Vector3(0.44, 0.44, 0.44), Color(1.0, 0.86, 0.58), SIGN, 1.0, 0.2)
		LB._bench(st, Vector3(sx * w * 0.28, 0.1, 0.0))
		# Cafe umbrellas
		var u: Vector3 = Vector3(sx * w * 0.22, 0.1, -d * 0.24)
		LB.add_frustum(st, u, 0.05, 0.05, 2.4, 6, LB.STEEL, TRIM)
		LB.add_frustum(st, u + Vector3(0.0, 2.1, 0.0), 1.5, 0.05, 0.6, 8, Color(0.74, 0.24, 0.18) if sx < 0.0 else Color(0.20, 0.42, 0.50), TRIM)
		OPS.add_oct_prism(st, u + Vector3(0.0, 0.7, 0.0), 0.6, 0.08, 10, LB.WHITE, TRIM, 1.0, 0.2)


static func _sports_field(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.GRASS.darkened(0.05), LAWN)
	var fw: float = w * 0.82
	var fd: float = d * 0.62
	OPS.add_flat_slab(st, Vector3(0.0, 0.115, 0.0), fw + 2.4, fd + 2.4, Color(0.58, 0.28, 0.20), STONE, 1.0, 0.2)
	for i: int in range(6):
		OPS.add_flat_slab(st, Vector3(-fw * 0.5 + (float(i) + 0.5) * fw / 6.0, 0.125, 0.0), fw / 6.0, fd, LB.GRASS.lightened(0.10 if i % 2 == 0 else 0.02), LAWN, 1.0, 0.2)
	for sz: float in [-0.5, 0.5]:
		OPS.add_flat_slab(st, Vector3(0.0, 0.135, sz * (fd - 0.4)), fw - 0.4, 0.16, LB.WHITE, TRIM, 1.0, 0.2)
	for sx: float in [-0.5, 0.0, 0.5]:
		OPS.add_flat_slab(st, Vector3(sx * (fw - 0.4), 0.135, 0.0), 0.16, fd - 0.4, LB.WHITE, TRIM, 1.0, 0.2)
	for sx: float in [-1.0, 1.0]:
		var gx: float = sx * (fw * 0.5 - 0.2)
		for gz: float in [-1.8, 1.8]:
			OPS.add_box(st, Vector3(gx, 1.2, gz), Vector3(0.12, 2.4, 0.12), LB.WHITE, TRIM, 1.0, 0.2)
		OPS.add_box(st, Vector3(gx, 2.4, 0.0), Vector3(0.12, 0.12, 3.7), LB.WHITE, TRIM, 1.0, 0.2)
		for sz: float in [-1.0, 1.0]:
			var l: Vector3 = Vector3(sx * w * 0.44, 0.0, sz * d * 0.42)
			LB.add_frustum(st, l, 0.22, 0.14, 13.0, 8, LB.STEEL, TRIM)
			OPS.add_box(st, l + Vector3(0.0, 13.2, 0.0), Vector3(2.2, 1.2, 0.4), Color(1.0, 0.95, 0.80), SIGN, 1.0, 0.2)
	# Spectator stand
	for i: int in range(4):
		OPS.add_box(st, Vector3(0.0, 0.5 + float(i) * 0.5, -d * 0.40 - float(i) * 0.55), Vector3(w * 0.5, 0.2, 0.7), Color(0.22, 0.38, 0.56), TRIM, 1.0, 0.2)
		OPS.add_box(st, Vector3(0.0, 0.25 + float(i) * 0.25, -d * 0.40 - float(i) * 0.55), Vector3(w * 0.5, 0.5 + float(i) * 0.5, 0.2), LB.CONCRETE, STONE, 1.0, 0.2)


static func _large_park(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.GRASS.lightened(0.04), LAWN)
	# Lake with a winding shore and a little bridge
	for b: Vector3 in [Vector3(-0.16, 0.0, 6.4), Vector3(0.06, -0.10, 5.2), Vector3(-0.04, 0.14, 4.6)]:
		OPS.add_oct_prism(st, Vector3(b.x * w, 0.0, b.y * d), b.z + 0.5, 0.16, 20, Color(0.62, 0.56, 0.42), STONE, 1.0, 0.2)
	for b: Vector3 in [Vector3(-0.16, 0.0, 6.4), Vector3(0.06, -0.10, 5.2), Vector3(-0.04, 0.14, 4.6)]:
		OPS.add_oct_prism(st, Vector3(b.x * w, 0.0, b.y * d), b.z, 0.20, 20, POOL.darkened(0.12), TRIM, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(w * 0.32, 0.13, 0.0), 2.2, d - 0.2, PAVING, STONE, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(0.0, 0.135, d * 0.38), w - 0.2, 2.2, PAVING, STONE, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(0.0, 0.135, -d * 0.38), w - 0.2, 2.2, PAVING, STONE, 1.0, 0.2)
	var bridge: Color = Color(0.48, 0.33, 0.20)
	for i: int in range(9):
		var t: float = float(i) / 8.0
		OPS.add_box(st, Vector3(lerpf(-w * 0.10, w * 0.02, 0.5), 0.45 + sin(t * PI) * 1.0, lerpf(-d * 0.34, d * 0.34, t)), Vector3(2.0, 0.22, d * 0.68 / 8.0 + 0.1), bridge, TRIM, 1.0, 0.2)
		for sx: float in [-1.0, 1.0]:
			OPS.add_box(st, Vector3(-w * 0.04 + sx, 1.0 + sin(t * PI) * 1.0, lerpf(-d * 0.34, d * 0.34, t)), Vector3(0.12, 1.0, 0.12), bridge.lightened(0.1), TRIM, 1.0, 0.2)
	# Glass house
	var g: Vector3 = Vector3(w * 0.32, 0.1, -d * 0.18)
	OPS.add_box(st, g + Vector3(3.6, 1.8, 0.0), Vector3(4.0, 3.6, 7.0), Color(0.60, 0.76, 0.74), GLASS, 0.5, 0.3)
	OPS.add_hip_roof(st, g + Vector3(3.6, 3.6, 0.0), 4.0, 7.0, 2.0, Color(0.62, 0.76, 0.76), 1.0, 0.3, 0.1)
	LB._play_set(st, Vector3(w * 0.43, 0.12, d * 0.20))
	for i: int in range(22):
		var a: float = float(i) * 2.399
		var r: float = 0.30 + 0.17 * float((i * 7) % 5) / 4.0
		var p: Vector2 = Vector2(cos(a) * r, sin(a) * r)
		if absf(p.x - 0.32) < 0.06 or absf(absf(p.y) - 0.38) < 0.05 or (p.x > 0.33 and absf(p.y) < 0.30):
			continue
		LB._tree(st, Vector3(p.x * w, 0.1, p.y * d), 5.0 + float((i * 3) % 5) * 0.7, LB.LEAF.lerp(Color(0.38, 0.40, 0.14), 0.2 * float(i % 4)))
	for i: int in range(4):
		LB._bench(st, Vector3(lerpf(-w * 0.36, w * 0.20, float(i) / 3.0), 0.1, d * 0.42))


static func _mayor_house(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.GRASS.lightened(0.05), LAWN)
	OPS.add_flat_slab(st, Vector3(0.0, 0.12, d * 0.30), 2.4, d * 0.40, PAVING, STONE, 1.0, 0.2)
	var white: Color = Color(0.90, 0.88, 0.82)
	OPS.add_box(st, Vector3(0.0, 3.7, -d * 0.18), Vector3(w * 0.62, 7.4, d * 0.40), white, 0.0, 0.85, 0.44, ROOF)
	OPS.add_hip_roof(st, Vector3(0.0, 7.4, -d * 0.18), w * 0.62, d * 0.40, 3.0, Color(0.30, 0.34, 0.38), 1.0, 0.3, 0.6)
	for sx: float in [-1.0, 1.0]:
		OPS.add_box(st, Vector3(sx * w * 0.38, 2.3, -d * 0.18), Vector3(w * 0.16, 4.6, d * 0.30), white, 0.0, 0.85, 0.44, ROOF)
		OPS.add_hip_roof(st, Vector3(sx * w * 0.38, 4.6, -d * 0.18), w * 0.16, d * 0.30, 1.6, Color(0.30, 0.34, 0.38), 1.0, 0.3, 0.4)
		OPS.add_box(st, Vector3(sx * w * 0.20, 10.2, -d * 0.24), Vector3(0.9, 2.6, 0.9), Color(0.54, 0.28, 0.20), BRICK, 1.0, 0.3)
		# Clipped hedges and flower beds
		OPS.add_box(st, Vector3(sx * w * 0.28, 0.6, d * 0.46), Vector3(w * 0.36, 1.1, 0.8), LB.LEAF.darkened(0.1), LAWN, 1.0, 0.2)
		OPS.add_box(st, Vector3(sx * 2.4, 0.3, d * 0.26), Vector3(1.0, 0.4, d * 0.26), Color(0.74, 0.24, 0.34), LAWN, 1.0, 0.2)
		LB._tree(st, Vector3(sx * w * 0.38, 0.1, d * 0.20), 5.6)
	portico(st, Vector3(0.0, 0.0, d * 0.02), w * 0.32, 6.2, d * 0.10, white)
	LB._flagpole(st, Vector3(w * 0.17, 0.1, d * 0.38), Color(0.16, 0.36, 0.62))


static func _city_hall(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, PAVING, STONE)
	wing(st, Vector3(0.0, 0.0, -d * 0.18), Vector3(w * 0.90, 12.0, d * 0.44), SANDSTONE, STONE, SANDSTONE.lightened(0.12))
	for sx: float in [-1.0, 1.0]:
		OPS.add_box(st, Vector3(sx * w * 0.37, 7.2, -d * 0.16), Vector3(w * 0.18, 14.4, d * 0.50), SANDSTONE.darkened(0.04), STONE, 0.85, 0.52, ROOF)
		OPS.add_hip_roof(st, Vector3(sx * w * 0.37, 14.4, -d * 0.16), w * 0.18, d * 0.50, 3.0, COPPER, 1.0, 0.3, 0.4)
	portico(st, Vector3(0.0, 0.0, d * 0.04), w * 0.46, 10.0, d * 0.12, SANDSTONE)
	# Clock tower crowned by a copper dome
	var tz: float = -d * 0.18
	OPS.add_box(st, Vector3(0.0, 19.0, tz), Vector3(6.0, 14.0, 6.0), SANDSTONE.lightened(0.04), STONE, 1.0, 0.3, ROOF)
	OPS.add_box(st, Vector3(0.0, 25.6, tz), Vector3(6.8, 0.8, 6.8), SANDSTONE.lightened(0.14), TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(0.0, 22.6, tz + 3.05), Vector3(3.2, 3.2, 0.14), Color(0.97, 0.94, 0.82), SIGN, 1.0, 0.3)
	LB.add_beam(st, Vector3(0.0, 22.6, tz + 3.2), Vector3(0.0, 23.9, tz + 3.2), 0.16, LB.DARK)
	LB.add_beam(st, Vector3(0.0, 22.6, tz + 3.2), Vector3(0.9, 22.6, tz + 3.2), 0.18, LB.DARK)
	for sx: float in [-1.0, 1.0]:
		OPS.add_box(st, Vector3(sx * 3.05, 22.6, tz), Vector3(0.14, 3.2, 3.2), Color(0.97, 0.94, 0.82), SIGN, 1.0, 0.3)
	dome(st, Vector3(0.0, 26.0, tz), 2.8, COPPER)
	for sx: float in [-1.0, 1.0]:
		fountain(st, Vector3(sx * w * 0.32, 0.1, d * 0.34), 2.0)
		LB._flagpole(st, Vector3(sx * w * 0.17, 0.1, d * 0.42), Color(0.16, 0.36, 0.62))
		LB._tree(st, Vector3(sx * w * 0.44, 0.1, d * 0.20), 5.4)


static func _clock_tower(st: SurfaceTool, w: float, d: float) -> void:
	var brick: Color = Color(0.58, 0.33, 0.24)
	LB._slab(st, w, d, PAVING, STONE)
	steps(st, Vector3(0.0, 0.0, w * 0.34), w * 0.5, 2, SANDSTONE)
	OPS.add_box(st, Vector3(0.0, 1.6, 0.0), Vector3(5.2, 3.2, 5.2), SANDSTONE, STONE, 1.0, 0.3)
	OPS.add_box(st, Vector3(0.0, 13.0, 0.0), Vector3(4.2, 20.0, 4.2), brick, BRICK, 1.0, 0.3, ROOF)
	for y: float in [7.0, 12.0, 17.0]:
		OPS.add_box(st, Vector3(0.0, y + 2.4, 0.0), Vector3(4.5, 0.4, 4.5), SANDSTONE, TRIM, 1.0, 0.3)
		for s: float in [-1.0, 1.0]:
			OPS.add_box(st, Vector3(0.0, y, s * 2.12), Vector3(0.9, 2.6, 0.1), LB.DARK, TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(0.0, 25.0, 0.0), Vector3(5.2, 4.8, 5.2), SANDSTONE.lightened(0.05), STONE, 1.0, 0.3, ROOF)
	for s: float in [-1.0, 1.0]:
		clock_face(st, Vector3(0.0, 25.0, s * 2.66), 3.4, false)
		clock_face(st, Vector3(s * 2.66, 25.0, 0.0), 3.4, true)
		for s2: float in [-1.0, 1.0]:
			LB.add_frustum(st, Vector3(s * 2.3, 27.4, s2 * 2.3), 0.4, 0.03, 2.4, 6, COPPER, TRIM)
			OPS.add_box(st, Vector3(s * w * 0.40, 0.4, s2 * d * 0.40), Vector3(0.9, 0.8, 0.9), LB.LEAF, LAWN, 1.0, 0.2)
	OPS.add_hip_roof(st, Vector3(0.0, 27.4, 0.0), 4.2, 4.2, 7.0, COPPER, 1.0, 0.3, 0.3)
	LB.add_frustum(st, Vector3(0.0, 34.2, 0.0), 0.10, 0.03, 2.6, 6, Color(0.80, 0.66, 0.26), TRIM)


static func _stadium(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	var seat: Array[Color] = [Color(0.17, 0.34, 0.58), Color(0.72, 0.20, 0.16)]
	var sides: int = 32
	var rx: float = w * 0.47
	var rz: float = d * 0.45
	OPS.add_flat_slab(st, Vector3(0.0, 0.14, 0.0), w * 0.50, d * 0.40, LB.GRASS.lightened(0.10), LAWN, 1.0, 0.2)
	for i: int in range(5):
		OPS.add_flat_slab(st, Vector3((float(i) - 2.0) * w * 0.10, 0.15, 0.0), w * 0.05, d * 0.40, LB.GRASS.lightened(0.02), LAWN, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(0.0, 0.17, 0.0), 0.2, d * 0.40, LB.WHITE, TRIM, 1.0, 0.2)
	for i: int in range(sides):
		var a0: float = float(i) / float(sides) * TAU
		var a1: float = float(i + 1) / float(sides) * TAU
		var o0: Vector3 = Vector3(cos(a0) * rx, 0.0, sin(a0) * rz)
		var o1: Vector3 = Vector3(cos(a1) * rx, 0.0, sin(a1) * rz)
		var mid: Vector3 = (o0 + o1) * 0.5
		var len: float = (o1 - o0).length()
		# Rows of seats rising outward
		for r: int in range(6):
			var k0: float = 0.60 + float(r) * 0.062
			var y: float = 0.8 + float(r) * 1.5
			LB.add_beam(st, o0 * k0 + Vector3(0.0, y, 0.0), o1 * k0 + Vector3(0.0, y, 0.0), 1.5, seat[(i / 4 + r / 3) % 2], TRIM)
		# Outer wall and ribs
		LB.add_beam(st, o0 + Vector3(0.0, 9.6, 0.0), o1 + Vector3(0.0, 9.6, 0.0), 1.2, LB.WHITE, TRIM)
		LB.add_beam(st, o0 * 0.99 + Vector3(0.0, 5.2, 0.0), o1 * 0.99 + Vector3(0.0, 5.2, 0.0), 0.8, LB.CONCRETE, TRIM)
		LB.add_beam(st, mid, mid + Vector3(0.0, 9.6, 0.0), minf(1.0, len * 0.3), LB.CONCRETE.lightened(0.15), TRIM)
		# Roof ring leaning inward on its masts
		LB._oriented_quad(st, o0 * 1.02 + Vector3(0.0, 13.0, 0.0), o1 * 1.02 + Vector3(0.0, 13.0, 0.0), o1 * 0.74 + Vector3(0.0, 14.6, 0.0), o0 * 0.74 + Vector3(0.0, 14.6, 0.0), Vector3(0.0, -60.0, 0.0), Color(0.88, 0.89, 0.90, TRIM))
		LB._oriented_quad(st, o0 * 1.02 + Vector3(0.0, 12.9, 0.0), o1 * 1.02 + Vector3(0.0, 12.9, 0.0), o1 * 0.74 + Vector3(0.0, 14.5, 0.0), o0 * 0.74 + Vector3(0.0, 14.5, 0.0), Vector3(0.0, 90.0, 0.0), Color(0.60, 0.61, 0.63, TRIM))
		if i % 2 == 0:
			LB.add_beam(st, o0 * 1.0 + Vector3(0.0, 9.0, 0.0), o0 * 1.02 + Vector3(0.0, 13.0, 0.0), 0.4, LB.STEEL)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var m: Vector3 = Vector3(sx * w * 0.40, 0.0, sz * d * 0.40)
			LB.add_beam(st, m, m * 0.92 + Vector3(0.0, 21.0, 0.0), 0.7, LB.STEEL)
			OPS.add_box(st, m * 0.92 + Vector3(0.0, 21.4, 0.0), Vector3(3.6, 2.0, 0.8), Color(1.0, 0.95, 0.80), SIGN, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 3.2, d * 0.46), Vector3(w * 0.22, 6.4, 1.6), Color(0.20, 0.32, 0.44), GLASS, 0.5, 0.3)
	OPS.add_box(st, Vector3(0.0, 7.4, d * 0.47), Vector3(w * 0.26, 1.8, 1.2), Color(0.95, 0.72, 0.24), SIGN, 1.0, 0.3)


static func _museum(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, PAVING, STONE)
	wing(st, Vector3(0.0, 0.0, -d * 0.16), Vector3(w * 0.92, 11.0, d * 0.56), SANDSTONE.lightened(0.06), STONE, SANDSTONE.lightened(0.16))
	portico(st, Vector3(0.0, 0.0, d * 0.12), w * 0.62, 9.4, d * 0.13, SANDSTONE.lightened(0.08))
	# Glass pyramid roof over the great court
	OPS.add_hip_roof(st, Vector3(0.0, 11.2, -d * 0.18), 9.0, 9.0, 5.4, Color(0.50, 0.68, 0.74), 1.0, 0.3, 0.1)
	for sx: float in [-1.0, 1.0]:
		OPS.add_box(st, Vector3(sx * w * 0.39, 7.0, d * 0.145), Vector3(2.0, 7.0, 0.16), Color(0.66, 0.18, 0.16) if sx < 0.0 else Color(0.18, 0.30, 0.52), TRIM, 1.0, 0.2)
		# Statue on a plinth
		var p: Vector3 = Vector3(sx * w * 0.36, 0.1, d * 0.36)
		OPS.add_box(st, p + Vector3(0.0, 0.9, 0.0), Vector3(1.8, 1.8, 1.8), SANDSTONE, STONE, 1.0, 0.2)
		LB.add_frustum(st, p + Vector3(0.0, 1.8, 0.0), 0.55, 0.30, 2.0, 8, COPPER, TRIM)
		LB._blob(st, p + Vector3(0.0, 4.2, 0.0), 0.36, COPPER, TRIM)
		LB.add_beam(st, p + Vector3(0.0, 3.4, 0.0), p + Vector3(sx * -1.0, 4.6, 0.3), 0.2, COPPER)
		LB._tree(st, Vector3(sx * w * 0.44, 0.1, d * 0.22), 5.0)


static func _observation_tower(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, PAVING, STONE)
	OPS.add_oct_prism(st, Vector3(0.0, 0.0, 0.0), w * 0.36, 3.6, 24, Color(0.62, 0.72, 0.76), GLASS, 0.5, 0.3, ROOF)
	OPS.add_oct_prism(st, Vector3(0.0, 3.6, 0.0), w * 0.38, 0.5, 24, LB.WHITE, TRIM, 1.0, 0.3)
	for i: int in range(3):
		var a: float = float(i) / 3.0 * TAU + PI / 6.0
		LB.add_beam(st, Vector3(cos(a) * w * 0.40, 0.0, sin(a) * w * 0.40), Vector3(cos(a) * 1.4, 34.0, sin(a) * 1.4), 1.1, LB.WHITE)
	LB.add_frustum(st, Vector3(0.0, 3.0, 0.0), 2.6, 1.5, 62.0, 20, LB.WHITE, TRIM, false)
	# Round viewing deck
	LB.add_frustum(st, Vector3(0.0, 62.0, 0.0), 1.6, 6.4, 3.0, 24, LB.STEEL, TRIM, false)
	LB.add_frustum(st, Vector3(0.0, 65.0, 0.0), 6.4, 6.6, 2.6, 24, Color(0.98, 0.84, 0.54), SIGN, false)
	LB.add_frustum(st, Vector3(0.0, 67.6, 0.0), 6.8, 5.6, 0.9, 24, LB.WHITE, TRIM)
	LB.add_frustum(st, Vector3(0.0, 68.5, 0.0), 4.4, 4.2, 2.2, 24, Color(0.36, 0.48, 0.56), TRIM, false)
	LB.add_frustum(st, Vector3(0.0, 70.7, 0.0), 4.4, 1.2, 1.6, 24, LB.WHITE, TRIM)
	LB.add_frustum(st, Vector3(0.0, 72.0, 0.0), 0.8, 0.12, 20.0, 10, Color(0.74, 0.22, 0.16), TRIM)
	OPS.add_box(st, Vector3(0.0, 92.2, 0.0), Vector3(0.5, 0.5, 0.5), Color(1.0, 0.22, 0.16), SIGN, 1.0, 0.2)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			LB._tree(st, Vector3(sx * w * 0.42, 0.1, sz * d * 0.42), 4.4)
