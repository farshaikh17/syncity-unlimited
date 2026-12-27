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
			_dust_screen(st, w, d)
		# Stand-ins until there are models of their own.
		"runway":
			LB._slab(st, w, d, Color(0.24, 0.25, 0.27), STONE)
			for i: int in range(3):
				OPS.add_box(st, Vector3(0.0, 0.16, (float(i) - 1.0) * d * 0.3), Vector3(0.4, 0.06, d * 0.18), LB.WHITE, STONE, 1.0, 0.2)
		"terminal":
			_block(st, w, d, 5.6, Color(0.80, 0.84, 0.86), GLASS, BLUE)
		"cargo_cranes":
			LB._slab(st, w, d, LB.CONCRETE, STONE)
			for sx: float in [-1.0, 1.0]:
				OPS.add_box(st, Vector3(sx * w * 0.25, 4.5, 0.0), Vector3(0.5, 9.0, 0.5), RED, TRIM, 1.0, 0.2)
			OPS.add_box(st, Vector3(0.0, 9.0, 0.0), Vector3(w * 0.9, 0.6, 0.8), RED, TRIM, 1.0, 0.2)
		"cruise_berth":
			_block(st, w, d, 3.2, LB.WHITE, STONE, BLUE)
		"packing_line":
			_block(st, w, d, 4.8, Color(0.78, 0.66, 0.42), BRICK, Color(0.36, 0.50, 0.22))
		"clean_room":
			_block(st, w, d, 5.6, LB.WHITE, STONE, Color(0.20, 0.52, 0.55))
		"production_hall":
			_block(st, w, d, 7.0, Color(0.55, 0.58, 0.62), STONE, Color(0.70, 0.40, 0.14))
		"stand":
			LB._slab(st, w, d, LB.CONCRETE, STONE)
			for i: int in range(5):
				OPS.add_box(st, Vector3(0.0, 0.6 + float(i) * 0.8, d * 0.3 - float(i) * 1.2), Vector3(w * 0.9, 0.8, 1.2), BLUE if i % 2 == 0 else RED, STONE, 1.0, 0.2)
		"stadium_roof":
			LB._slab(st, w, d, LB.CONCRETE, STONE)
			OPS.add_box(st, Vector3(0.0, 6.0, 0.0), Vector3(0.45, 12.0, 0.45), LB.STEEL, TRIM, 1.0, 0.2)
			OPS.add_box(st, Vector3(0.0, 12.2, 0.0), Vector3(3.6, 1.6, 0.5), LB.WHITE, SIGN, 1.0, 0.2)
		"hall_wing":
			_block(st, w, d, 6.4, Color(0.86, 0.82, 0.72), STONE, BLUE)
		"research_wing":
			_block(st, w, d, 6.0, Color(0.84, 0.85, 0.86), STONE, Color(0.16, 0.34, 0.46))
		"gallery_wing":
			_block(st, w, d, 5.2, Color(0.88, 0.84, 0.76), STONE, Color(0.55, 0.30, 0.20))
		"playground":
			LB._slab(st, w, d, Color(0.62, 0.52, 0.34), STONE)
			for sx: float in [-1.0, 1.0]:
				OPS.add_box(st, Vector3(sx * 1.6, 1.2, 0.0), Vector3(0.2, 2.4, 0.2), RED, TRIM, 1.0, 0.2)
			OPS.add_box(st, Vector3(0.0, 2.4, 0.0), Vector3(3.4, 0.2, 0.2), RED, TRIM, 1.0, 0.2)
			OPS.add_box(st, Vector3(0.0, 0.7, 0.0), Vector3(1.2, 0.15, 0.5), BLUE, TRIM, 1.0, 0.2)
		"fountain":
			LB._slab(st, w, d, Color(0.46, 0.60, 0.34), STONE)
			OPS.add_oct_prism(st, Vector3(0.0, 0.1, 0.0), 2.4, 0.6, 12, LB.CONCRETE, STONE, 1.0, 0.3)
			OPS.add_oct_prism(st, Vector3(0.0, 0.7, 0.0), 2.0, 0.1, 12, Color(0.30, 0.60, 0.80), GLASS, 1.0, 0.3)
			OPS.add_oct_prism(st, Vector3(0.0, 0.8, 0.0), 0.3, 1.8, 8, LB.WHITE, STONE, 1.0, 0.3)
		"housing_block":
			_block(st, w, d, 9.6, Color(0.74, 0.46, 0.34), BRICK, LB.WHITE)
		"filter_beds":
			LB._slab(st, w, d, LB.CONCRETE, STONE)
			for sz: float in [-1.0, 1.0]:
				OPS.add_box(st, Vector3(0.0, 0.5, sz * d * 0.22), Vector3(w * 0.8, 0.8, d * 0.34), Color(0.24, 0.50, 0.58), GLASS, 1.0, 0.2)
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
	var housing: Color = Color(0.27, 0.40, 0.44)
	var frame: Color = Color(0.16, 0.22, 0.24)
	var door: Color = Color(0.72, 0.77, 0.76)
	var stripe: Color = Color(0.78, 0.64, 0.24)
	var front: float = d * 0.23
	# A single equipment hall with three accessible cabinet bays and a clear service apron.
	OPS.add_box(st, Vector3(0.0, 1.95, -d * 0.10), Vector3(w * 0.86, 3.6, d * 0.66), housing, TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(0.0, 3.85, -d * 0.10), Vector3(w * 0.91, 0.25, d * 0.71), frame, ROOF, 1.0, 0.3)
	for bay: int in range(3):
		var x: float = (float(bay) - 1.0) * w * 0.26
		OPS.add_box(st, Vector3(x, 1.72, front), Vector3(w * 0.22, 2.72, 0.18), door, TRIM, 1.0, 0.3)
		OPS.add_box(st, Vector3(x, 2.55, front + 0.11), Vector3(w * 0.16, 0.38, 0.05), frame, TRIM, 1.0, 0.3)
		OPS.add_box(st, Vector3(x, 0.64, front + 0.11), Vector3(w * 0.22, 0.14, 0.05), stripe, SIGN, 1.0, 0.3)
		OPS.add_box(st, Vector3(x + w * 0.07, 1.47, front + 0.13), Vector3(0.09, 0.30, 0.08), frame, TRIM, 1.0, 0.3)
	for side: float in [-1.0, 1.0]:
		LB.add_frustum(st, Vector3(side * w * 0.41, 0.15, d * 0.42), 0.13, 0.13, 0.85, 8, stripe, TRIM)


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
	LB._slab(st, w, d, Color(0.36, 0.29, 0.20), OPS.MAT_LAWN)
	var glass: Color = Color(0.66, 0.82, 0.78)
	var shape: Array[Vector2] = [Vector2(-1.65, 0.0), Vector2(-1.65, 1.5), Vector2(-1.05, 2.45), Vector2(0.0, 2.95), Vector2(1.05, 2.45), Vector2(1.65, 1.5), Vector2(1.65, 0.0)]
	var back: float = -d * 0.45
	var front: float = d * 0.20
	for sx: float in [-0.235, 0.235]:
		var at: Vector3 = Vector3(sx * w, 0.35, 0.0)
		OPS.add_box(st, Vector3(at.x, 0.28, (back + front) * 0.5), Vector3(3.5, 0.36, front - back + 0.2), Color(0.55, 0.36, 0.28), BRICK, 1.0, 0.2)
		_tunnel(st, at, shape, back, front, glass, glass.darkened(0.1), TRIM)
		# White ribs outside the glass, a door and open roof windows
		for i: int in range(4):
			var z: float = lerpf(back, front, float(i) / 3.0)
			for k: int in range(shape.size() - 1):
				LB.add_beam(st, at + Vector3(shape[k].x, shape[k].y, z), at + Vector3(shape[k + 1].x, shape[k + 1].y, z), 0.11, LB.WHITE)
		for y: int in [1, 3, 5] as Array[int]:
			LB.add_beam(st, at + Vector3(shape[y].x, shape[y].y, back), at + Vector3(shape[y].x, shape[y].y, front), 0.10, LB.WHITE)
		OPS.add_box(st, at + Vector3(0.0, 0.85, front + 0.03), Vector3(0.95, 1.9, 0.08), Color(0.40, 0.55, 0.50), TRIM, 1.0, 0.2)
		OPS.add_box(st, at + Vector3(0.62, 2.95, back + 1.6), Vector3(0.9, 0.06, 1.1), glass.lightened(0.2), TRIM, 1.0, 0.2)
	# Young plants in rows, crates and a rain barrel
	for row: int in range(3):
		var z: float = d * 0.29 + float(row) * 0.62
		OPS.add_box(st, Vector3(-0.8, 0.14, z), Vector3(w * 0.66, 0.16, 0.36), Color(0.26, 0.18, 0.11), OPS.MAT_LAWN, 1.0, 0.2)
		for i: int in range(5):
			OPS.add_gem(st, Vector3(-3.0 + float(i) * 1.1, 0.38, z), 0.22, 0.26, Color(0.36, 0.55, 0.18) if row != 1 else Color(0.60, 0.22, 0.16), OPS.MAT_LAWN, 0.2)
	OPS.add_oct_prism(st, Vector3(3.2, 0.1, d * 0.30), 0.42, 1.1, 10, Color(0.22, 0.40, 0.52), TRIM, 1.0, 0.2)
	for i: int in range(3):
		OPS.add_box(st, Vector3(2.7 + float(i % 2) * 0.75, 0.32 + float(i / 2) * 0.45, d * 0.43), Vector3(0.7, 0.44, 0.55), Color(0.66, 0.50, 0.30), TRIM, 1.0, 0.2)


static func _barn(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.45, 0.38, 0.26), OPS.MAT_LAWN)
	var red: Color = Color(0.56, 0.17, 0.13)
	var roof: Color = Color(0.36, 0.37, 0.40)
	var at: Vector3 = Vector3(-w * 0.13, 0.1, 0.0)
	var back: float = -d * 0.44
	var front: float = d * 0.26
	# Walls with a bent roof over them
	_tunnel(st, at, [Vector2(-2.3, 0.0), Vector2(-2.3, 2.7), Vector2(-1.55, 4.3), Vector2(0.0, 5.2), Vector2(1.55, 4.3), Vector2(2.3, 2.7), Vector2(2.3, 0.0)] as Array[Vector2], back, front, red, red, TRIM)
	var eaves: Array[Vector2] = [Vector2(-2.62, 2.45), Vector2(-1.65, 4.48), Vector2(0.0, 5.42), Vector2(1.65, 4.48), Vector2(2.62, 2.45)]
	for i: int in range(4):
		_plate(st, at, eaves[i], eaves[i + 1], back - 0.3, front + 0.45, 0.16, roof.lightened(0.05 * float(i % 2)))
	for i: int in range(4):
		LB.add_beam(st, at + Vector3(eaves[i].x, eaves[i].y - 0.05, front + 0.47), at + Vector3(eaves[i + 1].x, eaves[i + 1].y - 0.05, front + 0.47), 0.2, LB.WHITE)
	# Double door with crossed boards, a hay loft and corner boards
	OPS.add_box(st, at + Vector3(0.0, 1.25, front + 0.04), Vector3(2.5, 2.5, 0.08), red.darkened(0.25), TRIM, 1.0, 0.2)
	for side: float in [-0.62, 0.62]:
		LB.add_beam(st, at + Vector3(side - 0.55, 0.1, front + 0.1), at + Vector3(side + 0.55, 2.4, front + 0.1), 0.12, LB.WHITE)
		LB.add_beam(st, at + Vector3(side + 0.55, 0.1, front + 0.1), at + Vector3(side - 0.55, 2.4, front + 0.1), 0.12, LB.WHITE)
	for x: float in [-1.25, 0.0, 1.25]:
		LB.add_beam(st, at + Vector3(x, 0.0, front + 0.1), at + Vector3(x, 2.5, front + 0.1), 0.14, LB.WHITE)
	LB.add_beam(st, at + Vector3(-1.3, 2.5, front + 0.1), at + Vector3(1.3, 2.5, front + 0.1), 0.14, LB.WHITE)
	OPS.add_box(st, at + Vector3(0.0, 3.75, front + 0.04), Vector3(0.95, 0.95, 0.1), LB.WHITE, TRIM, 1.0, 0.2)
	OPS.add_box(st, at + Vector3(0.0, 3.75, front + 0.07), Vector3(0.72, 0.72, 0.1), LB.DARK, TRIM, 1.0, 0.2)
	for sx: float in [-2.3, 2.3]:
		LB.add_beam(st, at + Vector3(sx, 0.0, front), at + Vector3(sx, 2.7, front), 0.18, LB.WHITE)
	for i: int in range(3):
		OPS.add_box(st, at + Vector3(2.33, 1.5, lerpf(back, front, 0.22 + 0.28 * float(i))), Vector3(0.08, 0.8, 0.7), LB.WHITE, TRIM, 1.0, 0.2)
	# Silo with hoops, a dome and a ladder
	var silo: Vector3 = Vector3(w * 0.33, 0.1, -d * 0.22)
	LB.add_frustum(st, silo, 1.15, 1.15, 6.4, 16, Color(0.74, 0.76, 0.78), TRIM, false)
	for i: int in range(4):
		LB.add_frustum(st, silo + Vector3(0.0, 0.9 + float(i) * 1.6, 0.0), 1.2, 1.2, 0.14, 16, LB.STEEL.darkened(0.25), TRIM, false)
	LB.add_frustum(st, silo + Vector3(0.0, 6.4, 0.0), 1.22, 0.85, 0.6, 16, Color(0.56, 0.20, 0.16), TRIM, false)
	LB.add_frustum(st, silo + Vector3(0.0, 7.0, 0.0), 0.85, 0.12, 0.4, 16, Color(0.56, 0.20, 0.16), TRIM)
	LB.add_beam(st, silo + Vector3(0.0, 0.0, 1.22), silo + Vector3(0.0, 6.4, 1.22), 0.16, LB.DARK)
	# Round bales and a fence
	for i: int in range(3):
		LB.add_frustum(st, Vector3(2.0 + float(i) * 0.85, 0.1, d * 0.14 + float(i % 2) * 0.7), 0.48, 0.48, 0.8, 10, Color(0.76, 0.62, 0.28), OPS.MAT_LAWN)
	for i: int in range(5):
		LB.add_beam(st, Vector3(-3.7 + float(i) * 1.85, 0.1, d * 0.45), Vector3(-3.7 + float(i) * 1.85, 1.05, d * 0.45), 0.14, LB.WHITE)
	for y: float in [0.5, 0.9]:
		LB.add_beam(st, Vector3(-3.7, y, d * 0.45), Vector3(3.7, y, d * 0.45), 0.10, LB.WHITE)


static func _mine_shaft(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.30, 0.27, 0.24), TRIM)
	var iron: Color = Color(0.44, 0.20, 0.15)
	var shaft: Vector3 = Vector3(-w * 0.12, 0.1, d * 0.16)
	# Winding house with the engine that pulls the cage
	var wall: Color = Color(0.52, 0.29, 0.22)
	OPS.add_box(st, Vector3(-w * 0.10, 1.6, -d * 0.30), Vector3(w * 0.62, 3.2, d * 0.32), wall, BRICK, 1.0, 0.2)
	OPS.add_gable_roof(st, Vector3(-w * 0.10, 3.2, -d * 0.30), w * 0.62, d * 0.32, 1.3, Color(0.34, 0.35, 0.38), wall, BRICK, 1.0, 0.2, 0.25)
	for i: int in range(3):
		OPS.add_box(st, Vector3(-w * 0.10 + (float(i) - 1.0) * 1.5, 1.7, -d * 0.138), Vector3(0.75, 1.3, 0.08), Color(0.78, 0.74, 0.58) if i != 1 else LB.DARK, TRIM, 1.0, 0.2)
	# Headframe: a braced tower, two long legs towards the engine, and the big wheel on top
	_tower(st, shaft, 1.15, 0.75, 8.2, iron)
	for sx: float in [-0.7, 0.7]:
		LB.add_beam(st, shaft + Vector3(sx, 8.1, 0.0), shaft + Vector3(sx * 1.9, 0.0, -2.0), 0.26, iron)
	OPS.add_box(st, shaft + Vector3(0.0, 8.25, 0.0), Vector3(2.3, 0.16, 2.3), iron.darkened(0.3), TRIM, 1.0, 0.2)
	_wheel(st, shaft + Vector3(0.0, 9.55, 0.0), 1.15, 0.16, LB.DARK.lightened(0.08))
	for sx: float in [-0.35, 0.35]:
		LB.add_beam(st, shaft + Vector3(sx, 8.3, -0.7), shaft + Vector3(sx, 9.55, 0.0), 0.16, iron)
		LB.add_beam(st, shaft + Vector3(sx, 8.3, 0.7), shaft + Vector3(sx, 9.55, 0.0), 0.16, iron)
	LB.add_beam(st, shaft + Vector3(0.0, 10.65, -0.3), Vector3(shaft.x, 4.0, -d * 0.24), 0.07, LB.DARK)
	LB.add_beam(st, shaft + Vector3(0.0, 9.4, 1.12), shaft + Vector3(0.0, 0.2, 0.3), 0.07, LB.DARK)
	OPS.add_box(st, shaft + Vector3(0.0, 0.35, 0.0), Vector3(1.9, 0.6, 1.9), LB.CONCRETE, STONE, 1.0, 0.2)
	OPS.add_box(st, shaft + Vector3(0.0, 0.67, 0.0), Vector3(1.3, 0.06, 1.3), LB.DARK, TRIM, 1.0, 0.2)
	# Rails with two full wagons
	for sz: float in [-0.35, 0.35]:
		LB.add_beam(st, Vector3(-w * 0.46, 0.16, d * 0.41 + sz), Vector3(w * 0.46, 0.16, d * 0.41 + sz), 0.10, LB.STEEL)
	for i: int in range(2):
		var cart: Vector3 = Vector3(0.6 + float(i) * 1.9, 0.75, d * 0.41)
		OPS.add_box(st, cart, Vector3(1.5, 0.75, 1.0), Color(0.30, 0.36, 0.40), TRIM, 1.0, 0.2)
		OPS.add_gem(st, cart + Vector3(0.0, 0.42, 0.0), 0.62, 0.32, Color(0.10, 0.10, 0.11), STONE, 0.2)
	LB.add_frustum(st, Vector3(w * 0.33, 0.1, 0.1), 1.25, 0.15, 1.5, 9, Color(0.12, 0.12, 0.13), STONE)


static func _dust_screen(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, IndustryLandmarks.YARD, STONE)
	var clad: Color = Color(0.72, 0.74, 0.73)
	var green: Color = Color(0.24, 0.44, 0.33)
	# Filter house on legs, with three hoppers for the caught dust
	OPS.add_box(st, Vector3(-0.3, 4.3, -d * 0.12), Vector3(w * 0.74, 3.4, d * 0.42), clad, TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(-0.3, 6.1, -d * 0.12), Vector3(w * 0.78, 0.24, d * 0.46), green, TRIM, 1.0, 0.3)
	for i: int in range(7):
		LB.add_beam(st, Vector3(-0.3 - w * 0.33 + float(i) * w * 0.11, 2.7, d * 0.1), Vector3(-0.3 - w * 0.33 + float(i) * w * 0.11, 5.95, d * 0.1), 0.11, clad.darkened(0.22))
	for i: int in range(3):
		var x: float = -0.3 + (float(i) - 1.0) * 1.9
		LB.add_frustum(st, Vector3(x, 1.2, -d * 0.12), 0.22, 0.95, 1.45, 8, LB.STEEL, TRIM, false)
		LB.add_frustum(st, Vector3(x, 6.2, -d * 0.12), 0.42, 0.42, 0.35, 10, LB.STEEL, TRIM)
	for sx: float in [-0.36, 0.36]:
		for z: float in [-d * 0.31, d * 0.07]:
			LB.add_beam(st, Vector3(-0.3 + sx * w, 0.1, z), Vector3(-0.3 + sx * w, 2.7, z), 0.24, green)
	OPS.add_box(st, Vector3(-0.3, 0.7, -d * 0.12), Vector3(w * 0.70, 0.3, 0.7), LB.DARK, TRIM, 1.0, 0.3)
	# The duct in and the clean air out
	var duct: Color = Color(0.60, 0.62, 0.63)
	OPS.add_box(st, Vector3(-w * 0.42, 2.4, d * 0.27), Vector3(0.8, 4.8, 0.8), duct, TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(-w * 0.42, 4.4, d * 0.15), Vector3(0.8, 0.8, d * 0.24), duct.lightened(0.05), TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(-w * 0.36, 4.4, d * 0.06), Vector3(1.4, 0.8, 0.8), duct.lightened(0.05), TRIM, 1.0, 0.3)
	LB.add_frustum(st, Vector3(w * 0.42, 0.1, -d * 0.36), 0.48, 0.40, 9.0, 12, duct, TRIM)
	LB.add_frustum(st, Vector3(w * 0.42, 7.8, -d * 0.36), 0.47, 0.46, 0.5, 12, green, TRIM, false)
	# A water cannon that keeps the yard wet, and its tank
	OPS.add_box(st, Vector3(1.2, 0.4, d * 0.32), Vector3(1.3, 0.5, 1.3), Color(0.82, 0.62, 0.16), TRIM, 1.0, 0.3)
	LB.add_frustum(st, Vector3(1.2, 0.65, d * 0.32), 0.22, 0.18, 0.8, 8, LB.DARK, TRIM)
	OPS.add_box(st, Vector3(1.2, 1.7, d * 0.32), Vector3(0.6, 0.6, 1.0), Color(0.82, 0.62, 0.16), TRIM, 1.0, 0.3)
	LB.add_frustum(st, Vector3(1.2, 1.9, d * 0.36), 0.2, 0.3, 0.5, 8, LB.DARK, TRIM)
	OPS.add_oct_prism(st, Vector3(-1.2, 0.1, d * 0.34), 0.8, 1.7, 12, Color(0.24, 0.44, 0.56), TRIM, 1.0, 0.3)


static func _pumpjack(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.44, 0.37, 0.28), TRIM)
	OPS.add_box(st, Vector3(0.0, 0.25, -0.4), Vector3(2.4, 0.4, d * 0.80), LB.CONCRETE, STONE, 1.0, 0.2)
	var paint: Color = Color(0.74, 0.40, 0.10)
	var top: Vector3 = Vector3(0.0, 4.3, 0.2)
	# Four legs that carry the walking beam
	for sx: float in [-0.85, 0.85]:
		LB.add_beam(st, Vector3(sx, 0.4, 1.3), top + Vector3(sx * 0.2, 0.0, 0.0), 0.22, paint)
		LB.add_beam(st, Vector3(sx, 0.4, -0.9), top + Vector3(sx * 0.2, 0.0, 0.0), 0.22, paint)
		LB.add_beam(st, Vector3(sx * 0.62, 1.9, 0.9), Vector3(sx * 0.62, 1.9, -0.48), 0.12, paint)
	LB.add_beam(st, Vector3(-0.52, 1.9, 0.9), Vector3(0.52, 1.9, 0.9), 0.12, paint)
	OPS.add_box(st, top, Vector3(0.8, 0.36, 0.5), LB.DARK, TRIM, 1.0, 0.2)
	var nose: Vector3 = Vector3(0.0, 4.95, 2.35)
	var tail: Vector3 = Vector3(0.0, 4.15, -2.5)
	LB.add_beam(st, tail, nose, 0.42, paint)
	# The curved horse head, and the rod that goes down the well
	for i: int in range(4):
		var a: float = lerpf(0.5, -0.95, float(i) / 3.0)
		OPS.add_box(st, Vector3(0.0, 4.35 + sin(a) * 1.05, 1.75 + cos(a) * 1.0), Vector3(0.5, 0.62, 0.62), paint.darkened(0.06 * float(i % 2)), TRIM, 1.0, 0.2)
	LB.add_beam(st, Vector3(0.0, 3.7, 3.0), Vector3(0.0, 1.0, 3.0), 0.07, LB.STEEL)
	LB.add_frustum(st, Vector3(0.0, 0.1, 3.0), 0.34, 0.26, 0.9, 10, Color(0.24, 0.42, 0.30), TRIM)
	LB.add_beam(st, Vector3(0.0, 0.6, 3.0), Vector3(3.4, 0.6, 3.0), 0.16, IndustryLandmarks.PIPE)
	LB.add_frustum(st, Vector3(1.0, 0.7, 3.0), 0.24, 0.24, 0.1, 10, RED, TRIM)
	# Cranks with heavy counterweights, gearbox and motor
	OPS.add_box(st, Vector3(0.0, 1.35, -1.9), Vector3(0.7, 1.8, 1.0), LB.DARK.lightened(0.12), TRIM, 1.0, 0.2)
	for sx: float in [-0.62, 0.62]:
		LB.add_beam(st, Vector3(sx, 1.9, -1.9), Vector3(sx, 1.05, -2.9), 0.26, paint.darkened(0.2))
		_disc(st, Vector3(sx, 1.15, -2.75), 0.62, 0.24, LB.DARK)
		LB.add_beam(st, Vector3(sx * 1.05, 1.3, -2.55), Vector3(sx * 0.5, 4.15, -2.5), 0.12, LB.STEEL)
	OPS.add_box(st, Vector3(0.0, 0.8, -3.35), Vector3(0.9, 0.8, 0.6), Color(0.24, 0.42, 0.52), TRIM, 1.0, 0.2)
	# A tank for what comes up, and a fence
	LB.add_frustum(st, Vector3(2.75, 0.1, -1.9), 0.95, 0.95, 2.6, 14, Color(0.78, 0.78, 0.75), TRIM)
	LB.add_frustum(st, Vector3(2.75, 1.9, -1.9), 0.98, 0.98, 0.2, 14, RED, TRIM, false)
	LB.add_beam(st, Vector3(3.4, 0.6, 3.0), Vector3(2.9, 0.6, -1.0), 0.16, IndustryLandmarks.PIPE)
	for i: int in range(5):
		var z: float = lerpf(-3.7, 3.7, float(i) / 4.0)
		LB.add_beam(st, Vector3(-3.6, 0.1, z), Vector3(-3.6, 1.3, z), 0.10, LB.STEEL)
	for y: float in [0.6, 1.2]:
		LB.add_beam(st, Vector3(-3.6, y, -3.7), Vector3(-3.6, y, 3.7), 0.07, LB.STEEL)


static func _deep_drill(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.44, 0.37, 0.28), TRIM)
	var mast: Color = Color(0.86, 0.85, 0.82)
	var deck: Color = Color(0.74, 0.40, 0.10)
	var at: Vector3 = Vector3(-0.4, 0.0, -0.4)
	# Drill floor on legs, with a rail around it and stairs
	for sx: float in [-1.7, 1.7]:
		for sz: float in [-1.7, 1.7]:
			LB.add_beam(st, at + Vector3(sx, 0.1, sz), at + Vector3(sx, 1.7, sz), 0.3, deck)
			LB.add_beam(st, at + Vector3(sx * 1.08, 1.9, sz * 1.08), at + Vector3(sx * 1.08, 2.8, sz * 1.08), 0.10, deck)
	OPS.add_box(st, at + Vector3(0.0, 1.8, 0.0), Vector3(4.0, 0.24, 4.0), LB.DARK.lightened(0.15), TRIM, 1.0, 0.2)
	for side: float in [-1.84, 1.84]:
		LB.add_beam(st, at + Vector3(side, 2.75, -1.84), at + Vector3(side, 2.75, 1.84), 0.09, deck)
		LB.add_beam(st, at + Vector3(-1.84, 2.75, side), at + Vector3(1.84, 2.75, side), 0.09, deck)
	LB.add_beam(st, at + Vector3(1.0, 1.75, 1.9), at + Vector3(1.0, 0.1, 3.7), 0.42, LB.STEEL)
	# The mast: four legs with crossed braces, red bands, and the pulley block on top
	var foot: Vector3 = at + Vector3(0.0, 1.9, 0.0)
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	const PARTS: int = 5
	for i: int in range(4):
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		for part: int in range(PARTS):
			var r0: float = lerpf(1.35, 0.42, float(part) / float(PARTS))
			var r1: float = lerpf(1.35, 0.42, float(part + 1) / float(PARTS))
			var y0: float = float(part) * 2.1
			var colour: Color = RED if part % 2 == 1 else mast
			LB.add_beam(st, foot + Vector3(a.x * r0, y0, a.y * r0), foot + Vector3(a.x * r1, y0 + 2.1, a.y * r1), 0.19, colour)
			LB.add_beam(st, foot + Vector3(a.x * r1, y0 + 2.1, a.y * r1), foot + Vector3(b.x * r1, y0 + 2.1, b.y * r1), 0.10, colour)
			var from: Vector2 = a if part % 2 == 0 else b
			var to: Vector2 = b if part % 2 == 0 else a
			LB.add_beam(st, foot + Vector3(from.x * r0, y0, from.y * r0), foot + Vector3(to.x * r1, y0 + 2.1, to.y * r1), 0.08, colour)
	OPS.add_box(st, foot + Vector3(0.0, 10.7, 0.0), Vector3(1.3, 0.4, 1.3), deck, TRIM, 1.0, 0.2)
	OPS.add_box(st, foot + Vector3(0.0, 11.1, 0.0), Vector3(0.24, 0.4, 0.24), Color(1.0, 0.25, 0.18), SIGN, 1.0, 0.2)
	OPS.add_box(st, foot + Vector3(0.0, 5.4, 0.0), Vector3(0.5, 0.9, 0.5), Color(0.86, 0.66, 0.14), TRIM, 1.0, 0.2)
	LB.add_beam(st, foot + Vector3(0.0, -1.8, 0.0), foot + Vector3(0.0, 10.6, 0.0), 0.14, LB.DARK)
	# Pipes on a rack, the crew's cabin and mud tanks
	for i: int in range(6):
		LB.add_beam(st, Vector3(-3.4, 0.45 + float(i / 3) * 0.24, 2.4 + float(i % 3) * 0.28), Vector3(0.0, 0.45 + float(i / 3) * 0.24, 2.4 + float(i % 3) * 0.28), 0.2, Color(0.42, 0.30, 0.24))
	for x: float in [-3.0, -0.4]:
		OPS.add_box(st, Vector3(x, 0.22, 2.7), Vector3(0.2, 0.3, 1.2), LB.DARK, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(2.75, 1.05, 2.5), Vector3(1.9, 1.9, 1.7), Color(0.30, 0.46, 0.56), TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(2.75, 1.3, 3.37), Vector3(1.2, 0.7, 0.06), Color(0.72, 0.84, 0.88), TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(2.75, 2.05, 2.5), Vector3(2.1, 0.14, 1.9), LB.WHITE, TRIM, 1.0, 0.2)
	for i: int in range(2):
		LB.add_frustum(st, Vector3(2.9, 0.1, -2.7 + float(i) * 2.0), 0.8, 0.8, 1.9, 12, LB.STEEL.lightened(0.15), TRIM)


## A long hall with this outline, from `back` to `front`. The outline runs from the left foot over the top to the right foot.
static func _tunnel(st: SurfaceTool, at: Vector3, outline: Array[Vector2], back: float, front: float, side: Color, end: Color, mat_id: float) -> void:
	for i: int in range(outline.size() - 1):
		_panel(st, at, outline[i], outline[i + 1], back, front, side, mat_id)
	var uv2: Vector2 = Vector2(1.0, 0.2)
	var ec: Color = Color(end.r, end.g, end.b, mat_id)
	for i: int in range(1, outline.size() - 1):
		var a: Vector2 = outline[0]
		var b: Vector2 = outline[i]
		var c: Vector2 = outline[i + 1]
		OPS._tri(st, at + Vector3(a.x, a.y, front), at + Vector3(b.x, b.y, front), at + Vector3(c.x, c.y, front), ec, uv2, Vector3.BACK)
		OPS._tri(st, at + Vector3(a.x, a.y, back), at + Vector3(c.x, c.y, back), at + Vector3(b.x, b.y, back), ec, uv2, Vector3.FORWARD)


## One flat strip along the hall, seen from outside.
static func _panel(st: SurfaceTool, at: Vector3, a: Vector2, b: Vector2, back: float, front: float, col: Color, mat_id: float) -> void:
	var out: Vector3 = Vector3(a.y - b.y, b.x - a.x, 0.0).normalized()
	OPS._quad(st, at + Vector3(a.x, a.y, back), at + Vector3(b.x, b.y, back), at + Vector3(b.x, b.y, front), at + Vector3(a.x, a.y, front),
		Vector2(0.0, 0.0), Vector2(0.0, a.distance_to(b)), Vector2(front - back, a.distance_to(b)), Vector2(front - back, 0.0), Color(col.r, col.g, col.b, mat_id), Vector2(1.0, 0.2), out)


## A roof plate with some thickness.
static func _plate(st: SurfaceTool, at: Vector3, a: Vector2, b: Vector2, back: float, front: float, thick: float, col: Color) -> void:
	var down: Vector2 = Vector2(b.y - a.y, a.x - b.x).normalized() * thick
	_tunnel(st, at, [a + down, a, b, b + down, a + down] as Array[Vector2], back, front, col, col.darkened(0.2), TRIM)


## A spoked wheel that stands upright and turns towards the front.
static func _wheel(st: SurfaceTool, c: Vector3, r: float, thick: float, col: Color) -> void:
	var sides: int = 6 if OPS.rough else 12
	for i: int in range(sides):
		var a: float = float(i) / float(sides) * TAU
		var b: float = float(i + 1) / float(sides) * TAU
		LB.add_beam(st, c + Vector3(0.0, sin(a) * r, cos(a) * r), c + Vector3(0.0, sin(b) * r, cos(b) * r), thick, col)
		if i % 2 == 0:
			LB.add_beam(st, c, c + Vector3(0.0, sin(a) * r, cos(a) * r), thick * 0.5, col)


## A thick upright disc, seen from the side.
static func _disc(st: SurfaceTool, c: Vector3, r: float, thick: float, col: Color) -> void:
	var sides: int = 6 if OPS.rough else 12
	var dc: Color = Color(col.r, col.g, col.b, TRIM)
	var uv2: Vector2 = Vector2(1.0, 0.2)
	for i: int in range(sides):
		var a: float = float(i) / float(sides) * TAU
		var b: float = float(i + 1) / float(sides) * TAU
		var pa: Vector3 = Vector3(0.0, sin(a) * r, cos(a) * r)
		var pb: Vector3 = Vector3(0.0, sin(b) * r, cos(b) * r)
		var half: Vector3 = Vector3(thick * 0.5, 0.0, 0.0)
		OPS._tri(st, c + half, c + half + pa, c + half + pb, dc, uv2, Vector3.RIGHT)
		OPS._tri(st, c - half, c - half + pb, c - half + pa, dc, uv2, Vector3.LEFT)
		OPS._quad(st, c - half + pa, c - half + pb, c + half + pb, c + half + pa, Vector2.ZERO, Vector2.DOWN, Vector2.ONE, Vector2.RIGHT, dc, uv2, (pa + pb).normalized())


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
