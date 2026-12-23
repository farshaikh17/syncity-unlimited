class_name WonderLandmarks
extends RefCounted
## Special buildings that give a city a famous skyline, each with a real job to do: the Crown Tower (a stepped art-deco
## skyscraper full of offices, so thousands of jobs) and the Sun Pyramid (a smooth-sided pyramid that draws tourists).
## All shapes are original and cheap to draw: boxes and a few sloped courses. +Z is the street front.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")
const CV := preload("res://game/buildinggen/civic_landmarks.gd")
const STONE: float = OPS.MAT_STONE
const TRIM: float = OPS.MAT_TRIM
const SIGN: float = OPS.MAT_SIGN
const GLASS: float = OPS.MAT_GLASS
const WALL: float = OPS.MAT_WALL
const LAWN: float = OPS.MAT_LAWN
const LIMESTONE: Color = Color(0.80, 0.76, 0.67)
const SAND: Color = Color(0.86, 0.74, 0.50)
const GOLD: Color = Color(1.0, 0.80, 0.30)
const DARK: Color = Color(0.12, 0.11, 0.12)
## Number of sloped courses on the pyramid; each is a little lighter or darker than its neighbour.
const COURSES: int = 12


static func build(st: SurfaceTool, def_id: String, w: float, d: float) -> bool:
	match def_id:
		"crown_tower":
			_crown_tower(st, w, d)
		"sun_pyramid":
			_sun_pyramid(st, w, d)
		"iron_spire":
			_iron_spire(st, w, d)
		"marble_dome":
			_marble_dome(st, w, d)
		"great_arena":
			_great_arena(st, w, d)
		"great_lighthouse":
			_great_lighthouse(st, w, d)
		"hanging_gardens":
			_hanging_gardens(st, w, d)
		"grand_pagoda":
			_grand_pagoda(st, w, d)
		"column_temple":
			_column_temple(st, w, d)
		"victory_arch":
			_victory_arch(st, w, d)
		_:
			return false
	return true


## Height of the Crown Tower with its mast, in metres, for the tests and for camera framing.
static func crown_height() -> float:
	return 150.0


static func pyramid_height() -> float:
	return 30.0


# ---------------------------------------------------------------- Crown Tower

static func _crown_tower(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.62, 0.62, 0.60), STONE)
	# Lawn corners and a paved forecourt
	for sx: float in [-1.0, 1.0]:
		OPS.add_box(st, Vector3(sx * w * 0.40, 0.08, d * 0.40), Vector3(w * 0.18, 0.16, d * 0.18), Color(0.30, 0.52, 0.28), LAWN, 1.0, 0.2)
		LB._tree(st, Vector3(sx * w * 0.40, 0.1, d * 0.40), 5.0)
	var stone: Color = LIMESTONE
	# Podium: wide shoulders with a pale roof terrace
	OPS.add_box(st, Vector3(0.0, 7.0, -d * 0.02), Vector3(w * 0.88, 14.0, d * 0.78), stone.darkened(0.04), WALL, 0.85, 0.31, STONE)
	OPS.add_box(st, Vector3(0.0, 14.3, -d * 0.02), Vector3(w * 0.92, 0.7, d * 0.82), stone.lightened(0.10), TRIM, 1.0, 0.2)
	# Main shaft in three setbacks, each narrower than the last
	var tiers: Array[Vector4] = [
		Vector4(0.64, 0.56, 14.7, 74.0),  # x share, z share, from y, to y
		Vector4(0.50, 0.42, 74.0, 102.0),
		Vector4(0.36, 0.30, 102.0, 118.0),
	]
	for i: int in range(tiers.size()):
		var t: Vector4 = tiers[i]
		var h: float = t.w - t.z
		var col: Color = stone.lightened(0.03 * float(i))
		OPS.add_box(st, Vector3(0.0, t.z + h * 0.5, -d * 0.02), Vector3(w * t.x, h, d * t.y), col, WALL, 0.85, 0.37 + 0.1 * float(i), STONE)
		# Pale cornice at the top of each setback
		OPS.add_box(st, Vector3(0.0, t.w + 0.35, -d * 0.02), Vector3(w * t.x + 0.8, 0.7, d * t.y + 0.8), stone.lightened(0.12), TRIM, 1.0, 0.2)
		# Vertical piers on the four corners climb a little above the roof
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				OPS.add_box(st, Vector3(sx * w * t.x * 0.5, t.z + h * 0.5 + 0.8, -d * 0.02 + sz * d * t.y * 0.5), Vector3(0.9, h + 1.6, 0.9), stone.lightened(0.16), TRIM, 1.0, 0.2)
	# Dark glass belts that catch the evening light
	for y: float in [44.0, 88.0, 110.0]:
		var half_x: float = w * (0.64 if y < 74.0 else (0.50 if y < 102.0 else 0.36))
		var half_z: float = d * (0.56 if y < 74.0 else (0.42 if y < 102.0 else 0.30))
		OPS.add_box(st, Vector3(0.0, y, -d * 0.02), Vector3(half_x + 0.15, 1.6, half_z + 0.15), Color(0.20, 0.30, 0.38), GLASS, 0.85, 0.3)
	# Crown: a lit lantern with a golden cap and a tall mast
	LB.add_frustum(st, Vector3(0.0, 118.0, -d * 0.02), w * 0.13, w * 0.11, 9.0, 12, Color(0.96, 0.88, 0.60), SIGN, true)
	LB.add_frustum(st, Vector3(0.0, 127.0, -d * 0.02), w * 0.12, w * 0.04, 6.0, 12, GOLD, TRIM, true)
	LB.add_frustum(st, Vector3(0.0, 133.0, -d * 0.02), 0.9, 0.12, 17.0, 6, LB.STEEL, TRIM, false)
	OPS.add_box(st, Vector3(0.0, 150.2, -d * 0.02), Vector3(0.6, 0.6, 0.6), Color(1.0, 0.22, 0.16), SIGN, 1.0, 0.2)
	# Entrance: steps, a tall dark door and a canopy
	CV.steps(st, Vector3(0.0, 0.0, d * 0.40), w * 0.34, 5, stone.darkened(0.08))
	OPS.add_box(st, Vector3(0.0, 4.0, d * 0.37 - 0.15), Vector3(w * 0.22, 8.0, 0.4), DARK, GLASS, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 8.6, d * 0.40), Vector3(w * 0.30, 0.6, 3.0), stone.lightened(0.14), TRIM, 1.0, 0.2)
	for sx: float in [-1.0, 1.0]:
		LB._flagpole(st, Vector3(sx * w * 0.30, 0.0, d * 0.44), Color(0.85, 0.85, 0.85))


# ---------------------------------------------------------------- Iron Spire

## A riveted lattice tower: four curved legs, X braces, two viewing decks and a lit tip.
static func _iron_spire(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.58, 0.58, 0.56), STONE)
	var iron: Color = Color(0.30, 0.27, 0.25)
	var sections: Array[float] = [0.0, 18.0, 38.0, 58.0, 74.0, 88.0, 100.0]
	var half0: float = w * 0.42
	# Half width of the tower at a height: a curve that narrows quickly at first, then slowly
	var half_at: Callable = func(y: float) -> float: return maxf(0.9, half0 * pow(1.0 - y / 112.0, 1.7))
	for i: int in range(sections.size() - 1):
		var y0: float = sections[i]
		var y1: float = sections[i + 1]
		var h0: float = half_at.call(y0)
		var h1: float = half_at.call(y1)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				LB.add_beam(st, Vector3(sx * h0, y0, sz * h0), Vector3(sx * h1, y1, sz * h1), 1.1 if i < 3 else 0.8, iron)
		# Floor ring and X braces on each of the four faces
		for k: int in range(4):
			var basis: Basis = Basis(Vector3.UP, float(k) * PI * 0.5)
			var a0: Vector3 = basis * Vector3(-h0, y0, h0)
			var b0: Vector3 = basis * Vector3(h0, y0, h0)
			var a1: Vector3 = basis * Vector3(-h1, y1, h1)
			var b1: Vector3 = basis * Vector3(h1, y1, h1)
			LB.add_beam(st, a0, b0, 0.5, iron)
			LB.add_beam(st, a0, b1, 0.35, iron)
			LB.add_beam(st, b0, a1, 0.35, iron)
	# A great arch between the legs at the foot
	var arch_steps: int = 6
	for k: int in range(4):
		var basis2: Basis = Basis(Vector3.UP, float(k) * PI * 0.5)
		for j: int in range(arch_steps):
			var t0: float = float(j) / float(arch_steps)
			var t1: float = float(j + 1) / float(arch_steps)
			var p0: Vector3 = basis2 * Vector3(lerpf(-half0 * 0.78, half0 * 0.78, t0), 14.0 * sin(t0 * PI), half0 * 0.96)
			var p1: Vector3 = basis2 * Vector3(lerpf(-half0 * 0.78, half0 * 0.78, t1), 14.0 * sin(t1 * PI), half0 * 0.96)
			LB.add_beam(st, p0 + Vector3(0.0, 2.0, 0.0), p1 + Vector3(0.0, 2.0, 0.0), 0.7, iron)
	# Viewing decks
	for deck: Vector2 in [Vector2(38.0, 1.0), Vector2(74.0, 0.8)]:
		var hh: float = half_at.call(deck.x) + 1.4
		OPS.add_box(st, Vector3(0.0, deck.x + 0.4, 0.0), Vector3(hh * 2.0, 0.8, hh * 2.0), Color(0.62, 0.20, 0.16), TRIM, 1.0, 0.2)
		OPS.add_box(st, Vector3(0.0, deck.x + 1.6, 0.0), Vector3(hh * 2.0 - 0.4, 1.6, hh * 2.0 - 0.4), Color(0.50, 0.62, 0.68), GLASS, 0.5, 0.3, TRIM)
	LB.add_frustum(st, Vector3(0.0, 100.0, 0.0), 1.6, 0.7, 6.0, 8, iron.lightened(0.1), TRIM, true)
	LB.add_beam(st, Vector3(0.0, 106.0, 0.0), Vector3(0.0, 126.0, 0.0), 0.35, iron)
	OPS.add_box(st, Vector3(0.0, 126.4, 0.0), Vector3(0.6, 0.6, 0.6), Color(1.0, 0.30, 0.18), SIGN, 1.0, 0.2)
	for sx: float in [-1.0, 1.0]:
		LB._tree(st, Vector3(sx * w * 0.46, 0.1, d * 0.46), 5.0)


# ---------------------------------------------------------------- Marble Dome

## A white domed hall on a stepped terrace with four slim towers and a long reflecting pool in front.
static func _marble_dome(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.74, 0.72, 0.66), STONE)
	var marble: Color = Color(0.94, 0.93, 0.90)
	OPS.add_box(st, Vector3(0.0, 1.0, -d * 0.10), Vector3(w * 0.62, 2.0, d * 0.62), marble.darkened(0.04), STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 1.8, -d * 0.10), Vector3(w * 0.58, 0.6, d * 0.58), marble, TRIM, 1.0, 0.2)
	# Square hall with a tall arched front
	var hall_y: float = 2.1
	OPS.add_box(st, Vector3(0.0, hall_y + 6.5, -d * 0.10), Vector3(w * 0.44, 13.0, d * 0.44), marble, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, hall_y + 5.0, d * 0.125), Vector3(w * 0.14, 9.0, 0.5), Color(0.18, 0.22, 0.30), GLASS, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, hall_y + 9.6, d * 0.125), Vector3(w * 0.18, 0.7, 0.8), marble.darkened(0.06), TRIM, 1.0, 0.2)
	# The dome: a stack of rings on a drum, with a gold finial
	var cy: float = hall_y + 13.0
	var dr: float = w * 0.21
	LB.add_frustum(st, Vector3(0.0, cy, -d * 0.10), dr * 1.02, dr * 0.96, 3.0, 24, marble.darkened(0.03), TRIM, false)
	cy += 3.0
	var rings: int = 7
	for i: int in range(rings):
		var a0: float = float(i) / float(rings) * PI * 0.5
		var a1: float = float(i + 1) / float(rings) * PI * 0.5
		LB.add_frustum(st, Vector3(0.0, cy + dr * 0.95 * sin(a0), -d * 0.10), dr * cos(a0), maxf(0.05, dr * cos(a1)), dr * 0.95 * (sin(a1) - sin(a0)), 24, marble.lightened(0.02 * float(i % 2)), TRIM, i == rings - 1)
	LB.add_frustum(st, Vector3(0.0, cy + dr * 0.95, -d * 0.10), 0.5, 0.08, 5.0, 8, GOLD, SIGN, true)
	# Four slim towers at the terrace corners, each with a small cap
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p: Vector3 = Vector3(sx * w * 0.38, 0.0, -d * 0.10 + sz * d * 0.34)
			LB.add_frustum(st, p + Vector3(0.0, 2.0, 0.0), 1.5, 1.2, 22.0, 12, marble, TRIM, false)
			LB.add_frustum(st, p + Vector3(0.0, 24.0, 0.0), 1.9, 1.7, 0.8, 12, marble.darkened(0.06), TRIM, true)
			LB.add_frustum(st, p + Vector3(0.0, 24.8, 0.0), 1.4, 0.15, 3.2, 12, marble.lightened(0.02), TRIM, true)
	# Steps and a reflecting pool along the avenue
	CV.steps(st, Vector3(0.0, 0.0, d * 0.22), w * 0.30, 6, marble.darkened(0.08))
	OPS.add_box(st, Vector3(0.0, 0.12, d * 0.38), Vector3(w * 0.16, 0.24, d * 0.22), Color(0.36, 0.60, 0.72), GLASS, 1.0, 0.2)
	for sx: float in [-1.0, 1.0]:
		CV.tree_row(st, Vector3(sx * w * 0.20, 0.05, d * 0.28), Vector3(sx * w * 0.20, 0.05, d * 0.46), 3, 4.4)


# ---------------------------------------------------------------- Sun Pyramid

static func _sun_pyramid(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.78, 0.68, 0.48), STONE)
	var base_half: float = minf(w, d) * 0.36
	_pyramid(st, Vector3(0.0, 0.0, -d * 0.04), base_half, pyramid_height(), SAND)
	# Open doorway in the front face, with a stair going up to it
	var door_y: float = 3.0
	var door_z: float = -d * 0.04 + base_half * (1.0 - door_y / pyramid_height())
	OPS.add_box(st, Vector3(0.0, door_y + 1.0, door_z + 0.1), Vector3(3.4, 4.4, 1.2), DARK, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, door_y + 3.4, door_z + 0.3), Vector3(4.6, 0.7, 1.6), SAND.lightened(0.18), TRIM, 1.0, 0.2)
	CV.steps(st, Vector3(0.0, 0.0, d * 0.34), w * 0.20, 6, SAND.darkened(0.06))
	# Two small companion pyramids and two obelisks flank the entrance avenue
	for sx: float in [-1.0, 1.0]:
		_pyramid(st, Vector3(sx * w * 0.38, 0.0, d * 0.30), 3.6, 6.2, SAND.darkened(0.04))
		OPS.add_box(st, Vector3(sx * w * 0.16, 3.2, d * 0.40), Vector3(1.4, 6.4, 1.4), SAND.lightened(0.10), TRIM, 1.0, 0.2)
		OPS.add_box(st, Vector3(sx * w * 0.16, 7.4, d * 0.40), Vector3(0.9, 2.0, 0.9), SAND.lightened(0.16), TRIM, 1.0, 0.2)
		OPS.add_box(st, Vector3(sx * w * 0.16, 8.7, d * 0.40), Vector3(0.45, 0.6, 0.45), GOLD, SIGN, 1.0, 0.2)
		LB._tree(st, Vector3(sx * w * 0.44, 0.1, d * 0.44), 5.5, Color(0.36, 0.52, 0.22))
		LB._tree(st, Vector3(sx * w * 0.44, 0.1, -d * 0.40), 5.0, Color(0.36, 0.52, 0.22))


## A smooth four-sided pyramid built from shaded courses, with a golden capstone that glows at night.
static func _pyramid(st: SurfaceTool, base: Vector3, half: float, height: float, col: Color) -> void:
	var cap_share: float = 0.10
	var body_h: float = height * (1.0 - cap_share)
	for i: int in range(COURSES):
		var t0: float = float(i) / float(COURSES)
		var t1: float = float(i + 1) / float(COURSES)
		var tone: Color = col.lightened(0.05) if i % 2 == 0 else col.darkened(0.05)
		var h0: float = half * (1.0 - t0 * (1.0 - cap_share))
		var h1: float = half * (1.0 - t1 * (1.0 - cap_share))
		_square_frustum(st, base + Vector3(0.0, body_h * t0, 0.0), h0, h1, body_h / float(COURSES), tone, TRIM)
	var cap_half: float = half * cap_share
	_square_frustum(st, base + Vector3(0.0, body_h, 0.0), cap_half, 0.04, height * cap_share, GOLD, SIGN)


## Four sloped faces between two squares, wound clockwise as seen from outside. The top is open (the next course covers it).
static func _square_frustum(st: SurfaceTool, base: Vector3, half_bottom: float, half_top: float, height: float, col: Color, mat_id: float) -> void:
	var c: Color = Color(col.r, col.g, col.b, mat_id)
	var uv2: Vector2 = Vector2(1.0, 0.2)
	for k: int in range(4):
		var basis: Basis = Basis(Vector3.UP, float(k) * PI * 0.5)
		var bl: Vector3 = base + basis * Vector3(-half_bottom, 0.0, half_bottom)
		var tl: Vector3 = base + basis * Vector3(-half_top, height, half_top)
		var tr: Vector3 = base + basis * Vector3(half_top, height, half_top)
		var br: Vector3 = base + basis * Vector3(half_bottom, 0.0, half_bottom)
		var n: Vector3 = (basis * Vector3(0.0, half_bottom - half_top, height)).normalized()
		var shade: Color = c.darkened(0.06 * float(k % 2))
		OPS._quad(st, bl, tl, tr, br, Vector2(0.0, base.y), Vector2(0.0, base.y + height), Vector2(half_top * 2.0, base.y + height), Vector2(half_bottom * 2.0, base.y), shade, uv2, n)
	# A flat lid, only needed on the capstone where the top is exposed
	if half_top < 0.1:
		return
	var lid: Color = c.lightened(0.04)
	OPS._quad(st, base + Vector3(-half_top, height, -half_top), base + Vector3(half_top, height, -half_top), base + Vector3(half_top, height, half_top), base + Vector3(-half_top, height, half_top),
		Vector2(0.0, 0.0), Vector2(half_top * 2.0, 0.0), Vector2(half_top * 2.0, half_top * 2.0), Vector2(0.0, half_top * 2.0), lid, uv2, Vector3.UP)


# ---------------------------------------------------------------- Stand-ins for the older wonders of the world

static func _great_arena(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, SAND.darkened(0.12), STONE)
	var rx: float = w * 0.44
	var rz: float = d * 0.38
	for i: int in range(28):
		var a: float = float(i) * TAU / 28.0
		var at: Vector3 = Vector3(cos(a) * rx, 0.0, sin(a) * rz)
		# Part of the outer wall has fallen, as on every old arena.
		var high: float = 22.0 if i < 20 else 12.0
		OPS.add_box(st, at + Vector3(0.0, high * 0.5, 0.0), Vector3(2.6, high, 2.6), LIMESTONE, STONE, 1.0, 0.2)
		for y: float in [7.0, 14.0, 21.0]:
			if y < high:
				OPS.add_box(st, at + Vector3(0.0, y, 0.0), Vector3(4.6, 1.4, 4.6), LIMESTONE.lightened(0.08), TRIM, 1.0, 0.2)
	for step: int in range(3):
		var k: float = 0.86 - 0.16 * float(step)
		for i: int in range(20):
			var a2: float = float(i) * TAU / 20.0
			OPS.add_box(st, Vector3(cos(a2) * rx * k, 6.0 - 2.0 * float(step), sin(a2) * rz * k), Vector3(5.0, 12.0 - 4.0 * float(step), 5.0), LIMESTONE.darkened(0.1 + 0.04 * float(step)), STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 0.4, 0.0), Vector3(w * 0.34, 0.5, d * 0.28), SAND, STONE, 1.0, 0.2)


static func _great_lighthouse(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LIMESTONE.darkened(0.2), STONE)
	OPS.add_box(st, Vector3(0.0, 6.0, 0.0), Vector3(w * 0.9, 12.0, d * 0.9), LIMESTONE.darkened(0.06), WALL, 0.85, 0.2, STONE)
	OPS.add_box(st, Vector3(0.0, 40.0, 0.0), Vector3(w * 0.48, 56.0, d * 0.48), LIMESTONE, WALL, 0.85, 0.3, STONE)
	OPS.add_box(st, Vector3(0.0, 69.0, 0.0), Vector3(w * 0.56, 2.0, d * 0.56), LIMESTONE.lightened(0.1), TRIM, 1.0, 0.2)
	LB.add_frustum(st, Vector3(0.0, 70.0, 0.0), w * 0.19, w * 0.17, 26.0, 8, LIMESTONE, WALL, true)
	LB.add_frustum(st, Vector3(0.0, 96.0, 0.0), w * 0.11, w * 0.11, 9.0, 12, GOLD, SIGN, false)
	LB.add_frustum(st, Vector3(0.0, 105.0, 0.0), w * 0.15, 0.0, 7.0, 12, LIMESTONE.darkened(0.15), STONE, true)


static func _hanging_gardens(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, SAND.darkened(0.1), STONE)
	var y: float = 0.0
	for i: int in range(5):
		var k: float = 0.92 - 0.15 * float(i)
		OPS.add_box(st, Vector3(0.0, y + 3.5, 0.0), Vector3(w * k, 7.0, d * k), SAND, WALL, 0.85, 0.2, LAWN)
		y += 7.0
		for j: int in range(3):
			var x: float = (float(j) / 2.0 - 0.5) * w * (k - 0.08)
			for sz: float in [-1.0, 1.0]:
				LB._tree(st, Vector3(x, y, sz * d * (k * 0.5 - 0.04)), 4.0)
		OPS.add_box(st, Vector3(0.0, y - 3.5, d * k * 0.5 + 0.1), Vector3(w * 0.07, 7.0, 0.3), Color(0.45, 0.75, 0.95), GLASS, 1.0, 0.2)
	LB._tree(st, Vector3(0.0, y, 0.0), 8.0)


static func _grand_pagoda(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.66, 0.64, 0.58), STONE)
	var y: float = 0.0
	for i: int in range(7):
		var half: float = minf(w, d) * (0.30 - 0.025 * float(i))
		LB.add_frustum(st, Vector3(0.0, y, 0.0), half, half, 6.0, 8, Color(0.70, 0.22, 0.18), WALL, false)
		LB.add_frustum(st, Vector3(0.0, y + 6.0, 0.0), half * 1.55, half * 0.8, 2.6, 8, Color(0.20, 0.34, 0.32), STONE, true)
		y += 8.2
	LB.add_frustum(st, Vector3(0.0, y, 0.0), 1.2, 0.0, 12.0, 8, GOLD, SIGN, true)


static func _column_temple(st: SurfaceTool, w: float, d: float) -> void:
	var marble: Color = Color(0.93, 0.91, 0.86)
	LB._slab(st, w, d, Color(0.55, 0.56, 0.48), LAWN)
	for i: int in range(3):
		OPS.add_box(st, Vector3(0.0, 1.0 + 2.0 * float(i), 0.0), Vector3(w * (0.92 - 0.05 * float(i)), 2.0, d * (0.82 - 0.05 * float(i))), marble.darkened(0.14 - 0.05 * float(i)), STONE, 1.0, 0.2)
	for i: int in range(8):
		var x: float = (float(i) / 7.0 - 0.5) * w * 0.72
		for sz: float in [-1.0, 1.0]:
			LB.add_frustum(st, Vector3(x, 6.0, sz * d * 0.31), 1.2, 1.0, 14.0, 8, marble, STONE, false)
	for i: int in range(1, 5):
		var z: float = (float(i) / 5.0 - 0.5) * d * 0.62
		for sx: float in [-1.0, 1.0]:
			LB.add_frustum(st, Vector3(sx * w * 0.36, 6.0, z), 1.2, 1.0, 14.0, 8, marble, STONE, false)
	OPS.add_box(st, Vector3(0.0, 13.0, 0.0), Vector3(w * 0.48, 14.0, d * 0.40), marble.darkened(0.08), WALL, 0.85, 0.2, STONE)
	OPS.add_box(st, Vector3(0.0, 21.0, 0.0), Vector3(w * 0.80, 2.0, d * 0.70), marble, TRIM, 1.0, 0.2)
	for i: int in range(4):
		OPS.add_box(st, Vector3(0.0, 22.6 + 1.2 * float(i), 0.0), Vector3(w * 0.80, 1.2, d * 0.70 * (1.0 - 0.22 * float(i))), Color(0.72, 0.45, 0.34), STONE, 1.0, 0.2)


static func _victory_arch(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.62, 0.62, 0.60), STONE)
	for sx: float in [-1.0, 1.0]:
		OPS.add_box(st, Vector3(sx * w * 0.31, 14.0, 0.0), Vector3(w * 0.26, 28.0, d * 0.42), LIMESTONE, WALL, 0.85, 0.2, STONE)
		OPS.add_box(st, Vector3(sx * w * 0.15, 23.0, 0.0), Vector3(w * 0.08, 4.0, d * 0.40), LIMESTONE.darkened(0.08), STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 30.0, 0.0), Vector3(w * 0.90, 8.0, d * 0.44), LIMESTONE.lightened(0.05), STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 34.6, 0.0), Vector3(w * 0.96, 1.2, d * 0.50), LIMESTONE.lightened(0.12), TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 37.0, 0.0), Vector3(w * 0.34, 3.6, d * 0.20), GOLD, TRIM, 1.0, 0.2)
