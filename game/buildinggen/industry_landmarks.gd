class_name IndustryLandmarks
extends RefCounted
## Meshes for power plants, water works and rubbish handling. +Z is the street front, units are meters.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")
const TRIM: float = OPS.MAT_TRIM
const STONE: float = OPS.MAT_STONE
const BRICK: float = OPS.MAT_BRICK
const LAWN: float = OPS.MAT_LAWN
const ROOF: float = OPS.MAT_ROOF
const SIGN: float = OPS.MAT_SIGN
const YARD: Color = Color(0.40, 0.39, 0.37)
const DIRT: Color = Color(0.40, 0.33, 0.24)
const CLAD: Color = Color(0.68, 0.70, 0.71)
const WATER: Color = Color(0.17, 0.38, 0.45)
const PIPE: Color = Color(0.20, 0.46, 0.62)


## Returns false when this file has no model for def_id.
static func build(st: SurfaceTool, def_id: String, w: float, d: float) -> bool:
	match def_id:
		"oil_plant":
			_oil_plant(st, w, d)
		"solar_farm":
			_solar_farm(st, w, d)
		"waste_plant":
			_waste_plant(st, w, d)
		"nuclear_plant":
			_nuclear_plant(st, w, d)
		"water_works":
			_water_works(st, w, d)
		"deep_wells":
			_deep_wells(st, w, d)
		"water_treatment":
			_water_treatment(st, w, d)
		"landfill":
			_landfill(st, w, d)
		"recycling_center":
			_recycling_center(st, w, d)
		"toxic_waste_dump", "nuclear_waste_store":
			_waste_plant(st, w, d)
		"hydro_dam", "tidal_plant":
			_water_works(st, w, d)
		_:
			return false
	return true


## Where smoke or steam leaves the building.
static func chimney_tops(def_id: String, w: float, d: float) -> Array[Vector3]:
	match def_id:
		"oil_plant":
			return [Vector3(-w * 0.26, 28.4, -d * 0.30), Vector3(0.0, 28.4, -d * 0.30)]
		"waste_plant":
			return [Vector3(w * 0.32, 36.4, -d * 0.28)]
		"nuclear_plant":
			return [Vector3(-w * 0.27, 33.0, -d * 0.24), Vector3(w * 0.14, 33.0, -d * 0.24)]
	return []


static func shed(st: SurfaceTool, c: Vector3, sz: Vector3, col: Color, stripe: Color) -> void:
	OPS.add_box(st, c + Vector3(0.0, sz.y * 0.5, 0.0), sz, col, TRIM, 1.0, 0.3, ROOF)
	OPS.add_box(st, c + Vector3(0.0, sz.y * 0.82, 0.0), Vector3(sz.x + 0.08, 0.7, sz.z + 0.08), stripe, TRIM, 1.0, 0.3)
	OPS.add_box(st, c + Vector3(0.0, 0.3, 0.0), Vector3(sz.x + 0.14, 0.6, sz.z + 0.14), col.darkened(0.42), STONE, 1.0, 0.3)
	OPS.add_parapet_roof(st, c + Vector3(0.0, sz.y, 0.0), sz.x, sz.z, Color(0.40, 0.40, 0.40), col.darkened(0.2), 0.5, 1.0, 0.3)
	# Folds in the sheet cladding, on all four walls
	var ribs: int = maxi(3, int(sz.x / 2.4))
	for i: int in range(ribs + 1):
		for side: float in [-1.0, 1.0]:
			OPS.add_box(st, c + Vector3(lerpf(-0.5, 0.5, float(i) / float(ribs)) * sz.x, sz.y * 0.4, side * (sz.z * 0.5 + 0.05)), Vector3(0.14, sz.y * 0.78, 0.1), col.darkened(0.18), TRIM, 1.0, 0.3)
	var deep: int = maxi(2, int(sz.z / 2.4))
	for i: int in range(1, deep):
		for side: float in [-1.0, 1.0]:
			OPS.add_box(st, c + Vector3(side * (sz.x * 0.5 + 0.05), sz.y * 0.4, lerpf(-0.5, 0.5, float(i) / float(deep)) * sz.z), Vector3(0.1, sz.y * 0.78, 0.14), col.darkened(0.18), TRIM, 1.0, 0.3)
	# A band of windows under the stripe, a door in front, and roof lights and vents
	if sz.y >= 6.0:
		for side: float in [-1.0, 1.0]:
			for i: int in range(ribs):
				var x: float = lerpf(-0.5, 0.5, (float(i) + 0.5) / float(ribs)) * sz.x
				OPS.add_box(st, c + Vector3(x, sz.y * 0.66, side * (sz.z * 0.5 + 0.06)), Vector3(sz.x / float(ribs) * 0.62, 1.1, 0.08), Color(0.20, 0.28, 0.36), OPS.MAT_GLASS, 0.6, 0.3)
	OPS.add_box(st, c + Vector3(-sz.x * 0.28, 1.6, sz.z * 0.5 + 0.08), Vector3(2.4, 3.0, 0.12), LB.DARK, TRIM, 1.0, 0.3)
	OPS.add_box(st, c + Vector3(-sz.x * 0.28, 3.3, sz.z * 0.5 + 0.35), Vector3(2.9, 0.18, 0.7), stripe, TRIM, 1.0, 0.3)
	for i: int in range(maxi(1, int(sz.x / 6.0))):
		var x: float = lerpf(-0.5, 0.5, (float(i) + 0.5) / float(maxi(1, int(sz.x / 6.0)))) * sz.x
		OPS.add_box(st, c + Vector3(x, sz.y + 0.35, -sz.z * 0.14), Vector3(1.6, 0.3, sz.z * 0.34), Color(0.46, 0.62, 0.72), TRIM, 1.0, 0.3)
		LB.add_frustum(st, c + Vector3(x, sz.y + 0.2, sz.z * 0.24), 0.45, 0.45, 0.8, 8, LB.STEEL, TRIM)
		LB.add_frustum(st, c + Vector3(x, sz.y + 1.0, sz.z * 0.24), 0.62, 0.2, 0.35, 8, LB.DARK, TRIM)


static func tank(st: SurfaceTool, c: Vector3, r: float, h: float, col: Color) -> void:
	LB.add_frustum(st, c, r + 0.25, r + 0.25, 0.35, 20, col.darkened(0.45), STONE, false)
	LB.add_frustum(st, c, r, r, h, 20, col, TRIM, false)
	LB.add_frustum(st, c + Vector3(0.0, h, 0.0), r + 0.1, r * 0.2, r * 0.22, 20, col.darkened(0.08), TRIM)
	for y: float in [h * 0.34, h * 0.66]:
		LB.add_frustum(st, c + Vector3(0.0, y, 0.0), r + 0.04, r + 0.04, 0.22, 20, col.darkened(0.3), TRIM, false)
	# Walkway round the top with its rail, and the ladder up to it
	LB.add_frustum(st, c + Vector3(0.0, h - 0.1, 0.0), r + 0.45, r + 0.45, 0.14, 20, LB.STEEL, TRIM)
	for i: int in range(12):
		var a: float = float(i) / 12.0 * TAU
		var p: Vector3 = c + Vector3(cos(a) * (r + 0.4), h, sin(a) * (r + 0.4))
		OPS.add_box(st, p + Vector3(0.0, 0.45, 0.0), Vector3(0.07, 0.9, 0.07), LB.STEEL.darkened(0.2), TRIM, 1.0, 0.3)
		var b: float = float(i + 1) / 12.0 * TAU
		LB.add_beam(st, p + Vector3(0.0, 0.9, 0.0), c + Vector3(cos(b) * (r + 0.4), h + 0.9, sin(b) * (r + 0.4)), 0.07, LB.STEEL)
	for side: float in [-0.28, 0.28]:
		LB.add_beam(st, c + Vector3(r + 0.2, 0.0, side), c + Vector3(r + 0.2, h + 0.9, side), 0.08, LB.STEEL)


static func basin(st: SurfaceTool, c: Vector3, r: float) -> void:
	LB.add_frustum(st, c, r, r, 1.5, 24, Color(0.66, 0.66, 0.64), STONE, false)
	LB.add_frustum(st, c, r * 0.93, r * 0.93, 1.2, 24, WATER, TRIM)
	LB.add_frustum(st, c + Vector3(0.0, 1.2, 0.0), 0.6, 0.5, 1.3, 10, LB.STEEL, TRIM)
	LB.add_beam(st, c + Vector3(-r, 1.8, 0.0), c + Vector3(r, 1.8, 0.0), 0.36, LB.STEEL)


static func chimney(st: SurfaceTool, p: Vector3, r: float, h: float, stripes: Color) -> void:
	LB.add_frustum(st, p, r, r * 0.78, h * 0.76, 14, Color(0.72, 0.69, 0.64), STONE, false)
	for i: int in range(3):
		LB.add_frustum(st, p + Vector3(0.0, h * (0.76 + float(i) * 0.08), 0.0), r * 0.78, r * 0.76, h * 0.08, 14, stripes if i % 2 == 0 else LB.WHITE, TRIM, false)
	LB.add_frustum(st, p + Vector3(0.0, h, 0.0), r * 0.84, r * 0.84, 0.4, 14, LB.DARK, TRIM)
	LB.add_frustum(st, p, r * 1.35, r * 1.25, 1.2, 14, Color(0.46, 0.44, 0.42), STONE)
	for y: float in [h * 0.45, h * 0.74]:
		LB.add_frustum(st, p + Vector3(0.0, y, 0.0), r + 0.35, r + 0.35, 0.16, 14, LB.DARK, TRIM)
		LB.add_frustum(st, p + Vector3(0.0, y + 0.8, 0.0), r + 0.32, r + 0.32, 0.07, 14, LB.STEEL, TRIM, false)
	OPS.add_box(st, p + Vector3(0.0, h * 0.96, r * 0.84), Vector3(0.3, 0.3, 0.3), Color(1.0, 0.22, 0.16), SIGN, 1.0, 0.3)


static func _oil_plant(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, YARD, STONE)
	shed(st, Vector3(-w * 0.14, 0.0, d * 0.12), Vector3(w * 0.58, 9.0, d * 0.34), CLAD, Color(0.70, 0.40, 0.14))
	shed(st, Vector3(-w * 0.14, 0.0, -d * 0.16), Vector3(w * 0.46, 13.0, d * 0.20), CLAD.darkened(0.12), Color(0.70, 0.40, 0.14))
	for sx: float in [-0.26, 0.0]:
		chimney(st, Vector3(w * sx, 0.0, -d * 0.30), 1.2, 28.0, Color(0.70, 0.40, 0.14))
	for sz: float in [-0.28, 0.04, 0.34]:
		tank(st, Vector3(w * 0.33, 0.0, d * sz), minf(w * 0.12, d * 0.13), 5.4, Color(0.80, 0.79, 0.75))
		LB.add_beam(st, Vector3(w * 0.33, 0.8, d * sz), Vector3(w * 0.12, 0.8, d * sz * 0.5), 0.36, Color(0.70, 0.40, 0.14))
	LB._transformers(st, Vector3(-w * 0.28, 0.1, d * 0.41))


static func _solar_farm(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.GRASS.lightened(0.06), LAWN)
	var rows: int = maxi(2, int(d / 4.2))
	var cols: int = maxi(3, int(w / 5.0))
	for r: int in range(rows):
		var z: float = lerpf(-d * 0.42, d * 0.38, float(r) / float(rows - 1))
		for c: int in range(cols):
			var x: float = lerpf(-w * 0.41, w * 0.41, float(c) / float(cols - 1))
			if r == rows - 1 and c == cols - 1:
				continue
			var hw: float = w * 0.41 / float(cols - 1) * 0.88
			var a: Vector3 = Vector3(x - hw, 2.3, z - 1.2)
			var b: Vector3 = Vector3(x + hw, 2.3, z - 1.2)
			var e: Vector3 = Vector3(x + hw, 0.9, z + 1.2)
			var f: Vector3 = Vector3(x - hw, 0.9, z + 1.2)
			LB._oriented_quad(st, a, b, e, f, Vector3(x, -9.0, z - 4.0), Color(0.07, 0.13, 0.27, TRIM))
			LB._oriented_quad(st, a - Vector3(0.0, 0.08, 0.0), b - Vector3(0.0, 0.08, 0.0), e - Vector3(0.0, 0.08, 0.0), f - Vector3(0.0, 0.08, 0.0), Vector3(x, 12.0, z + 4.0), Color(0.55, 0.56, 0.58, TRIM))
			for k: int in range(1, 4):
				var t: float = float(k) / 4.0
				LB.add_beam(st, a.lerp(b, t) + Vector3(0.0, 0.03, 0.0), f.lerp(e, t) + Vector3(0.0, 0.03, 0.0), 0.05, Color(0.62, 0.66, 0.72))
			LB.add_beam(st, a.lerp(f, 0.5) + Vector3(0.0, 0.03, 0.0), b.lerp(e, 0.5) + Vector3(0.0, 0.03, 0.0), 0.05, Color(0.62, 0.66, 0.72))
			LB.add_beam(st, Vector3(x, 0.0, z), Vector3(x, 1.6, z), 0.18, LB.STEEL)
	OPS.add_box(st, Vector3(w * 0.41, 1.4, d * 0.40), Vector3(3.0, 2.6, 2.4), LB.WHITE, TRIM, 1.0, 0.3, ROOF)
	OPS.add_box(st, Vector3(w * 0.41, 1.3, d * 0.40 + 1.22), Vector3(1.2, 2.0, 0.08), Color(0.24, 0.44, 0.30), TRIM, 1.0, 0.3)


static func _waste_plant(st: SurfaceTool, w: float, d: float) -> void:
	var green: Color = Color(0.30, 0.46, 0.28)
	LB._slab(st, w, d, YARD, STONE)
	shed(st, Vector3(-w * 0.12, 0.0, -d * 0.14), Vector3(w * 0.62, 15.0, d * 0.46), CLAD, green)
	shed(st, Vector3(-w * 0.12, 0.0, d * 0.20), Vector3(w * 0.62, 8.0, d * 0.24), CLAD.darkened(0.10), green)
	for i: int in range(4):
		OPS.add_box(st, Vector3(-w * 0.12 + (float(i) - 1.5) * w * 0.14, 2.6, d * 0.325), Vector3(w * 0.10, 5.0, 0.14), LB.DARK, TRIM, 1.0, 0.3)
	chimney(st, Vector3(w * 0.32, 0.0, -d * 0.28), 1.4, 36.0, green)
	LB.add_beam(st, Vector3(w * 0.19, 11.0, -d * 0.20), Vector3(w * 0.32, 11.0, -d * 0.28), 1.8, LB.STEEL)
	for sx: float in [-0.26, 0.06]:
		LB._vehicle(st, Vector3(w * sx, 0.1, d * 0.41), 6.6, 2.4, 2.8, green, LB.WHITE, Color(1.0, 0.6, 0.2))
	LB.add_frustum(st, Vector3(w * 0.33, 0.05, d * 0.10), 3.4, 0.6, 2.6, 11, Color(0.38, 0.34, 0.28), STONE)
	LB._transformers(st, Vector3(w * 0.32, 0.1, d * 0.38))


static func _nuclear_plant(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.50, 0.50, 0.48), STONE)
	# Cooling towers: wide foot, narrow waist, slightly wider mouth
	for sx: float in [-0.27, 0.14]:
		var c: Vector3 = Vector3(w * sx, 0.0, -d * 0.24)
		var r: float = minf(w * 0.17, d * 0.22)
		var prev: float = r
		var rings: int = 8
		for i: int in range(rings):
			var t: float = float(i + 1) / float(rings)
			var rr: float = r * (0.60 + 0.40 * pow(absf(t - 0.74) / 0.74, 1.6))
			LB.add_frustum(st, c + Vector3(0.0, 32.0 * float(i) / float(rings), 0.0), prev, rr, 32.0 / float(rings), 24, Color(0.76, 0.75, 0.72).darkened(0.015 * float(i % 2)), STONE, false)
			prev = rr
		LB.add_frustum(st, c + Vector3(0.0, 31.4, 0.0), prev * 0.94, prev * 0.94, 0.4, 24, Color(0.34, 0.34, 0.34), TRIM)
		LB.add_frustum(st, c, r + 0.7, r + 0.7, 0.5, 24, Color(0.60, 0.60, 0.58), STONE)
		LB.add_frustum(st, c + Vector3(0.0, 0.5, 0.0), r + 0.1, r + 0.1, 2.2, 24, Color(0.14, 0.15, 0.16), TRIM, false)
		for i: int in range(16):
			var a0: float = float(i) / 16.0 * TAU
			var a1: float = a0 + TAU / 32.0
			var top: Vector3 = c + Vector3(cos(a1) * (r + 0.25), 2.9, sin(a1) * (r + 0.25))
			for foot: float in [a0, a0 + TAU / 16.0]:
				LB.add_beam(st, c + Vector3(cos(foot) * (r + 0.4), 0.4, sin(foot) * (r + 0.4)), top, 0.28, Color(0.72, 0.71, 0.68))
	# Reactor domes
	for sx: float in [-0.24, 0.04]:
		var c: Vector3 = Vector3(w * sx, 0.0, d * 0.16)
		LB.add_frustum(st, c, 4.6, 4.6, 9.0, 22, Color(0.80, 0.79, 0.76), STONE, false)
		for i: int in range(5):
			var a0: float = float(i) / 5.0 * PI * 0.5
			var a1: float = float(i + 1) / 5.0 * PI * 0.5
			LB.add_frustum(st, c + Vector3(0.0, 9.0 + sin(a0) * 4.0, 0.0), cos(a0) * 4.6, cos(a1) * 4.6, (sin(a1) - sin(a0)) * 4.0, 22, Color(0.84, 0.83, 0.80), STONE, i == 4)
		LB.add_frustum(st, c + Vector3(0.0, 7.0, 0.0), 4.66, 4.66, 0.8, 22, Color(0.18, 0.42, 0.60), TRIM, false)
	shed(st, Vector3(w * 0.33, 0.0, d * 0.14), Vector3(w * 0.24, 9.0, d * 0.44), CLAD, Color(0.18, 0.42, 0.60))
	shed(st, Vector3(-w * 0.10, 0.0, d * 0.36), Vector3(w * 0.40, 5.0, d * 0.12), CLAD.darkened(0.08), Color(0.18, 0.42, 0.60))
	LB._transformers(st, Vector3(w * 0.36, 0.1, -d * 0.30))
	LB._transformers(st, Vector3(w * 0.36, 0.1, -d * 0.20))
	# Fence
	for sz: float in [-0.485, 0.485]:
		for y: float in [0.8, 1.6]:
			OPS.add_box(st, Vector3(0.0, y, d * sz), Vector3(w * 0.97, 0.08, 0.08), LB.STEEL, TRIM, 1.0, 0.2)


static func _water_works(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.GRASS.lightened(0.02), LAWN)
	OPS.add_flat_slab(st, Vector3(-w * 0.22, 0.12, 0.0), w * 0.52, d * 0.94, LB.CONCRETE, STONE, 1.0, 0.2)
	var brick: Color = Color(0.58, 0.36, 0.26)
	OPS.add_box(st, Vector3(-w * 0.24, 4.2, d * 0.18), Vector3(w * 0.42, 8.4, d * 0.50), brick, BRICK, 0.0, 0.71)
	OPS.add_gable_roof(st, Vector3(-w * 0.24, 8.4, d * 0.18), w * 0.42, d * 0.50, 3.4, Color(0.30, 0.38, 0.42), brick, TRIM, 1.0, 0.3, 0.4)
	OPS.add_box(st, Vector3(-w * 0.24, 2.0, d * 0.435), Vector3(3.0, 3.8, 0.14), PIPE.darkened(0.2), TRIM, 1.0, 0.3)
	tank(st, Vector3(-w * 0.24, 0.0, -d * 0.28), minf(w, d) * 0.15, 8.0, Color(0.66, 0.76, 0.80))
	for sz: float in [-0.30, 0.0, 0.30]:
		basin(st, Vector3(w * 0.27, 0.0, d * sz), minf(w * 0.18, d * 0.135))
		LB.add_beam(st, Vector3(w * 0.10, 0.7, d * sz), Vector3(-w * 0.04, 0.7, d * sz), 0.7, PIPE)
	LB.add_beam(st, Vector3(w * 0.04, 0.7, -d * 0.32), Vector3(w * 0.04, 0.7, d * 0.32), 0.7, PIPE)


## A simple stand-in: four well heads piped to a pump house and a tank.
static func _deep_wells(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.GRASS.lightened(0.02), LAWN)
	shed(st, Vector3(w * 0.22, 0.0, d * 0.20), Vector3(w * 0.40, 5.0, d * 0.36), CLAD, PIPE)
	tank(st, Vector3(w * 0.24, 0.0, -d * 0.24), minf(w, d) * 0.17, 9.0, Color(0.66, 0.76, 0.80))
	for sz: float in [-0.34, -0.12, 0.12, 0.34]:
		OPS.add_box(st, Vector3(-w * 0.28, 0.3, d * sz), Vector3(w * 0.16, 0.6, d * 0.13), LB.CONCRETE, STONE, 1.0, 0.2)
		LB.add_frustum(st, Vector3(-w * 0.28, 0.6, d * sz), 0.9, 0.7, 2.6, 12, PIPE, TRIM)
		LB.add_beam(st, Vector3(-w * 0.28, 1.4, d * sz), Vector3(-w * 0.06, 1.4, d * sz), 0.6, PIPE)
	LB.add_beam(st, Vector3(-w * 0.06, 1.4, -d * 0.34), Vector3(-w * 0.06, 1.4, d * 0.34), 0.7, PIPE)
	LB.add_beam(st, Vector3(-w * 0.06, 1.4, d * 0.12), Vector3(w * 0.04, 1.4, d * 0.12), 0.7, PIPE)


static func _water_treatment(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	var r: float = minf(w, d) * 0.15
	for sx: float in [-0.30, 0.04]:
		for sz: float in [-0.30, 0.06]:
			basin(st, Vector3(w * sx, 0.0, d * sz), r)
	# Long aeration channels
	for i: int in range(3):
		var x: float = w * 0.28 + float(i) * w * 0.075
		OPS.add_box(st, Vector3(x, 0.7, -d * 0.12), Vector3(w * 0.066, 1.4, d * 0.62), Color(0.62, 0.62, 0.60), STONE, 1.0, 0.2)
		OPS.add_flat_slab(st, Vector3(x, 1.42, -d * 0.12), w * 0.05, d * 0.60, Color(0.30, 0.36, 0.26), TRIM, 1.0, 0.2)
	shed(st, Vector3(-w * 0.16, 0.0, d * 0.35), Vector3(w * 0.52, 5.0, d * 0.18), CLAD, PIPE)
	for sx: float in [0.24, 0.40]:
		LB.add_frustum(st, Vector3(w * sx, 0.0, d * 0.34), 2.2, 2.6, 3.0, 16, Color(0.60, 0.66, 0.62), TRIM, false)
		LB.add_frustum(st, Vector3(w * sx, 3.0, d * 0.34), 2.6, 0.4, 2.6, 16, Color(0.60, 0.66, 0.62), TRIM)
	LB.add_beam(st, Vector3(-w * 0.13, 0.8, -d * 0.44), Vector3(-w * 0.13, 0.8, d * 0.26), 0.6, PIPE)


static func _landfill(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, DIRT, STONE)
	OPS.add_flat_slab(st, Vector3(w * 0.30, 0.12, d * 0.10), 4.0, d * 0.78, YARD, STONE, 1.0, 0.2)
	# Heaps with loose rubbish on them
	var heaps: Array[Vector4] = [Vector4(-0.22, -0.22, 7.6, 5.4), Vector4(-0.26, 0.16, 6.4, 4.2), Vector4(0.02, -0.30, 5.6, 3.4), Vector4(-0.02, 0.10, 4.6, 2.6)]
	var litter: Array[Color] = [Color(0.72, 0.72, 0.70), Color(0.24, 0.34, 0.50), Color(0.60, 0.22, 0.18), Color(0.70, 0.60, 0.24), Color(0.16, 0.17, 0.18), Color(0.28, 0.44, 0.28)]
	for k: int in range(heaps.size()):
		var h: Vector4 = heaps[k]
		var c: Vector3 = Vector3(h.x * w, 0.0, h.y * d)
		LB.add_frustum(st, c, h.z, h.z * 0.62, h.w * 0.6, 13, Color(0.36, 0.31, 0.24), STONE, false)
		LB.add_frustum(st, c + Vector3(0.0, h.w * 0.6, 0.0), h.z * 0.62, h.z * 0.14, h.w * 0.4, 13, Color(0.42, 0.37, 0.29), STONE)
		for i: int in range(26):
			var a: float = float(i) * 2.399 + float(k)
			var t: float = 0.15 + 0.8 * float((i * 7) % 13) / 12.0
			var y: float = h.w * clampf(1.25 * (1.0 - t), 0.05, 0.98)
			var s: float = 0.35 + 0.12 * float(i % 4)
			OPS.add_box(st, c + Vector3(cos(a) * h.z * t, y, sin(a) * h.z * t), Vector3(s * 1.5, s, s), litter[(i + k) % litter.size()], TRIM, 1.0, 0.2)
	# Bulldozer, lorry and gate hut
	var dz: Vector3 = Vector3(w * 0.12, 0.1, d * 0.30)
	OPS.add_box(st, dz + Vector3(0.0, 1.2, 0.0), Vector3(2.2, 1.4, 3.6), Color(0.84, 0.62, 0.12), TRIM, 1.0, 0.2)
	OPS.add_box(st, dz + Vector3(0.0, 2.4, -0.6), Vector3(1.8, 1.4, 1.6), LB.DARK, TRIM, 1.0, 0.2)
	OPS.add_box(st, dz + Vector3(0.0, 0.9, 2.2), Vector3(3.2, 1.4, 0.3), LB.STEEL, TRIM, 1.0, 0.2)
	LB._vehicle(st, Vector3(w * 0.30, 0.1, d * 0.12), 6.6, 2.4, 2.8, Color(0.30, 0.46, 0.28), LB.WHITE, Color(1.0, 0.6, 0.2))
	OPS.add_box(st, Vector3(w * 0.42, 1.5, d * 0.40), Vector3(3.0, 3.0, 3.0), LB.WHITE.darkened(0.1), TRIM, 1.0, 0.2, ROOF)
	for sx: float in [-0.485, 0.485]:
		OPS.add_box(st, Vector3(w * sx, 1.0, 0.0), Vector3(0.1, 1.9, d * 0.96), Color(0.44, 0.46, 0.46), TRIM, 1.0, 0.2)


static func _recycling_center(st: SurfaceTool, w: float, d: float) -> void:
	var green: Color = Color(0.22, 0.48, 0.30)
	LB._slab(st, w, d, YARD, STONE)
	shed(st, Vector3(-w * 0.10, 0.0, -d * 0.20), Vector3(w * 0.70, 9.0, d * 0.44), LB.WHITE.darkened(0.04), green)
	for i: int in range(3):
		OPS.add_box(st, Vector3(-w * 0.10 + (float(i) - 1.0) * w * 0.21, 2.6, d * 0.025), Vector3(w * 0.16, 5.0, 0.14), LB.DARK, TRIM, 1.0, 0.3)
	# Solar panels on the roof
	for i: int in range(4):
		OPS.add_box(st, Vector3(-w * 0.10 + (float(i) - 1.5) * w * 0.15, 9.7, -d * 0.20), Vector3(w * 0.12, 0.14, d * 0.30), Color(0.08, 0.14, 0.28), TRIM, 1.0, 0.3)
	# Bales and coloured containers
	var cols: Array[Color] = [Color(0.18, 0.36, 0.60), Color(0.74, 0.60, 0.14), green, Color(0.60, 0.22, 0.18)]
	for i: int in range(4):
		OPS.add_box(st, Vector3(-w * 0.36 + float(i) * w * 0.17, 1.2, d * 0.38), Vector3(w * 0.13, 2.4, 3.0), cols[i], TRIM, 1.0, 0.2)
		OPS.add_box(st, Vector3(-w * 0.36 + float(i) * w * 0.17, 2.3, d * 0.38), Vector3(w * 0.11, 0.3, 2.6), cols[i].darkened(0.4), TRIM, 1.0, 0.2)
	for i: int in range(9):
		OPS.add_box(st, Vector3(w * 0.36 + float(i % 3) * 1.5 - 1.5, 0.75 + float(i / 6) * 1.3, -d * 0.30 + float((i / 3) % 2) * 1.6), Vector3(1.4, 1.2, 1.4), Color(0.56, 0.46, 0.32).lightened(0.05 * float(i % 3)), STONE, 1.0, 0.2)
	LB._vehicle(st, Vector3(w * 0.34, 0.1, d * 0.12), 6.6, 2.4, 2.8, green, LB.WHITE, Color(1.0, 0.6, 0.2))
