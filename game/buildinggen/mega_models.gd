class_name MegaModels
extends RefCounted
## The three mega projects (V3-215, V3-123): the Sky Tether, the Mind Campus and the Glass Gardens. Each shows the stages that
## are finished, so the city watches it go up, with cranes and a fence until the last one. All shapes are original.
## +Z is the street front, units are meters.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")
const STONE: float = OPS.MAT_STONE
const TRIM: float = OPS.MAT_TRIM
const LAWN: float = OPS.MAT_LAWN
const GLASS: float = OPS.MAT_GLASS
const SIGN: float = OPS.MAT_SIGN
const BRICK: float = OPS.MAT_BRICK
const ROOF: float = OPS.MAT_ROOF
const WHITE: Color = Color(0.91, 0.93, 0.95)
const CONCRETE: Color = Color(0.64, 0.65, 0.66)
const STEEL: Color = Color(0.48, 0.52, 0.58)
const YELLOW: Color = Color(0.95, 0.72, 0.12)
const CYAN: Color = Color(0.35, 0.88, 1.0)
const AMBER: Color = Color(1.0, 0.72, 0.30)
const GLASS_TINT: Color = Color(0.35, 0.62, 0.85)
const WATER: Color = Color(0.24, 0.52, 0.66)


static func build(st: SurfaceTool, def_id: String, w: float, d: float, stage: int) -> bool:
	match def_id:
		"sky_tether":
			_sky_tether(st, w, d, stage)
		"mind_campus":
			_mind_campus(st, w, d, stage)
		"glass_gardens":
			_glass_gardens(st, w, d, stage)
		"skyspire_mega":
			_skyspire_mega(st, w, d, stage)
		_:
			return false
	return true


static func _box(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, mat: float = TRIM, top: float = -1.0) -> void:
	OPS.add_box(st, at, size, col, mat, 0.6, 0.3, top)


## A round glazed or solid dome, built of stacked rings.
static func _dome(st: SurfaceTool, base: Vector3, radius: float, height: float, col: Color, mat: float, sides: int = 16) -> void:
	var rings: int = 4
	for i: int in range(rings):
		var a0: float = float(i) / float(rings) * PI * 0.5
		var a1: float = float(i + 1) / float(rings) * PI * 0.5
		LB.add_frustum(st, base + Vector3(0.0, sin(a0) * height, 0.0), radius * cos(a0), radius * cos(a1), (sin(a1) - sin(a0)) * height, sides, col, mat, false)


## White ribs that run up and over a dome.
static func _ribs(st: SurfaceTool, base: Vector3, radius: float, height: float, count: int) -> void:
	for k: int in range(count):
		var turn: float = TAU * float(k) / float(count)
		var out: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
		var last: Vector3 = base + out * (radius + 0.2)
		for i: int in range(1, 5):
			var a: float = float(i) / 4.0 * PI * 0.5
			var next: Vector3 = base + out * (radius * cos(a) + 0.2) + Vector3(0.0, sin(a) * height + 0.2, 0.0)
			LB.add_beam(st, last, next, 0.45, WHITE)
			last = next


## A tower crane: a braced mast, a long jib with its counterweight, and a load on the cable.
static func _crane(st: SurfaceTool, foot: Vector3, h: float, reach: float) -> void:
	for sx: float in [-0.7, 0.7]:
		for sz: float in [-0.7, 0.7]:
			_box(st, foot + Vector3(sx, h * 0.5, sz), Vector3(0.25, h, 0.25), YELLOW)
	var bays: int = int(h / 3.0)
	for i: int in range(bays):
		var y: float = float(i) * h / float(bays)
		var side: float = 0.7 if i % 2 == 0 else -0.7
		LB.add_beam(st, foot + Vector3(-side, y, 0.7), foot + Vector3(side, y + h / float(bays), 0.7), 0.14, YELLOW)
		LB.add_beam(st, foot + Vector3(0.7, y, -side), foot + Vector3(0.7, y + h / float(bays), side), 0.14, YELLOW)
	var dir: float = 1.0 if reach > 0.0 else -1.0
	_box(st, foot + Vector3(reach * 0.5, h + 0.4, 0.0), Vector3(absf(reach), 0.7, 0.8), YELLOW)
	_box(st, foot + Vector3(-dir * absf(reach) * 0.16, h + 0.4, 0.0), Vector3(absf(reach) * 0.32, 0.7, 0.8), YELLOW)
	_box(st, foot + Vector3(-dir * absf(reach) * 0.28, h - 0.6, 0.0), Vector3(2.0, 1.6, 1.6), CONCRETE, STONE)
	_box(st, foot + Vector3(dir * 1.3, h - 0.5, 0.0), Vector3(1.4, 1.3, 1.3), WHITE)
	_box(st, foot + Vector3(0.0, h + 3.0, 0.0), Vector3(0.3, 5.0, 0.3), YELLOW)
	LB.add_beam(st, foot + Vector3(0.0, h + 5.4, 0.0), foot + Vector3(reach * 0.8, h + 0.8, 0.0), 0.12, STEEL)
	_box(st, foot + Vector3(reach * 0.7, h - 4.0, 0.0), Vector3(0.1, 8.0, 0.1), STEEL)
	_box(st, foot + Vector3(reach * 0.7, h - 8.6, 0.0), Vector3(3.0, 1.2, 1.4), Color(0.62, 0.28, 0.18))


## Fence, cranes, site cabins, stacked steel and spoil heaps round the edge of an unfinished project.
static func _building_site(st: SurfaceTool, w: float, d: float) -> void:
	for side: float in [-0.485, 0.485]:
		for i: int in range(8):
			var t: float = (float(i) - 3.5) / 8.0 * 0.97
			var col: Color = YELLOW if i % 2 == 0 else Color(0.30, 0.32, 0.36)
			_box(st, Vector3(t * w, 0.9, side * d), Vector3(w * 0.115, 1.6, 0.2), col)
			_box(st, Vector3(side * w, 0.9, t * d), Vector3(0.2, 1.6, d * 0.115), col)
	_crane(st, Vector3(-w * 0.42, 0.0, -d * 0.40), 30.0, w * 0.45)
	_crane(st, Vector3(w * 0.42, 0.0, d * 0.34), 22.0, -w * 0.36)
	for i: int in range(3):
		_box(st, Vector3(w * (0.18 + 0.1 * float(i)), 1.4, d * 0.44), Vector3(w * 0.085, 2.6, d * 0.05), Color(0.20, 0.44, 0.66) if i != 1 else WHITE)
		_box(st, Vector3(-w * 0.20, 0.5 + 0.55 * float(i), d * 0.43), Vector3(w * 0.22 - float(i), 0.4, d * 0.05), Color(0.62, 0.30, 0.20))
	for spot: Vector2 in [Vector2(-0.38, 0.38), Vector2(0.40, -0.38)]:
		LB.add_frustum(st, Vector3(spot.x * w, 0.0, spot.y * d), 3.4, 0.3, 2.4, 9, Color(0.55, 0.42, 0.28), STONE)


## The building site of the Skyspire Mega Tower and a plain stand-in tower for each stage (170, 250, 330, 445 m). The game draws
## Gemini's stage models from the first finished stage on; this is the site before that, and the fallback if a file is missing.
static func _skyspire_mega(st: SurfaceTool, w: float, d: float, stage: int) -> void:
	LB._slab(st, w, d, Color(0.56, 0.58, 0.61), STONE)
	if stage < 4:
		_building_site(st, w, d)
	LB.add_frustum(st, Vector3.ZERO, w * 0.42, w * 0.40, 2.0, 8, CONCRETE, STONE)
	if stage < 1:
		for k: int in range(4):
			var a: float = TAU * (float(k) + 0.5) / 4.0
			_box(st, Vector3(cos(a) * w * 0.22, 3.0, sin(a) * d * 0.22), Vector3(4.0, 2.0, 4.0), CONCRETE, STONE)
		_crane(st, Vector3(w * 0.3, 2.0, d * 0.3), 30.0, 16.0)
		return
	var heights: Array[float] = [170.0, 250.0, 330.0, 445.0]
	var top: float = heights[mini(stage, 4) - 1]
	LB.add_frustum(st, Vector3(0.0, 2.0, 0.0), w * 0.34, w * 0.22, top * 0.6, 4, WHITE, STONE)
	LB.add_frustum(st, Vector3(0.0, 2.0 + top * 0.6, 0.0), w * 0.22, w * 0.12, top * 0.4, 4, GLASS_TINT, GLASS)
	if stage < 4:
		_crane(st, Vector3(w * 0.1, top, d * 0.1), 14.0, 12.0)


## Stage 1 the anchor, 2 the tether, 3 the lift cars and their terminal, 4 the dock in space.
static func _sky_tether(st: SurfaceTool, w: float, d: float, stage: int) -> void:
	LB._slab(st, w, d, Color(0.56, 0.58, 0.61), STONE)
	if stage < 4:
		_building_site(st, w, d)
	LB.add_frustum(st, Vector3.ZERO, w * 0.36, w * 0.34, 2.0, 8, CONCRETE, STONE)
	if stage < 1:
		# The hole for the anchor, with its first footings.
		LB.add_frustum(st, Vector3(0.0, 2.0, 0.0), w * 0.22, w * 0.22, 0.2, 8, Color(0.36, 0.28, 0.20), STONE)
		for k: int in range(4):
			var a: float = TAU * (float(k) + 0.5) / 4.0
			_box(st, Vector3(cos(a) * w * 0.18, 3.2, sin(a) * d * 0.18), Vector3(3.0, 2.4, 3.0), CONCRETE, STONE)
		return
	LB.add_frustum(st, Vector3(0.0, 2.0, 0.0), w * 0.26, w * 0.22, 5.0, 8, WHITE, STONE)
	LB.add_frustum(st, Vector3(0.0, 7.0, 0.0), w * 0.20, w * 0.20, 0.8, 8, CYAN, SIGN)
	LB.add_frustum(st, Vector3(0.0, 7.8, 0.0), w * 0.16, w * 0.09, 10.0, 8, WHITE, STONE)
	# Four buttress legs curve in to the collar.
	for k: int in range(4):
		var a: float = TAU * (float(k) + 0.5) / 4.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var p0: Vector3 = out * w * 0.40 + Vector3(0.0, 1.5, 0.0)
		var p1: Vector3 = out * w * 0.22 + Vector3(0.0, 17.0, 0.0)
		var p2: Vector3 = out * w * 0.06 + Vector3(0.0, 34.0, 0.0)
		LB.add_beam(st, p0, p1, 2.4, WHITE)
		LB.add_beam(st, p1, p2, 1.8, WHITE)
		_box(st, p0, Vector3(4.0, 3.0, 4.0), CONCRETE, STONE)
	LB.add_frustum(st, Vector3(0.0, 17.8, 0.0), 4.4, 3.0, 17.0, 10, STEEL, TRIM)
	LB.add_frustum(st, Vector3(0.0, 33.0, 0.0), 4.6, 4.6, 2.4, 12, WHITE, STONE)
	if stage < 2:
		return
	LB.add_frustum(st, Vector3(0.0, 35.4, 0.0), 1.5, 0.8, 470.0, 6, Color(0.22, 0.24, 0.30), TRIM)
	for i: int in range(1, 8):
		var y: float = 35.0 + 62.0 * float(i)
		LB.add_frustum(st, Vector3(0.0, y, 0.0), 2.0, 2.0, 1.2, 8, CYAN, SIGN)
	if stage < 3:
		return
	for h: float in [74.0, 205.0, 355.0]:
		LB.add_frustum(st, Vector3(0.0, h - 5.0, 0.0), 1.4, 4.2, 2.6, 12, WHITE, STONE)
		LB.add_frustum(st, Vector3(0.0, h - 2.4, 0.0), 4.2, 4.2, 4.8, 12, AMBER, SIGN)
		LB.add_frustum(st, Vector3(0.0, h + 2.4, 0.0), 4.2, 1.4, 2.6, 12, WHITE, STONE)
	# Boarding terminal at the foot, facing the street.
	_box(st, Vector3(0.0, 4.4, d * 0.30), Vector3(w * 0.46, 4.8, d * 0.14), Color(0.40, 0.62, 0.74), GLASS, ROOF)
	_box(st, Vector3(0.0, 7.2, d * 0.31), Vector3(w * 0.52, 0.8, d * 0.18), WHITE, STONE)
	if stage < 4:
		return
	# The dock: a ring round the top of the tether, with spokes, sun panels and a hub.
	var top: Vector3 = Vector3(0.0, 505.0, 0.0)
	LB.add_frustum(st, top - Vector3(0.0, 9.0, 0.0), 4.0, 8.0, 9.0, 12, WHITE, STONE)
	LB.add_frustum(st, top, 8.0, 5.0, 10.0, 12, AMBER, SIGN)
	var last: Vector3 = top + Vector3(30.0, 3.0, 0.0)
	for i: int in range(1, 25):
		var a: float = TAU * float(i) / 24.0
		var next: Vector3 = top + Vector3(cos(a) * 30.0, 3.0, sin(a) * 30.0)
		LB.add_beam(st, last, next, 4.2, WHITE, SIGN if i % 3 == 0 else TRIM)
		last = next
	for k: int in range(4):
		var a: float = TAU * float(k) / 4.0
		var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
		LB.add_beam(st, top + Vector3(0.0, 3.0, 0.0), top + out * 30.0 + Vector3(0.0, 3.0, 0.0), 1.6, STEEL)
		_box(st, top + out * 45.0 + Vector3(0.0, 3.0, 0.0), Vector3(20.0 if k % 2 == 0 else 9.0, 0.4, 9.0 if k % 2 == 0 else 20.0), Color(0.12, 0.22, 0.52), GLASS)
	LB.add_frustum(st, top + Vector3(0.0, 10.0, 0.0), 0.6, 0.1, 22.0, 6, STEEL, TRIM)


## Stage 1 the library and halls, 2 the laboratories, 3 the great tower.
static func _mind_campus(st: SurfaceTool, w: float, d: float, stage: int) -> void:
	LB._slab(st, w, d, Color(0.40, 0.56, 0.30), LAWN)
	if stage < 3:
		_building_site(st, w, d)
	var brick: Color = Color(0.68, 0.36, 0.26)
	var stone: Color = Color(0.88, 0.84, 0.74)
	# The paths of the quad.
	_box(st, Vector3(0.0, 0.25, d * 0.12), Vector3(w * 0.07, 0.3, d * 0.70), stone, STONE)
	_box(st, Vector3(0.0, 0.26, d * 0.12), Vector3(w * 0.80, 0.3, d * 0.06), stone, STONE)
	if stage >= 1:
		var z: float = -d * 0.33
		_box(st, Vector3(0.0, 1.0, z), Vector3(w * 0.84, 1.4, d * 0.24), stone, STONE)
		for sx: float in [-1.0, 1.0]:
			_box(st, Vector3(sx * w * 0.29, 5.4, z), Vector3(w * 0.24, 7.6, d * 0.18), brick, BRICK, ROOF)
			OPS.add_gable_roof(st, Vector3(sx * w * 0.29, 9.2, z), w * 0.24, d * 0.18, 3.0, Color(0.24, 0.40, 0.42), brick, BRICK, 0.6, 0.5)
		_box(st, Vector3(0.0, 6.0, z - d * 0.01), Vector3(w * 0.30, 8.8, d * 0.18), stone, STONE, ROOF)
		for i: int in range(6):
			var x: float = (float(i) - 2.5) * w * 0.052
			LB.add_frustum(st, Vector3(x, 1.7, z + d * 0.105), 0.55, 0.45, 7.8, 8, WHITE, STONE)
		OPS.add_gable_roof(st, Vector3(0.0, 9.5, z + d * 0.075), w * 0.31, d * 0.08, 2.6, stone, stone, STONE, 0.6, 0.4)
		LB.add_frustum(st, Vector3(0.0, 10.4, z - d * 0.01), w * 0.10, w * 0.10, 3.0, 12, stone, STONE)
		_dome(st, Vector3(0.0, 13.4, z - d * 0.01), w * 0.11, 6.0, Color(0.30, 0.62, 0.56), TRIM)
	if stage >= 2:
		# Two curved glass laboratories hug the quad, and a radio dish listens from a roof.
		for sx: float in [-1.0, 1.0]:
			for i: int in range(5):
				var t: float = float(i) / 4.0
				var x: float = sx * w * (0.30 + 0.09 * sin(t * PI))
				var z: float = -d * 0.12 + d * 0.50 * t
				_box(st, Vector3(x, 4.4, z), Vector3(w * 0.14, 8.4, d * 0.12), Color(0.44, 0.66, 0.78), GLASS, ROOF)
				_box(st, Vector3(x, 8.9, z), Vector3(w * 0.155, 0.5, d * 0.135), WHITE, STONE)
		_box(st, Vector3(w * 0.33, 10.6, d * 0.14), Vector3(0.6, 3.2, 0.6), STEEL)
		LB.add_frustum(st, Vector3(w * 0.33, 12.0, d * 0.14), 0.8, 4.2, 1.8, 12, WHITE, STONE)
		_box(st, Vector3(w * 0.33, 14.6, d * 0.14), Vector3(0.2, 2.6, 0.2), STEEL)
	if stage >= 3:
		# The great tower stands in the middle of the quad, ringed by light, with an observatory on top.
		var z: float = d * 0.10
		LB.add_frustum(st, Vector3(0.0, 0.3, z), 6.4, 5.6, 4.0, 8, stone, STONE)
		var y: float = 4.3
		var r: float = 4.6
		for i: int in range(4):
			LB.add_frustum(st, Vector3(0.0, y, z), r, r - 0.3, 11.0, 8, Color(0.52, 0.72, 0.82), GLASS)
			LB.add_frustum(st, Vector3(0.0, y + 11.0, z), r + 0.5, r + 0.5, 0.9, 8, CYAN if i % 2 == 0 else WHITE, SIGN if i % 2 == 0 else STONE)
			y += 11.9
			r -= 0.55
		for k: int in range(4):
			var a: float = TAU * (float(k) + 0.5) / 4.0
			var out: Vector3 = Vector3(cos(a), 0.0, sin(a))
			LB.add_beam(st, Vector3(0.0, 0.3, z) + out * 7.2, Vector3(0.0, y, z) + out * (r + 0.4), 0.9, WHITE)
		LB.add_frustum(st, Vector3(0.0, y, z), r, r + 2.2, 2.0, 12, WHITE, STONE)
		_dome(st, Vector3(0.0, y + 2.0, z), r + 2.2, 5.6, AMBER, SIGN, 12)
		_box(st, Vector3(0.0, y + 11.0, z), Vector3(0.3, 7.0, 0.3), STEEL)
	for spot: Vector2 in [Vector2(-0.12, 0.34), Vector2(0.12, 0.34), Vector2(-0.12, -0.06), Vector2(0.12, -0.06), Vector2(-0.22, 0.20), Vector2(0.22, 0.20)]:
		if stage >= 1:
			LB._tree(st, Vector3(spot.x * w, 0.2, spot.y * d), 6.0)


## Stage 1 the frames and water, 2 the glass, 3 the planting.
static func _glass_gardens(st: SurfaceTool, w: float, d: float, stage: int) -> void:
	LB._slab(st, w, d, Color(0.38, 0.55, 0.28) if stage >= 3 else Color(0.62, 0.62, 0.58), LAWN if stage >= 3 else STONE)
	if stage < 3:
		_building_site(st, w, d)
	var domes: Array[Vector3] = [Vector3(0.0, -d * 0.12, w * 0.27), Vector3(-w * 0.27, d * 0.21, w * 0.16), Vector3(w * 0.27, d * 0.21, w * 0.16)]
	for q: Vector3 in domes:
		var at: Vector3 = Vector3(q.x, 0.0, q.y)
		LB.add_frustum(st, at, q.z + 0.8, q.z + 0.8, 1.6, 16, CONCRETE, STONE)
		if stage < 1:
			continue
		# Water first: a pool that waits under each frame.
		LB.add_frustum(st, at + Vector3(0.0, 1.6, 0.0), q.z * 0.9, q.z * 0.9, 0.2, 16, WATER, TRIM)
		var h: float = q.z * 1.15
		if stage >= 2:
			_dome(st, at + Vector3(0.0, 1.6, 0.0), q.z, h, Color(0.62, 0.86, 0.88), GLASS)
			LB.add_frustum(st, at + Vector3(0.0, 1.6 + h, 0.0), 1.4, 0.6, 1.6, 10, CYAN, SIGN)
		_ribs(st, at + Vector3(0.0, 1.6, 0.0), q.z, h, 12 if q.z > w * 0.2 else 8)
	if stage < 3:
		return
	# The planting: a canal to the gate, flower beds in rows of colour, and trees all round.
	_box(st, Vector3(0.0, 0.3, d * 0.33), Vector3(w * 0.09, 0.4, d * 0.30), WATER)
	LB.add_frustum(st, Vector3(0.0, 0.3, d * 0.40), 2.6, 2.6, 0.7, 12, WHITE, STONE)
	LB.add_frustum(st, Vector3(0.0, 1.0, d * 0.40), 0.5, 0.1, 4.2, 8, Color(0.82, 0.94, 1.0), SIGN)
	var blooms: Array[Color] = [Color(0.88, 0.24, 0.30), Color(0.96, 0.78, 0.18), Color(0.70, 0.38, 0.76), Color(0.95, 0.52, 0.20)]
	for sx: float in [-1.0, 1.0]:
		for i: int in range(4):
			_box(st, Vector3(sx * w * (0.09 + 0.035 * float(i)), 0.5, d * 0.34), Vector3(w * 0.025, 0.5, d * 0.20), blooms[i], LAWN)
		for i: int in range(5):
			LB._tree(st, Vector3(sx * w * 0.45, 0.2, d * (-0.40 + 0.2 * float(i))), 6.5)
		for i: int in range(3):
			LB._tree(st, Vector3(sx * w * (0.16 + 0.12 * float(i)), 0.2, -d * 0.45), 5.5)
