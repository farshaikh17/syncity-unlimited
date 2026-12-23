class_name ExtensionModels
extends RefCounted
## Small annexes that are added to public buildings: one tile (8 by 8 meters) each. +Z is the street front.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")
const TRIM: float = OPS.MAT_TRIM
const STONE: float = OPS.MAT_STONE
const BRICK: float = OPS.MAT_BRICK
const ROOF: float = OPS.MAT_ROOF
const SIGN: float = OPS.MAT_SIGN
const GLASS: float = OPS.MAT_GLASS
const RED: Color = Color(0.70, 0.17, 0.13)
const BLUE: Color = Color(0.13, 0.25, 0.52)


## Returns false when there is no annex with this name.
static func build(st: SurfaceTool, id: String, w: float, d: float) -> bool:
	match id:
		"class_wing":
			_block(st, w, d, 6.4, Color(0.60, 0.33, 0.24), BRICK, Color(0.85, 0.82, 0.74))
		"ward":
			_block(st, w, d, 9.6, Color(0.84, 0.85, 0.84), STONE, Color(0.20, 0.52, 0.55))
			_cross(st, Vector3(0.0, 8.2, d * 0.41), 1.5)
		"cells":
			_block(st, w, d, 6.0, Color(0.56, 0.56, 0.55), STONE, BLUE)
			for i: int in range(5):
				OPS.add_box(st, Vector3((float(i) - 2.0) * 0.5, 4.2, d * 0.41), Vector3(0.09, 1.5, 0.09), LB.DARK, TRIM, 1.0, 0.2)
		"science_lab":
			_science_lab(st, w, d)
		"school_bus":
			_bus_stop(st, w, d)
		"ambulance_bay":
			_garage(st, w, d, Color(0.86, 0.87, 0.86), Color(0.20, 0.52, 0.55), LB.WHITE, RED)
			_cross(st, Vector3(0.0, 4.6, -d * 0.03), 1.1)
		"patrol_garage":
			_garage(st, w, d, Color(0.58, 0.60, 0.62), BLUE, LB.WHITE, BLUE)
		"engine_bay":
			_garage(st, w, d, Color(0.62, 0.32, 0.24), RED, RED, LB.WHITE)
		"helipad":
			_helipad(st, w, d)
		"drill_tower":
			_drill_tower(st, w, d)
		"turbine_hall":
			LB._slab(st, w, d, IndustryLandmarks.YARD, STONE)
			IndustryLandmarks.shed(st, Vector3(0.0, 0.0, -0.4), Vector3(w * 0.86, 7.4, d * 0.72), IndustryLandmarks.CLAD, Color(0.70, 0.40, 0.14))
			OPS.add_oct_prism(st, Vector3(-w * 0.2, 7.4, -0.6), 0.9, 1.6, 12, LB.STEEL, TRIM, 1.0, 0.3)
			OPS.add_oct_prism(st, Vector3(w * 0.2, 7.4, -0.6), 0.9, 1.6, 12, LB.STEEL, TRIM, 1.0, 0.3)
		"smoke_filter":
			_smoke_filter(st, w, d)
		"battery":
			_battery(st, w, d)
		"pump_house":
			_pump_house(st, w, d)
		"compactor":
			_compactor(st, w, d)
		"greenhouse":
			_greenhouse(st, w, d)
		"barn":
			_barn(st, w, d)
		"mine_shaft":
			_mine_shaft(st, w, d)
		"pumpjack":
			_pumpjack(st, w, d)
		"deep_drill":
			_deep_drill(st, w, d)
		"dust_screen":
			_smoke_filter(st, w, d)
		_:
			return false
	return true


static func _block(st: SurfaceTool, w: float, d: float, h: float, wall: Color, mat_id: float, trim: Color) -> void:
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	CivicLandmarks.wing(st, Vector3(0.0, 0.0, 0.0), Vector3(w * 0.88, h, d * 0.80), wall, mat_id, trim)
	OPS.add_box(st, Vector3(0.0, 1.4, d * 0.41), Vector3(1.5, 2.5, 0.12), LB.DARK, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 2.9, d * 0.46), Vector3(2.4, 0.16, 1.1), trim, TRIM, 1.0, 0.2)


static func _cross(st: SurfaceTool, c: Vector3, size: float) -> void:
	OPS.add_box(st, c, Vector3(size, size * 0.32, 0.12), RED, SIGN, 1.0, 0.2)
	OPS.add_box(st, c, Vector3(size * 0.32, size, 0.13), RED, SIGN, 1.0, 0.2)


static func _garage(st: SurfaceTool, w: float, d: float, wall: Color, stripe: Color, body: Color, body_stripe: Color) -> void:
	LB._slab(st, w, d, LB.ASPHALT, STONE)
	var c: Vector3 = Vector3(0.0, 0.0, -d * 0.24)
	OPS.add_box(st, c + Vector3(0.0, 2.6, 0.0), Vector3(w * 0.90, 5.2, d * 0.44), wall, TRIM, 1.0, 0.2, ROOF)
	OPS.add_box(st, c + Vector3(0.0, 4.9, 0.0), Vector3(w * 0.92, 0.6, d * 0.46), stripe, TRIM, 1.0, 0.2, ROOF)
	for sx: float in [-0.22, 0.22]:
		OPS.add_box(st, c + Vector3(sx * w, 1.8, d * 0.22 + 0.05), Vector3(w * 0.36, 3.4, 0.12), LB.DARK.lightened(0.1), TRIM, 1.0, 0.2)
	LB._vehicle(st, Vector3(w * 0.22, 0.1, d * 0.22), 4.0, 1.7, 2.0, body, body_stripe, Color(0.30, 0.52, 1.0))


static func _science_lab(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	OPS.add_box(st, Vector3(0.0, 2.8, 0.0), Vector3(w * 0.86, 5.6, d * 0.78), Color(0.38, 0.56, 0.62), GLASS, 0.85, 0.4, ROOF)
	OPS.add_box(st, Vector3(0.0, 5.8, 0.0), Vector3(w * 0.90, 0.5, d * 0.82), LB.WHITE, TRIM, 1.0, 0.2, ROOF)
	# Little observatory dome
	LB.add_frustum(st, Vector3(-1.2, 6.0, -0.8), 1.7, 1.7, 0.8, 14, LB.WHITE, TRIM, false)
	LB.add_frustum(st, Vector3(-1.2, 6.8, -0.8), 1.7, 1.1, 1.0, 14, LB.WHITE, TRIM, false)
	LB.add_frustum(st, Vector3(-1.2, 7.8, -0.8), 1.1, 0.1, 0.5, 14, LB.WHITE, TRIM)
	LB.add_beam(st, Vector3(-1.2, 7.4, -0.8), Vector3(0.1, 8.8, 0.3), 0.5, LB.DARK)


static func _bus_stop(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.ASPHALT, STONE)
	OPS.add_box(st, Vector3(0.0, 0.18, -d * 0.30), Vector3(w * 0.9, 0.24, d * 0.32), LB.CONCRETE, STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 2.7, -d * 0.30), Vector3(w * 0.7, 0.16, d * 0.28), Color(0.88, 0.62, 0.12), TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 1.5, -d * 0.42), Vector3(w * 0.7, 2.3, 0.08), Color(0.55, 0.68, 0.72), GLASS, 0.5, 0.2)
	LB._bench(st, Vector3(0.0, 0.3, -d * 0.34))
	OPS.add_box(st, Vector3(0.0, 1.55, d * 0.16), Vector3(w * 0.84, 2.2, 2.3), Color(0.92, 0.66, 0.10), TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 2.0, d * 0.16), Vector3(w * 0.80, 0.8, 2.36), LB.DARK, TRIM, 1.0, 0.2)
	for sx: float in [-0.28, 0.28]:
		OPS.add_box(st, Vector3(sx * w, 0.45, d * 0.16), Vector3(0.9, 0.9, 2.42), Color(0.08, 0.08, 0.09), TRIM, 1.0, 0.2)


static func _helipad(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	OPS.add_oct_prism(st, Vector3(0.0, 0.0, 0.0), w * 0.46, 0.7, 20, LB.ASPHALT, STONE, 1.0, 0.2)
	OPS.add_oct_prism(st, Vector3(0.0, 0.0, 0.0), w * 0.38, 0.73, 20, LB.WHITE, TRIM, 1.0, 0.2)
	OPS.add_oct_prism(st, Vector3(0.0, 0.0, 0.0), w * 0.34, 0.75, 20, LB.ASPHALT, STONE, 1.0, 0.2)
	# Helicopter
	OPS.add_oct_prism(st, Vector3(0.0, 1.1, 0.5), 0.95, 1.5, 12, RED, TRIM, 1.0, 0.2)
	LB.add_beam(st, Vector3(0.0, 2.1, 0.0), Vector3(0.0, 2.5, -3.2), 0.36, RED)
	OPS.add_box(st, Vector3(0.0, 2.9, -3.2), Vector3(0.12, 1.1, 0.6), LB.WHITE, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 2.0, 1.2), Vector3(1.2, 0.9, 0.7), LB.DARK, TRIM, 1.0, 0.2)
	for a: float in [0.4, 1.97]:
		LB.add_beam(st, Vector3(cos(a) * -3.0, 2.95, 0.5 + sin(a) * -3.0), Vector3(cos(a) * 3.0, 2.95, 0.5 + sin(a) * 3.0), 0.14, LB.DARK)
	for sx: float in [-0.8, 0.8]:
		LB.add_beam(st, Vector3(sx, 0.85, -0.8), Vector3(sx, 0.85, 1.9), 0.14, LB.DARK)
	for i: int in range(6):
		var ang: float = float(i) / 6.0 * TAU
		OPS.add_box(st, Vector3(cos(ang) * w * 0.44, 0.82, sin(ang) * w * 0.44), Vector3(0.24, 0.18, 0.24), Color(0.50, 1.0, 0.55), SIGN, 1.0, 0.2)


static func _drill_tower(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	OPS.add_box(st, Vector3(0.0, 7.0, -0.6), Vector3(3.8, 14.0, 3.8), Color(0.62, 0.32, 0.24), BRICK, 1.0, 0.3, ROOF)
	for i: int in range(4):
		var y: float = 2.4 + float(i) * 3.2
		OPS.add_box(st, Vector3(0.0, y + 0.8, 1.34), Vector3(1.5, 1.7, 0.1), LB.DARK, TRIM, 1.0, 0.2)
		OPS.add_box(st, Vector3(0.0, y - 0.2, 1.8), Vector3(3.0, 0.16, 1.0), LB.STEEL, TRIM, 1.0, 0.2)
	OPS.add_hip_roof(st, Vector3(0.0, 14.0, -0.6), 3.8, 3.8, 2.0, RED, 1.0, 0.3, 0.4)
	LB.add_beam(st, Vector3(1.4, 0.2, 3.4), Vector3(1.4, 11.0, 1.5), 0.3, LB.STEEL)


static func _smoke_filter(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, IndustryLandmarks.YARD, STONE)
	for sx: float in [-0.22, 0.22]:
		var c: Vector3 = Vector3(sx * w, 2.4, 0.0)
		OPS.add_box(st, c + Vector3(0.0, 3.2, 0.0), Vector3(2.8, 5.0, 4.6), IndustryLandmarks.CLAD, TRIM, 1.0, 0.3)
		LB.add_frustum(st, c + Vector3(0.0, -1.5, 0.0), 0.3, 1.5, 2.2, 10, LB.STEEL, TRIM, false)
		for lx: float in [-1.2, 1.2]:
			LB.add_beam(st, c + Vector3(lx, -2.4, 1.8), c + Vector3(lx, 0.8, 1.8), 0.22, LB.STEEL)
			LB.add_beam(st, c + Vector3(lx, -2.4, -1.8), c + Vector3(lx, 0.8, -1.8), 0.22, LB.STEEL)
	LB.add_beam(st, Vector3(-w * 0.42, 8.7, -1.0), Vector3(w * 0.42, 8.7, -1.0), 1.2, Color(0.30, 0.52, 0.36))


static func _battery(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.CONCRETE.darkened(0.1), STONE)
	for row: int in range(3):
		for sx: float in [-0.24, 0.24]:
			var c: Vector3 = Vector3(sx * w, 1.4, (float(row) - 1.0) * d * 0.29)
			OPS.add_box(st, c, Vector3(w * 0.40, 2.6, 1.5), LB.WHITE, TRIM, 1.0, 0.3)
			OPS.add_box(st, c + Vector3(0.0, 0.9, 0.78), Vector3(w * 0.34, 0.22, 0.06), Color(0.36, 0.95, 0.55), SIGN, 1.0, 0.3)
			for k: int in range(4):
				OPS.add_box(st, c + Vector3((float(k) - 1.5) * 0.7, -0.2, 0.77), Vector3(0.5, 1.4, 0.05), LB.STEEL, TRIM, 1.0, 0.3)


static func _pump_house(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	var wall: Color = Color(0.62, 0.42, 0.32)
	OPS.add_box(st, Vector3(-0.6, 2.0, -0.6), Vector3(w * 0.66, 4.0, d * 0.62), wall, BRICK, 0.0, 0.4)
	OPS.add_gable_roof(st, Vector3(-0.6, 4.0, -0.6), w * 0.66, d * 0.62, 1.6, Color(0.30, 0.42, 0.50), wall, BRICK, 1.0, 0.4)
	for i: int in range(2):
		var z: float = 2.0 + float(i) * 1.1
		LB.add_beam(st, Vector3(-w * 0.44, 0.9, z), Vector3(w * 0.44, 0.9, z), 0.6, IndustryLandmarks.PIPE)
		OPS.add_oct_prism(st, Vector3(1.6, 1.2, z), 0.42, 0.3, 10, RED, TRIM, 1.0, 0.2)


static func _compactor(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, IndustryLandmarks.YARD, STONE)
	OPS.add_box(st, Vector3(-1.2, 2.2, -0.8), Vector3(4.2, 4.2, 4.2), Color(0.30, 0.46, 0.28), TRIM, 1.0, 0.3, ROOF)
	LB.add_frustum(st, Vector3(-1.2, 4.3, -0.8), 1.2, 2.2, 1.6, 4, LB.STEEL, TRIM, false)
	LB.add_beam(st, Vector3(3.2, 0.6, 2.6), Vector3(-0.6, 5.4, -0.4), 0.9, Color(0.82, 0.62, 0.16))
	for i: int in range(5):
		OPS.add_box(st, Vector3(1.6 + float(i % 2) * 1.3, 0.55 + float(i / 4) * 1.0, -2.6 + float(i / 2) * 1.3), Vector3(1.1, 1.0, 1.1), [Color(0.52, 0.46, 0.38), Color(0.42, 0.50, 0.56), Color(0.60, 0.36, 0.28)][i % 3], TRIM, 1.0, 0.3)


static func _greenhouse(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.36, 0.42, 0.24), STONE)
	for sx: float in [-0.23, 0.23]:
		OPS.add_box(st, Vector3(sx * w, 1.3, 0.0), Vector3(w * 0.38, 2.4, d * 0.84), Color(0.56, 0.76, 0.66), GLASS, 0.6, 0.4)
		OPS.add_box(st, Vector3(sx * w, 2.7, 0.0), Vector3(w * 0.22, 0.6, d * 0.84), Color(0.62, 0.80, 0.72), GLASS, 0.6, 0.4)
		OPS.add_box(st, Vector3(sx * w, 0.2, 0.0), Vector3(w * 0.40, 0.4, d * 0.86), LB.WHITE, TRIM, 1.0, 0.2)


static func _barn(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.45, 0.38, 0.26), STONE)
	var red: Color = Color(0.56, 0.17, 0.13)
	OPS.add_box(st, Vector3(-w * 0.14, 2.0, 0.0), Vector3(w * 0.58, 4.0, d * 0.80), red, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(-w * 0.14, 4.5, 0.0), Vector3(w * 0.44, 1.0, d * 0.84), LB.DARK.lightened(0.2), TRIM, 1.0, 0.2, ROOF)
	OPS.add_box(st, Vector3(-w * 0.14, 5.3, 0.0), Vector3(w * 0.22, 0.7, d * 0.84), LB.DARK.lightened(0.2), TRIM, 1.0, 0.2, ROOF)
	OPS.add_box(st, Vector3(-w * 0.14, 1.4, d * 0.41), Vector3(w * 0.24, 2.8, 0.12), LB.WHITE, TRIM, 1.0, 0.2)
	LB.add_frustum(st, Vector3(w * 0.32, 0.1, -d * 0.18), 1.3, 1.3, 6.4, 14, Color(0.72, 0.74, 0.76), TRIM, false)
	LB.add_frustum(st, Vector3(w * 0.32, 6.5, -d * 0.18), 1.3, 0.2, 0.9, 14, Color(0.60, 0.62, 0.65), TRIM)


static func _mine_shaft(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.24, 0.23, 0.22), STONE)
	OPS.add_box(st, Vector3(0.0, 1.5, -d * 0.24), Vector3(w * 0.70, 3.0, d * 0.36), Color(0.45, 0.32, 0.25), TRIM, 1.0, 0.2, ROOF)
	_tower(st, Vector3(0.0, 0.0, d * 0.14), 1.5, 0.5, 8.5, Color(0.42, 0.22, 0.16))
	LB.add_beam(st, Vector3(0.0, 8.4, d * 0.14), Vector3(0.0, 3.0, -d * 0.12), 0.12, LB.DARK)


static func _pumpjack(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	var steel: Color = Color(0.70, 0.42, 0.12)
	_tower(st, Vector3(0.0, 0.0, 0.0), 1.1, 0.15, 3.6, steel)
	LB.add_beam(st, Vector3(0.0, 3.2, -d * 0.34), Vector3(0.0, 4.2, d * 0.34), 0.45, steel)
	OPS.add_box(st, Vector3(0.0, 3.8, d * 0.36), Vector3(0.6, 1.6, 0.6), steel, TRIM, 1.0, 0.2)
	LB.add_beam(st, Vector3(0.0, 3.2, d * 0.38), Vector3(0.0, 0.2, d * 0.38), 0.10, LB.DARK)
	OPS.add_box(st, Vector3(0.0, 1.0, -d * 0.34), Vector3(1.6, 1.8, 1.3), LB.DARK.lightened(0.1), TRIM, 1.0, 0.2)


static func _deep_drill(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	_tower(st, Vector3(0.0, 0.0, 0.0), 1.7, 0.35, 11.0, Color(0.80, 0.62, 0.16))
	LB.add_beam(st, Vector3(0.0, 0.2, 0.0), Vector3(0.0, 11.0, 0.0), 0.18, LB.DARK)
	OPS.add_box(st, Vector3(w * 0.30, 1.0, -d * 0.28), Vector3(w * 0.28, 2.0, d * 0.30), Color(0.25, 0.42, 0.52), TRIM, 1.0, 0.2)


## Four legs that lean together, with rings of cross beams.
static func _tower(st: SurfaceTool, foot: Vector3, wide: float, narrow: float, height: float, color: Color) -> void:
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i: int in range(4):
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		LB.add_beam(st, foot + Vector3(a.x * wide, 0.1, a.y * wide), foot + Vector3(a.x * narrow, height, a.y * narrow), 0.20, color)
		for ring: float in [0.35, 0.68, 1.0]:
			var r: float = lerpf(wide, narrow, ring)
			LB.add_beam(st, foot + Vector3(a.x * r, height * ring, a.y * r), foot + Vector3(b.x * r, height * ring, b.y * r), 0.12, color)
