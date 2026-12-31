class_name SpecialLandmarks
extends RefCounted
## Buildings that give a city its character: culture, visitors, food, research and trade. +Z is the street front.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")
const CV := preload("res://game/buildinggen/civic_landmarks.gd")
const TRIM: float = OPS.MAT_TRIM
const STONE: float = OPS.MAT_STONE
const BRICK: float = OPS.MAT_BRICK
const LAWN: float = OPS.MAT_LAWN
const ROOF: float = OPS.MAT_ROOF
const SIGN: float = OPS.MAT_SIGN
const GLASS: float = OPS.MAT_GLASS
const GOLD: Color = Color(0.86, 0.66, 0.22)
const CREAM: Color = Color(0.80, 0.74, 0.62)


## Returns false when this file has no model for def_id.
static func build(st: SurfaceTool, def_id: String, w: float, d: float) -> bool:
	match def_id:
		"council_homes":
			_council_homes(st, w, d)
		# The crematorium temporarily uses this existing civic building.
		"night_shelter", "crematorium":
			_night_shelter(st, w, d)
		"opera_house":
			_opera_house(st, w, d)
		"statue":
			_statue(st, w, d)
		"university":
			_university(st, w, d)
		"car_park":
			_car_park(st, w, d, 0)
		"parking_garage":
			_car_park(st, w, d, 4)
		# The Care Home uses the existing hotel mesh while its art is on hold.
		"hotel", "care_home":
			_hotel(st, w, d, 6)
		"grand_hotel":
			_hotel(st, w, d, 12)
		"theme_park":
			_theme_park(st, w, d)
		"visitor_centre":
			_visitor_centre(st, w, d)
		"farmers_market":
			_farmers_market(st, w, d)
		"food_plant":
			_food_plant(st, w, d)
		"research_institute":
			_research_institute(st, w, d)
		"chip_factory":
			_chip_factory(st, w, d)
		"trade_depot", "freight_station":
			_trade_depot(st, w, d)
		_:
			return false
	return true


## Three brick blocks of flats in warm colours around a green court (stand-in until V3-124).
static func _council_homes(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, CREAM, STONE)
	var walls: Array[Color] = [Color(0.72, 0.42, 0.30), Color(0.84, 0.70, 0.46), Color(0.45, 0.60, 0.62)]
	var spots: Array[Vector3] = [Vector3(-w * 0.30, 0.0, -d * 0.06), Vector3(0.0, 0.0, -d * 0.30), Vector3(w * 0.30, 0.0, -d * 0.06)]
	var sizes: Array[Vector2] = [Vector2(w * 0.24, d * 0.60), Vector2(w * 0.32, d * 0.26), Vector2(w * 0.24, d * 0.60)]
	for i: int in range(3):
		OPS.add_box(st, spots[i] + Vector3(0.0, 4.9, 0.0), Vector3(sizes[i].x, 9.6, sizes[i].y), walls[i], BRICK, 0.6, 0.5, ROOF)
		OPS.add_box(st, spots[i] + Vector3(0.0, 9.9, 0.0), Vector3(sizes[i].x + 0.6, 0.5, sizes[i].y + 0.6), CREAM, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 0.3, d * 0.16), Vector3(w * 0.30, 0.2, d * 0.45), Color(0.36, 0.55, 0.28), LAWN, 1.0, 0.2)
	for sx: float in [-1.0, 1.0]:
		LB._tree(st, Vector3(sx * w * 0.08, 0.3, d * 0.22), 4.0)


## One long low hall with a porch and a lit sign (stand-in until V3-124).
static func _night_shelter(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, CREAM, STONE)
	OPS.add_box(st, Vector3(0.0, 2.4, -d * 0.12), Vector3(w * 0.82, 4.6, d * 0.60), Color(0.62, 0.48, 0.38), BRICK, 0.6, 0.5, ROOF)
	OPS.add_box(st, Vector3(0.0, 4.9, -d * 0.12), Vector3(w * 0.88, 0.5, d * 0.66), Color(0.30, 0.34, 0.40), ROOF, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 2.9, d * 0.24), Vector3(w * 0.34, 0.3, d * 0.14), CREAM, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 4.0, d * 0.20), Vector3(w * 0.26, 0.9, 0.3), Color(0.95, 0.72, 0.30), SIGN, 1.0, 0.6)
	LB._tree(st, Vector3(w * 0.36, 0.1, d * 0.34), 3.6)


## White shells over a glass hall.
static func _opera_house(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, CREAM, STONE)
	OPS.add_box(st, Vector3(0.0, 1.0, -d * 0.04), Vector3(w * 0.90, 2.0, d * 0.76), CREAM.darkened(0.08), STONE, 1.0, 0.2)
	CV.steps(st, Vector3(0.0, 0.1, d * 0.42), w * 0.6, 6, CREAM.lightened(0.04))
	OPS.add_box(st, Vector3(0.0, 4.6, -d * 0.04), Vector3(w * 0.66, 5.4, d * 0.56), Color(0.44, 0.56, 0.60), GLASS, 0.5, 0.3, ROOF)
	var white: Color = Color(0.93, 0.92, 0.88)
	for side: float in [-1.0, 1.0]:
		for i: int in range(3):
			var h: float = 20.0 - float(i) * 4.4
			var z: float = d * 0.22 - float(i) * d * 0.23
			_shell(st, Vector3(side * w * 0.19, 2.0, z), w * 0.19, h, d * 0.25, white.darkened(0.03 * float(i)))
	for sx: float in [-1.0, 1.0]:
		LB._tree(st, Vector3(sx * w * 0.44, 0.1, d * 0.42), 5.0)
		OPS.add_box(st, Vector3(sx * w * 0.36, 3.0, d * 0.36), Vector3(0.3, 3.4, 0.3), GOLD, SIGN, 1.0, 0.2)


## One leaning sail: two curved halves that meet in a ridge.
static func _shell(st: SurfaceTool, base: Vector3, half_w: float, h: float, depth: float, col: Color) -> void:
	var steps: int = 7
	var inside: Vector3 = base + Vector3(0.0, h * 0.25, -depth * 0.2)
	for side: float in [-1.0, 1.0]:
		for i: int in range(steps):
			var t0: float = float(i) / float(steps)
			var t1: float = float(i + 1) / float(steps)
			var a: Vector3 = base + Vector3(side * half_w * cos(t0 * PI * 0.5), h * sin(t0 * PI * 0.5), depth * 0.55 * t0)
			var b: Vector3 = base + Vector3(side * half_w * cos(t1 * PI * 0.5), h * sin(t1 * PI * 0.5), depth * 0.55 * t1)
			var c: Vector3 = base + Vector3(side * half_w * 0.75 * cos(t1 * PI * 0.5), h * 0.55 * sin(t1 * PI * 0.5), -depth * 0.75)
			var e: Vector3 = base + Vector3(side * half_w * 0.75 * cos(t0 * PI * 0.5), h * 0.55 * sin(t0 * PI * 0.5), -depth * 0.75)
			LB._oriented_quad(st, a, b, c, e, inside, Color(col.r, col.g, col.b, TRIM))
			# Glass front under the sail
			var foot_a: Vector3 = Vector3(a.x, base.y, base.z)
			var foot_b: Vector3 = Vector3(b.x, base.y, base.z)
			LB._oriented_quad(st, a * Vector3(1.0, 0.96, 1.0) - Vector3(0.0, 0.0, 0.3), b * Vector3(1.0, 0.96, 1.0) - Vector3(0.0, 0.0, 0.3), foot_b, foot_a, inside - Vector3(0.0, 0.0, depth), Color(0.34, 0.46, 0.52, GLASS))


static func _statue(st: SurfaceTool, w: float, d: float) -> void:
	var bronze: Color = Color(0.36, 0.54, 0.46)
	LB._slab(st, w, d, CREAM, STONE)
	for i: int in range(3):
		OPS.add_box(st, Vector3(0.0, 0.3 + float(i) * 0.5, 0.0), Vector3(6.4 - float(i) * 1.2, 0.5, 6.4 - float(i) * 1.2), CREAM.darkened(0.05 * float(i)), STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 3.6, 0.0), Vector3(2.8, 4.2, 2.8), CREAM.lightened(0.05), STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 3.6, 1.44), Vector3(1.6, 1.4, 0.08), GOLD, TRIM, 1.0, 0.2)
	LB.add_frustum(st, Vector3(0.0, 5.7, 0.0), 1.25, 0.62, 4.6, 12, bronze, TRIM)
	LB.add_frustum(st, Vector3(0.0, 9.6, 0.0), 0.62, 0.78, 1.6, 12, bronze, TRIM)
	LB._blob(st, Vector3(0.0, 11.9, 0.0), 0.62, bronze, TRIM)
	LB.add_beam(st, Vector3(0.7, 10.9, 0.0), Vector3(1.5, 14.0, 0.3), 0.42, bronze)
	LB.add_frustum(st, Vector3(1.5, 14.0, 0.3), 0.2, 0.42, 0.7, 8, GOLD, TRIM)
	OPS.add_box(st, Vector3(1.5, 14.95, 0.3), Vector3(0.44, 0.6, 0.44), Color(1.0, 0.78, 0.36), SIGN, 1.0, 0.2)
	LB.add_beam(st, Vector3(-0.7, 10.8, 0.0), Vector3(-1.0, 8.4, 0.7), 0.4, bronze)
	OPS.add_box(st, Vector3(-1.0, 8.3, 0.9), Vector3(0.9, 1.2, 0.24), bronze.lightened(0.06), TRIM, 1.0, 0.2)


static func _university(st: SurfaceTool, w: float, d: float) -> void:
	var brick: Color = Color(0.56, 0.31, 0.23)
	LB._slab(st, w, d, LB.GRASS.lightened(0.04), LAWN)
	OPS.add_flat_slab(st, Vector3(0.0, 0.13, d * 0.12), 3.0, d * 0.72, CREAM, STONE, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(0.0, 0.135, d * 0.10), w * 0.62, 2.4, CREAM, STONE, 1.0, 0.2)
	CV.wing(st, Vector3(0.0, 0.0, -d * 0.33), Vector3(w * 0.90, 13.0, d * 0.24), brick, BRICK, CREAM)
	for sx: float in [-1.0, 1.0]:
		CV.wing(st, Vector3(sx * w * 0.38, 0.0, d * 0.08), Vector3(w * 0.15, 10.0, d * 0.56), brick.lightened(0.04), BRICK, CREAM)
		OPS.add_hip_roof(st, Vector3(sx * w * 0.38, 10.6, d * 0.08), w * 0.15, d * 0.56, 2.6, Color(0.30, 0.34, 0.36), 1.0, 0.3, 0.2)
	CV.portico(st, Vector3(0.0, 0.0, -d * 0.21), w * 0.30, 10.0, d * 0.09, CREAM.lightened(0.06))
	# Bell tower
	OPS.add_box(st, Vector3(0.0, 17.0, -d * 0.35), Vector3(5.0, 10.0, 5.0), brick, BRICK, 1.0, 0.3)
	CV.clock_face(st, Vector3(0.0, 19.6, -d * 0.35 + 2.56), 2.6, false)
	CV.columns(st, Vector3(0.0, 22.0, -d * 0.35 + 1.9), 4.0, 3, 3.6, 0.28, CREAM)
	CV.columns(st, Vector3(0.0, 22.0, -d * 0.35 - 1.9), 4.0, 3, 3.6, 0.28, CREAM)
	OPS.add_box(st, Vector3(0.0, 25.8, -d * 0.35), Vector3(5.2, 0.5, 5.2), CREAM, TRIM, 1.0, 0.2)
	LB.add_frustum(st, Vector3(0.0, 26.0, -d * 0.35), 2.7, 0.1, 6.0, 4, Color(0.36, 0.54, 0.46), TRIM)
	for i: int in range(3):
		for sx: float in [-1.0, 1.0]:
			LB._tree(st, Vector3(sx * w * 0.17, 0.1, d * (0.0 + 0.17 * float(i))), 5.4)
	LB._flagpole(st, Vector3(w * 0.08, 0.1, d * 0.44), Color(0.17, 0.34, 0.58))


static func _theme_park(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.66, 0.60, 0.50), STONE)
	# Big wheel
	var hub: Vector3 = Vector3(-w * 0.20, 13.0, -d * 0.22)
	var r: float = 11.0
	var gondolas: Array[Color] = [Color(0.82, 0.22, 0.18), Color(0.94, 0.74, 0.20), Color(0.18, 0.46, 0.74), Color(0.26, 0.62, 0.36)]
	for i: int in range(16):
		var a0: float = float(i) / 16.0 * TAU
		var a1: float = float(i + 1) / 16.0 * TAU
		var p0: Vector3 = hub + Vector3(cos(a0) * r, sin(a0) * r, 0.0)
		var p1: Vector3 = hub + Vector3(cos(a1) * r, sin(a1) * r, 0.0)
		for z: float in [-0.9, 0.9]:
			LB.add_beam(st, p0 + Vector3(0.0, 0.0, z), p1 + Vector3(0.0, 0.0, z), 0.26, LB.WHITE)
		if i % 2 == 0:
			LB.add_beam(st, hub, p0, 0.16, LB.STEEL)
		OPS.add_box(st, p0 + Vector3(0.0, -0.9, 0.0), Vector3(1.5, 1.5, 1.4), gondolas[i % 4], TRIM, 1.0, 0.2)
		OPS.add_box(st, p0 + Vector3(0.0, 0.0, 1.05), Vector3(0.24, 0.24, 0.1), Color(1.0, 0.85, 0.45), SIGN, 1.0, 0.2)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.6, 1.6]:
			LB.add_beam(st, Vector3(hub.x + sx * 5.6, 0.0, hub.z + z), hub + Vector3(0.0, 0.0, z), 0.5, LB.STEEL)
	# Roller coaster loop on its trestle
	var pts: Array[Vector3] = []
	for i: int in range(29):
		var t: float = float(i) / 28.0 * TAU
		pts.append(Vector3(w * 0.20 + cos(t) * w * 0.23, 3.4 + 4.6 * (1.0 + sin(t * 3.0 + 0.6)), -d * 0.04 + sin(t) * d * 0.38))
	for i: int in range(28):
		LB.add_beam(st, pts[i], pts[i + 1], 0.5, Color(0.82, 0.22, 0.18))
		LB.add_beam(st, Vector3(pts[i].x, 0.0, pts[i].z), pts[i], 0.20, LB.WHITE)
	for i: int in range(3):
		OPS.add_box(st, pts[3].lerp(pts[4], float(i) * 0.7) + Vector3(0.0, 0.8, 0.0), Vector3(1.2, 1.0, 1.2), GOLD, TRIM, 1.0, 0.2)
	# Carousel, stalls and the entrance arch
	var c: Vector3 = Vector3(-w * 0.26, 0.1, d * 0.20)
	LB.add_frustum(st, c, 4.0, 4.0, 0.5, 16, CREAM, TRIM)
	LB.add_frustum(st, c, 0.7, 0.7, 4.0, 10, GOLD, TRIM)
	LB.add_frustum(st, c + Vector3(0.0, 3.6, 0.0), 4.4, 0.3, 2.2, 16, Color(0.82, 0.22, 0.18), TRIM)
	for i: int in range(8):
		var a: float = float(i) / 8.0 * TAU
		var h: Vector3 = c + Vector3(cos(a) * 3.0, 0.5, sin(a) * 3.0)
		LB.add_beam(st, h, h + Vector3(0.0, 3.2, 0.0), 0.1, GOLD)
		OPS.add_box(st, h + Vector3(0.0, 1.2, 0.0), Vector3(0.4, 0.8, 1.0), LB.WHITE, TRIM, 1.0, 0.2)
	for i: int in range(4):
		var s: Vector3 = Vector3(w * (0.02 + 0.12 * float(i)), 0.1, d * 0.43)
		OPS.add_box(st, s + Vector3(0.0, 1.2, 0.0), Vector3(2.6, 2.4, 2.0), LB.WHITE, TRIM, 1.0, 0.2)
		LB.add_frustum(st, s + Vector3(0.0, 2.4, 0.0), 2.0, 0.1, 1.3, 4, gondolas[i], TRIM)
	for sx: float in [-1.0, 1.0]:
		OPS.add_box(st, Vector3(-w * 0.22 + sx * 3.6, 3.0, d * 0.46), Vector3(1.2, 6.0, 1.2), Color(0.18, 0.46, 0.74), TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(-w * 0.22, 6.4, d * 0.46), Vector3(8.6, 1.5, 0.8), Color(1.0, 0.78, 0.30), SIGN, 1.0, 0.2)


## Parked cars on tarmac; a garage adds decks above them. A stand-in.
static func _car_park(st: SurfaceTool, w: float, d: float, decks: int) -> void:
	LB._slab(st, w, d, Color(0.22, 0.23, 0.25), STONE)
	for i: int in range(5):
		for row: float in [-0.25, 0.22]:
			var car: Color = Color(0.74, 0.22, 0.16) if (i + int(row > 0.0)) % 3 == 0 else (Color(0.18, 0.40, 0.66) if i % 2 == 0 else Color(0.85, 0.85, 0.82))
			OPS.add_box(st, Vector3(w * (-0.34 + 0.17 * float(i)), 0.8, d * row), Vector3(w * 0.09, 1.2, d * 0.22), car, TRIM, 1.0, 0.2)
	for k: int in range(1, decks + 1):
		OPS.add_box(st, Vector3(0.0, float(k) * 3.0, 0.0), Vector3(w * 0.92, 0.5, d * 0.92), Color(0.66, 0.66, 0.63), TRIM, 1.0, 0.2)
	if decks > 0:
		for sx: float in [-0.44, 0.44]:
			for sz: float in [-0.44, 0.44]:
				OPS.add_box(st, Vector3(w * sx, float(decks) * 1.5, d * sz), Vector3(0.9, float(decks) * 3.0, 0.9), Color(0.55, 0.55, 0.52), TRIM, 1.0, 0.2)


## A hotel: a porch on the street, floors of rooms and a sign on the roof. A stand-in.
static func _hotel(st: SurfaceTool, w: float, d: float, floors: int) -> void:
	LB._slab(st, w, d, CREAM, STONE)
	var high: float = float(floors) * 3.2
	OPS.add_box(st, Vector3(0.0, high * 0.5, -d * 0.12), Vector3(w * 0.78, high, d * 0.56), Color(0.90, 0.84, 0.72), OPS.MAT_WALL, 0.85, 0.27, STONE)
	OPS.add_box(st, Vector3(0.0, high + 0.3, -d * 0.12), Vector3(w * 0.84, 0.6, d * 0.62), Color(0.62, 0.44, 0.28), TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, high + 2.0, -d * 0.12), Vector3(w * 0.40, 2.4, 0.4), Color(0.16, 0.44, 0.60), SIGN, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 3.4, d * 0.24), Vector3(w * 0.36, 0.4, d * 0.18), Color(0.74, 0.22, 0.16), TRIM, 1.0, 0.2)
	for sx: float in [-1.0, 1.0]:
		OPS.add_box(st, Vector3(sx * w * 0.15, 1.7, d * 0.31), Vector3(0.3, 3.4, 0.3), LB.WHITE, TRIM, 1.0, 0.2)
		LB._tree(st, Vector3(sx * w * 0.38, 0.1, d * 0.36), 4.0)


static func _visitor_centre(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, CREAM, STONE)
	OPS.add_oct_prism(st, Vector3(-w * 0.10, 0.0, -d * 0.12), w * 0.32, 4.6, 20, Color(0.46, 0.60, 0.64), GLASS, 0.5, 0.3, ROOF)
	LB.add_frustum(st, Vector3(-w * 0.10, 4.6, -d * 0.12), w * 0.38, w * 0.34, 0.6, 20, Color(0.62, 0.44, 0.28), TRIM)
	OPS.add_box(st, Vector3(w * 0.28, 5.0, -d * 0.22), Vector3(2.6, 10.0, 2.6), Color(0.16, 0.44, 0.60), TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(w * 0.28, 8.2, -d * 0.22 + 1.36), Vector3(0.6, 2.2, 0.1), LB.WHITE, SIGN, 1.0, 0.2)
	OPS.add_box(st, Vector3(w * 0.28, 9.9 - 0.2, -d * 0.22 + 1.36), Vector3(0.6, 0.5, 0.1), LB.WHITE, SIGN, 1.0, 0.2)
	for i: int in range(3):
		LB._flagpole(st, Vector3(w * (0.06 + 0.13 * float(i)), 0.1, d * 0.36), [Color(0.82, 0.22, 0.18), GOLD, Color(0.18, 0.46, 0.74)][i])
	# Coach for the visitors
	OPS.add_box(st, Vector3(-w * 0.22, 1.7, d * 0.36), Vector3(7.0, 2.6, 2.3), LB.WHITE, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(-w * 0.22, 2.1, d * 0.36), Vector3(6.6, 1.0, 2.36), LB.DARK, TRIM, 1.0, 0.2)


static func _farmers_market(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.58, 0.54, 0.47), STONE)
	var timber: Color = Color(0.46, 0.32, 0.20)
	for sx: float in [-0.42, -0.14, 0.14, 0.42]:
		for sz: float in [-0.38, 0.06]:
			OPS.add_box(st, Vector3(sx * w, 2.2, sz * d), Vector3(0.36, 4.4, 0.36), timber, TRIM, 1.0, 0.2)
	OPS.add_gable_roof(st, Vector3(0.0, 4.4, -d * 0.16), w * 0.94, d * 0.54, 3.0, Color(0.56, 0.27, 0.18), timber, TRIM, 1.0, 0.2, 0.5)
	var cloth: Array[Color] = [Color(0.74, 0.22, 0.16), Color(0.22, 0.48, 0.28), Color(0.90, 0.68, 0.20), Color(0.20, 0.40, 0.60)]
	var goods: Array[Color] = [Color(0.84, 0.36, 0.12), Color(0.40, 0.58, 0.18), Color(0.78, 0.14, 0.12), Color(0.86, 0.76, 0.26)]
	for i: int in range(4):
		var x: float = (float(i) - 1.5) * w * 0.23
		var z: float = d * 0.32
		OPS.add_box(st, Vector3(x, 0.6, z), Vector3(2.6, 1.0, 1.4), timber.lightened(0.15), TRIM, 1.0, 0.2)
		for k: int in range(3):
			OPS.add_box(st, Vector3(x + (float(k) - 1.0) * 0.8, 1.2, z), Vector3(0.7, 0.3, 1.1), goods[(i + k) % 4], TRIM, 1.0, 0.2)
		OPS.add_box(st, Vector3(x, 2.7, z), Vector3(3.0, 0.14, 2.4), cloth[i], TRIM, 1.0, 0.2)
		for sx: float in [-1.3, 1.3]:
			OPS.add_box(st, Vector3(x + sx, 1.4, z + 1.0), Vector3(0.1, 2.7, 0.1), LB.WHITE, TRIM, 1.0, 0.2)
		OPS.add_box(st, Vector3(x, 0.8, -d * 0.16), Vector3(2.4, 1.2, 1.2), goods[(i + 1) % 4].darkened(0.1), TRIM, 1.0, 0.2)


static func _food_plant(st: SurfaceTool, w: float, d: float) -> void:
	var clad: Color = Color(0.82, 0.80, 0.72)
	var green: Color = Color(0.32, 0.52, 0.22)
	LB._slab(st, w, d, IndustryLandmarks.YARD, STONE)
	IndustryLandmarks.shed(st, Vector3(w * 0.08, 0.0, -d * 0.16), Vector3(w * 0.72, 9.0, d * 0.46), clad, green)
	IndustryLandmarks.shed(st, Vector3(w * 0.20, 0.0, d * 0.18), Vector3(w * 0.46, 5.6, d * 0.22), clad.darkened(0.08), green)
	for i: int in range(4):
		var p: Vector3 = Vector3(-w * 0.38, 0.0, -d * 0.36 + float(i) * d * 0.17)
		LB.add_frustum(st, p, 1.7, 1.7, 13.0, 14, Color(0.76, 0.78, 0.78), TRIM, false)
		LB.add_frustum(st, p + Vector3(0.0, 13.0, 0.0), 1.8, 0.2, 1.4, 14, LB.STEEL, TRIM)
	LB.add_beam(st, Vector3(-w * 0.38, 14.8, -d * 0.38), Vector3(-w * 0.38, 14.8, d * 0.18), 0.8, green)
	LB.add_beam(st, Vector3(-w * 0.38, 14.6, -d * 0.10), Vector3(-w * 0.10, 9.4, -d * 0.12), 0.8, green)
	# A giant loaf on the roof tells everyone what is made here
	OPS.add_oct_prism(st, Vector3(w * 0.10, 10.0, d * 0.02), 1.7, 1.2, 14, Color(0.80, 0.52, 0.24), SIGN, 1.0, 0.2)
	for i: int in range(3):
		LB._vehicle(st, Vector3(w * (0.02 + 0.17 * float(i)), 0.1, d * 0.39), 6.0, 2.3, 2.7, LB.WHITE, green, Color(1.0, 0.6, 0.2))


static func _research_institute(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.GRASS.lightened(0.04), LAWN)
	OPS.add_flat_slab(st, Vector3(0.0, 0.13, d * 0.34), w * 0.86, d * 0.24, CREAM, STONE, 1.0, 0.2)
	# Ring building round a round garden
	var c: Vector3 = Vector3(0.0, 0.0, -d * 0.10)
	LB.add_frustum(st, c, w * 0.40, w * 0.40, 8.4, 28, Color(0.42, 0.58, 0.64), GLASS, false)
	for y: float in [0.1, 2.9, 5.7, 8.4]:
		LB.add_frustum(st, c + Vector3(0.0, y, 0.0), w * 0.415, w * 0.415, 0.5, 28, LB.WHITE, TRIM)
	LB.add_frustum(st, c + Vector3(0.0, 8.9, 0.0), w * 0.24, w * 0.24, 0.3, 24, LB.GRASS.lightened(0.08), LAWN)
	LB.add_frustum(st, c + Vector3(0.0, 9.0, 0.0), 3.2, 3.2, 3.0, 20, LB.WHITE, TRIM, false)
	for k: int in range(4):
		var a0: float = float(k) / 4.0 * PI * 0.5
		var a1: float = float(k + 1) / 4.0 * PI * 0.5
		LB.add_frustum(st, c + Vector3(0.0, 12.0 + sin(a0) * 2.6, 0.0), cos(a0) * 3.2, cos(a1) * 3.2, (sin(a1) - sin(a0)) * 2.6, 20, LB.WHITE.darkened(0.05 * float(k % 2)), TRIM, k == 3)
	OPS.add_box(st, c + Vector3(0.0, 2.0, w * 0.40), Vector3(4.6, 4.0, 1.4), Color(0.12, 0.52, 0.52), TRIM, 1.0, 0.2)
	# Dish aerial
	var p: Vector3 = Vector3(w * 0.38, 0.1, d * 0.36)
	LB.add_frustum(st, p, 0.5, 0.3, 3.2, 8, LB.STEEL, TRIM)
	LB.add_frustum(st, p + Vector3(0.0, 3.2, 0.0), 0.4, 2.4, 1.2, 16, LB.WHITE, TRIM, false)
	LB.add_beam(st, p + Vector3(0.0, 3.4, 0.0), p + Vector3(0.0, 5.8, 0.0), 0.12, LB.DARK)
	CV.tree_row(st, Vector3(-w * 0.44, 0.1, d * 0.44), Vector3(w * 0.20, 0.1, d * 0.44), 5, 4.4)


static func _chip_factory(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.CONCRETE, STONE)
	var white: Color = Color(0.86, 0.88, 0.89)
	var teal: Color = Color(0.10, 0.50, 0.54)
	OPS.add_box(st, Vector3(0.0, 5.0, -d * 0.12), Vector3(w * 0.88, 10.0, d * 0.60), white, TRIM, 1.0, 0.2, ROOF)
	OPS.add_box(st, Vector3(0.0, 5.4, -d * 0.12), Vector3(w * 0.89, 1.4, d * 0.61), teal, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(-w * 0.18, 3.6, d * 0.26), Vector3(w * 0.42, 7.2, d * 0.18), Color(0.38, 0.54, 0.62), GLASS, 0.85, 0.3, ROOF)
	for ix: int in range(4):
		for iz: int in range(3):
			OPS.add_box(st, Vector3((float(ix) - 1.5) * w * 0.20, 10.8, -d * 0.30 + float(iz) * d * 0.17), Vector3(2.6, 1.6, 2.0), LB.STEEL, TRIM, 1.0, 0.2)
	for i: int in range(3):
		LB.add_frustum(st, Vector3(w * (0.20 + 0.09 * float(i)), 0.05, d * 0.27), 0.9, 0.9, 7.6, 12, LB.WHITE, TRIM)
	LB.add_beam(st, Vector3(w * 0.18, 8.0, d * 0.27), Vector3(w * 0.42, 8.0, d * 0.27), 0.4, teal)
	OPS.add_box(st, Vector3(-w * 0.18, 8.2, d * 0.355), Vector3(5.0, 1.2, 0.2), teal.lightened(0.25), SIGN, 1.0, 0.2)


static func _trade_depot(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, LB.ASPHALT, STONE)
	IndustryLandmarks.shed(st, Vector3(0.0, 0.0, -d * 0.30), Vector3(w * 0.92, 8.6, d * 0.32), Color(0.60, 0.62, 0.64), Color(0.16, 0.36, 0.62))
	for i: int in range(5):
		OPS.add_box(st, Vector3((float(i) - 2.0) * w * 0.17, 2.0, -d * 0.135), Vector3(2.8, 3.4, 0.2), LB.DARK, TRIM, 1.0, 0.2)
	var boxes: Array[Color] = [Color(0.70, 0.22, 0.16), Color(0.18, 0.40, 0.62), Color(0.86, 0.58, 0.16), Color(0.24, 0.48, 0.34), Color(0.62, 0.62, 0.60)]
	var n: int = 0
	for ix: int in range(3):
		for iz: int in range(3):
			for lvl: int in range(1 + (ix * 2 + iz) % 3):
				OPS.add_box(st, Vector3(-w * 0.32 + float(ix) * 6.4, 1.35 + float(lvl) * 2.6, d * 0.06 + float(iz) * 2.7), Vector3(6.0, 2.5, 2.4), boxes[n % 5], TRIM, 1.0, 0.2)
				n += 1
	# Travelling crane
	for sx: float in [-0.44, 0.40]:
		for sz: float in [-0.02, 0.40]:
			LB.add_beam(st, Vector3(sx * w, 0.0, sz * d), Vector3(sx * w, 12.0, sz * d), 0.6, GOLD)
		LB.add_beam(st, Vector3(sx * w, 12.0, -0.04 * d), Vector3(sx * w, 12.0, 0.44 * d), 0.8, GOLD)
	LB.add_beam(st, Vector3(-w * 0.47, 12.8, d * 0.18), Vector3(w * 0.45, 12.8, d * 0.18), 1.1, GOLD)
	OPS.add_box(st, Vector3(w * 0.06, 11.4, d * 0.18), Vector3(2.0, 1.8, 2.0), LB.DARK, TRIM, 1.0, 0.2)
	LB._vehicle(st, Vector3(w * 0.32, 0.1, d * 0.24), 8.0, 2.4, 3.0, boxes[1], LB.WHITE, Color(1.0, 0.6, 0.2))
