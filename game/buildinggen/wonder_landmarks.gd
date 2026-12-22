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
