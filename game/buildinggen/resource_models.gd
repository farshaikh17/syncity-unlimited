class_name ResourceModels
extends RefCounted
## Meshes for the buildings that pull things out of the ground: coal mine, oil well, ore mine and farm estate.
## +Z is the street front, units are meters. Returns false for any other id so the builder can try the next file.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const IL := preload("res://game/buildinggen/industry_landmarks.gd")
const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")
const TRIM: float = OPS.MAT_TRIM
const STONE: float = OPS.MAT_STONE
const BRICK: float = OPS.MAT_BRICK
const ROOF: float = OPS.MAT_ROOF
const SIGN: float = OPS.MAT_SIGN
const LAWN: float = OPS.MAT_LAWN
const YARD: Color = Color(0.36, 0.34, 0.31)
const COAL: Color = Color(0.09, 0.09, 0.10)
const ORE: Color = Color(0.58, 0.34, 0.20)
const STEEL: Color = Color(0.46, 0.50, 0.54)
const RED: Color = Color(0.62, 0.17, 0.13)
const HAY: Color = Color(0.78, 0.66, 0.30)


static func build(st: SurfaceTool, def_id: String, w: float, d: float) -> bool:
	match def_id:
		"coal_mine":
			_coal_mine(st, w, d)
		"oil_well":
			_oil_well(st, w, d)
		"ore_mine":
			_ore_mine(st, w, d)
		"farm_estate":
			_farm_estate(st, w, d)
		"steel_mill":
			_steel_mill(st, w, d)
		"plastics_plant":
			_plastics_plant(st, w, d)
		"electronics_factory":
			_electronics_factory(st, w, d)
		"geothermal_plant":
			_geothermal_plant(st, w, d)
		"fuel_refinery":
			_fuel_refinery(st, w, d)
		_:
			return false
	return true


static func _yard(st: SurfaceTool, w: float, d: float, col: Color) -> void:
	OPS.add_box(st, Vector3(0.0, -0.45, 0.0), Vector3(w - 0.1, 1.1, d - 0.1), col, STONE, 1.0, 0.2)


static func _coal_mine(st: SurfaceTool, w: float, d: float) -> void:
	_yard(st, w, d, YARD)
	IL.shed(st, Vector3(w * 0.16, 0.0, d * 0.20), Vector3(w * 0.44, 6.6, d * 0.30), Color(0.55, 0.53, 0.50), Color(0.24, 0.25, 0.28))
	# Headframe: two leaning legs, a cross beam and the winding wheel on top
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			OPS.add_box(st, Vector3(-w * 0.22 + sx * 1.6, 7.0, -d * 0.16 + sz * 1.2), Vector3(0.4, 14.0, 0.4), STEEL, TRIM, 1.0, 0.3)
	for y: float in [3.5, 7.5, 11.0]:
		OPS.add_box(st, Vector3(-w * 0.22, y, -d * 0.16), Vector3(3.6, 0.25, 2.8), STEEL.darkened(0.2), TRIM, 1.0, 0.3)
	LB.add_frustum(st, Vector3(-w * 0.22, 13.2, -d * 0.16), 1.6, 1.6, 0.5, 14, Color(0.20, 0.20, 0.22), TRIM)
	OPS.add_box(st, Vector3(-w * 0.22, 14.4, -d * 0.16), Vector3(4.2, 0.4, 0.5), STEEL, TRIM, 1.0, 0.3)
	# Conveyor to the coal heap
	OPS.add_box(st, Vector3(w * 0.02, 3.6, d * 0.02), Vector3(0.7, 0.4, d * 0.52), Color(0.25, 0.26, 0.28), TRIM, 1.0, 0.3)
	LB.add_frustum(st, Vector3(w * 0.28, 0.05, -d * 0.24), 3.8, 0.4, 3.4, 12, COAL, STONE)
	LB.add_frustum(st, Vector3(-w * 0.30, 0.05, d * 0.28), 2.2, 0.3, 1.8, 10, COAL, STONE)


static func _oil_well(st: SurfaceTool, w: float, d: float) -> void:
	_yard(st, w, d, Color(0.30, 0.28, 0.25))
	# Pumpjack: base, walking beam, horse head and counterweight
	OPS.add_box(st, Vector3(-w * 0.12, 0.7, -d * 0.1), Vector3(5.0, 1.4, 2.4), Color(0.28, 0.30, 0.32), TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(-w * 0.12, 3.2, -d * 0.1), Vector3(0.5, 5.0, 0.5), STEEL, TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(-w * 0.12, 6.0, -d * 0.1), Vector3(7.2, 0.5, 0.6), RED, TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(-w * 0.12 - 3.8, 5.3, -d * 0.1), Vector3(1.0, 2.0, 0.7), RED.darkened(0.2), TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(-w * 0.12 + 3.6, 5.4, -d * 0.1), Vector3(1.4, 1.6, 0.9), Color(0.20, 0.21, 0.23), TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(-w * 0.12 - 3.8, 2.4, -d * 0.1), Vector3(0.18, 4.0, 0.18), Color(0.15, 0.15, 0.16), TRIM, 1.0, 0.3)
	# Two storage tanks and a pipe between them
	for i: int in range(2):
		IL.tank(st, Vector3(w * 0.28, 0.0, -d * 0.18 + float(i) * d * 0.34), 2.1, 4.4, Color(0.78, 0.78, 0.76))
	OPS.add_box(st, Vector3(w * 0.28, 0.5, d * 0.0), Vector3(0.3, 0.3, d * 0.34), Color(0.20, 0.46, 0.62), TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(-w * 0.18, 1.2, d * 0.30), Vector3(w * 0.20, 2.4, d * 0.16), Color(0.55, 0.56, 0.52), TRIM, 1.0, 0.3, ROOF)


static func _ore_mine(st: SurfaceTool, w: float, d: float) -> void:
	_yard(st, w, d, Color(0.40, 0.33, 0.26))
	IL.shed(st, Vector3(-w * 0.2, 0.0, -d * 0.12), Vector3(w * 0.36, 10.0, d * 0.30), Color(0.60, 0.58, 0.54), Color(0.62, 0.34, 0.20))
	# Inclined conveyor up from the pit to the crusher
	for i: int in range(6):
		var t: float = float(i) / 5.0
		OPS.add_box(st, Vector3(w * 0.05 + t * w * 0.18, 1.0 + t * 7.0, d * 0.16 - t * d * 0.16), Vector3(0.8, 0.4, 3.0), Color(0.22, 0.23, 0.25), TRIM, 1.0, 0.3)
	for sx: float in [0.12, 0.2]:
		OPS.add_box(st, Vector3(w * sx, 2.5, d * 0.1), Vector3(0.3, 5.0, 0.3), STEEL, TRIM, 1.0, 0.3)
	# Sorted heaps and a small cabin
	LB.add_frustum(st, Vector3(w * 0.26, 0.05, d * 0.26), 3.6, 0.4, 3.0, 12, ORE, STONE)
	LB.add_frustum(st, Vector3(w * 0.0, 0.05, d * 0.30), 2.6, 0.3, 2.2, 10, ORE.darkened(0.3), STONE)
	LB.add_frustum(st, Vector3(-w * 0.32, 0.05, d * 0.28), 2.4, 0.3, 2.0, 10, Color(0.46, 0.46, 0.48), STONE)
	OPS.add_box(st, Vector3(w * 0.3, 1.5, -d * 0.28), Vector3(3.2, 3.0, 2.6), Color(0.78, 0.70, 0.30), TRIM, 1.0, 0.3, ROOF)


static func _farm_estate(st: SurfaceTool, w: float, d: float) -> void:
	OPS.add_box(st, Vector3(0.0, -0.45, 0.0), Vector3(w - 0.1, 1.1, d - 0.1), Color(0.37, 0.50, 0.22), LAWN, 1.0, 0.2)
	# Field rows
	for i: int in range(5):
		OPS.add_box(st, Vector3(-w * 0.18, 0.15, d * 0.02 + (float(i) - 2.0) * d * 0.13), Vector3(w * 0.42, 0.3, d * 0.06), HAY.darkened(0.15 * float(i % 2)), LAWN, 1.0, 0.3)
	# Barn with gable roof, silo and a farmhouse
	OPS.add_box(st, Vector3(w * 0.28, 3.0, -d * 0.22), Vector3(w * 0.32, 6.0, d * 0.26), RED, BRICK, 1.0, 0.3)
	OPS.add_gable_roof(st, Vector3(w * 0.28, 6.0, -d * 0.22), w * 0.32, d * 0.26, 3.0, Color(0.30, 0.30, 0.32), RED.darkened(0.1), BRICK, 1.0, 0.3)
	LB.add_frustum(st, Vector3(w * 0.40, 0.0, d * 0.10), 1.7, 1.7, 9.0, 14, Color(0.72, 0.72, 0.70), STONE)
	LB.add_frustum(st, Vector3(w * 0.40, 9.0, d * 0.10), 1.7, 0.2, 1.4, 14, Color(0.55, 0.55, 0.55), TRIM)
	OPS.add_box(st, Vector3(w * 0.22, 2.0, d * 0.30), Vector3(w * 0.20, 4.0, d * 0.16), Color(0.90, 0.86, 0.76), BRICK, 1.0, 0.3)
	OPS.add_gable_roof(st, Vector3(w * 0.22, 4.0, d * 0.30), w * 0.20, d * 0.16, 2.0, Color(0.55, 0.28, 0.20), Color(0.90, 0.86, 0.76), BRICK, 1.0, 0.3)


## Steel mill: a long rolling hall, a blast furnace with a glowing band, two stacks and a slag heap.
static func _steel_mill(st: SurfaceTool, w: float, d: float) -> void:
	_yard(st, w, d, YARD)
	IL.shed(st, Vector3(w * 0.12, 0.0, d * 0.12), Vector3(w * 0.62, 8.0, d * 0.34), Color(0.55, 0.53, 0.50), Color(0.62, 0.30, 0.20))
	# Blast furnace
	LB.add_frustum(st, Vector3(-w * 0.26, 0.0, -d * 0.18), 3.2, 2.2, 15.0, 14, Color(0.62, 0.30, 0.20), BRICK)
	LB.add_frustum(st, Vector3(-w * 0.26, 6.5, -d * 0.18), 3.0, 3.0, 0.8, 14, Color(1.0, 0.55, 0.20), SIGN)
	LB.add_frustum(st, Vector3(-w * 0.26, 15.0, -d * 0.18), 2.2, 0.6, 2.6, 14, STEEL, TRIM)
	for sx: float in [-1.0, 1.0]:
		LB.add_frustum(st, Vector3(-w * 0.26 + sx * 5.0, 0.0, -d * 0.18), 1.1, 0.9, 20.0 + 3.0 * sx, 8, Color(0.58, 0.58, 0.60), TRIM)
	OPS.add_box(st, Vector3(-w * 0.26, 9.0, -d * 0.18 + 4.2), Vector3(0.6, 0.6, 7.0), Color(0.25, 0.26, 0.28), TRIM, 1.0, 0.3)
	LB.add_frustum(st, Vector3(w * 0.32, 0.05, -d * 0.28), 4.0, 0.5, 3.0, 12, Color(0.28, 0.26, 0.25), STONE)
	LB.add_frustum(st, Vector3(w * 0.1, 0.05, -d * 0.34), 2.4, 0.4, 1.8, 10, ORE, STONE)
	OPS.add_box(st, Vector3(w * 0.32, 1.5, d * 0.34), Vector3(3.2, 3.0, 2.6), Color(0.78, 0.70, 0.30), TRIM, 1.0, 0.3, ROOF)


## Plastics plant: round white tanks, a pipe rack, a flare stack and a small process hall.
static func _plastics_plant(st: SurfaceTool, w: float, d: float) -> void:
	_yard(st, w, d, Color(0.34, 0.35, 0.36))
	IL.shed(st, Vector3(w * 0.2, 0.0, d * 0.2), Vector3(w * 0.4, 6.0, d * 0.26), Color(0.88, 0.89, 0.90), Color(0.20, 0.46, 0.62))
	for i: int in range(3):
		var p: Vector3 = Vector3(-w * 0.28 + float(i % 2) * 5.5, 0.0, -d * 0.24 + float(i / 2) * 5.5)
		IL.tank(st, p, 2.2, 6.0 + float(i), Color(0.92, 0.93, 0.94))
	OPS.add_box(st, Vector3(0.0, 1.8, -d * 0.02), Vector3(w * 0.62, 0.3, 0.4), Color(0.20, 0.46, 0.62), TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(0.0, 3.2, -d * 0.02), Vector3(w * 0.62, 0.3, 0.4), Color(0.80, 0.55, 0.18), TRIM, 1.0, 0.3)
	for i: int in range(6):
		OPS.add_box(st, Vector3(-w * 0.29 + float(i) * w * 0.116, 1.7, -d * 0.02), Vector3(0.22, 3.4, 0.7), STEEL.darkened(0.2), TRIM, 1.0, 0.3)
	LB.add_frustum(st, Vector3(w * 0.38, 0.0, -d * 0.3), 0.5, 0.3, 18.0, 8, Color(0.55, 0.56, 0.58), TRIM)
	LB.add_frustum(st, Vector3(w * 0.38, 18.0, -d * 0.3), 0.5, 0.1, 1.4, 8, Color(1.0, 0.6, 0.2), SIGN)


## Electronics factory: a clean low hall with saw-tooth skylights, blue glass and rooftop cooling units.
static func _electronics_factory(st: SurfaceTool, w: float, d: float) -> void:
	_yard(st, w, d, Color(0.46, 0.47, 0.48))
	OPS.add_box(st, Vector3(0.0, 3.0, -d * 0.05), Vector3(w * 0.8, 6.0, d * 0.5), Color(0.92, 0.93, 0.94), STONE, 0.85, 0.3, ROOF)
	for i: int in range(5):
		OPS.add_gable_roof(st, Vector3(-w * 0.32 + 0.16 * w * float(i), 6.0, -d * 0.05), w * 0.16, d * 0.5, 1.3, Color(0.35, 0.50, 0.60), Color(0.92, 0.93, 0.94), STONE, 0.85, 0.3, 0.1)
	OPS.add_box(st, Vector3(0.0, 2.6, d * 0.21), Vector3(w * 0.8, 4.4, 0.2), Color(0.36, 0.52, 0.62), OPS.MAT_GLASS, 0.85, 0.3)
	OPS.add_box(st, Vector3(w * 0.1, 0.5, d * 0.34), Vector3(w * 0.5, 1.0, d * 0.14), Color(0.65, 0.66, 0.68), STONE, 1.0, 0.3, ROOF)
	for i: int in range(3):
		LB.add_frustum(st, Vector3(-w * 0.28 + float(i) * 3.4, 6.2, -d * 0.28), 1.2, 1.2, 1.2, 10, Color(0.70, 0.72, 0.74), TRIM)
	LB.add_frustum(st, Vector3(w * 0.36, 0.0, -d * 0.32), 1.6, 1.6, 8.0, 12, Color(0.90, 0.91, 0.92), STONE)


## Geothermal plant: a small generator hall with cooling towers and pipes. Clean steady power.
static func _geothermal_plant(st: SurfaceTool, w: float, d: float) -> void:
	_yard(st, w, d, Color(0.34, 0.35, 0.36))
	OPS.add_box(st, Vector3(w * 0.1, 0.0, d * 0.1), Vector3(w * 0.6, 5.0, d * 0.3), Color(0.88, 0.89, 0.90), STONE, 0.85, 0.3, ROOF)
	OPS.add_box(st, Vector3(0.0, 5.0, -d * 0.05), Vector3(w * 0.5, 4.0, d * 0.6), Color(0.92, 0.93, 0.94), STONE, 0.85, 0.3, ROOF)
	for i: int in range(3):
		var p: Vector3 = Vector3(-w * 0.25 + float(i) * w * 0.25, 0.0, -d * 0.2)
		LB.add_frustum(st, p, 1.2, 0.8, 7.0, 8, Color(0.70, 0.72, 0.74), TRIM)
		LB.add_frustum(st, Vector3(p.x, 7.0, p.z), 0.6, 0.3, 4.0, 8, Color(0.55, 0.56, 0.58), TRIM)
	OPS.add_box(st, Vector3(w * 0.05, 2.0, d * 0.15), Vector3(w * 0.4, 0.3, 0.4), Color(0.20, 0.46, 0.62), TRIM, 1.0, 0.3)


## Fuel Refinery: a pipe rack, round tanks and a tall cracking tower turning oil into fuel. Polluting.
static func _fuel_refinery(st: SurfaceTool, w: float, d: float) -> void:
	_yard(st, w, d, Color(0.32, 0.33, 0.34))
	IL.shed(st, Vector3(w * 0.14, 0.0, d * 0.10), Vector3(w * 0.5, 5.5, d * 0.36), Color(0.86, 0.87, 0.88), Color(0.20, 0.46, 0.62))
	for i: int in range(3):
		var p: Vector3 = Vector3(-w * 0.30 + float(i % 2) * 5.6, 0.0, -d * 0.26 + float(i / 2) * 5.6)
		IL.tank(st, p, 2.0, 5.0 + float(i), Color(0.90, 0.91, 0.92))
	LB.add_frustum(st, Vector3(0.0, 1.0, -d * 0.02), 1.6, 1.0, 13.0, 10, Color(0.58, 0.58, 0.60), TRIM)
	LB.add_frustum(st, Vector3(0.0, 13.0, -d * 0.02), 1.0, 0.4, 2.6, 8, Color(1.0, 0.55, 0.18), SIGN)
	OPS.add_box(st, Vector3(-w * 0.32 + 0.5, 1.7, -d * 0.02), Vector3(w * 0.62, 0.3, 0.4), Color(0.20, 0.46, 0.62), TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(-w * 0.32 + 0.5, 3.2, -d * 0.02), Vector3(w * 0.62, 0.3, 0.4), Color(0.80, 0.55, 0.18), TRIM, 1.0, 0.3)
	for i: int in range(6):
		OPS.add_box(st, Vector3(-w * 0.32 + 0.6 + float(i) * w * 0.105, 1.6, -d * 0.02), Vector3(0.2, 3.2, 0.6), STEEL.darkened(0.2), TRIM, 1.0, 0.3)
