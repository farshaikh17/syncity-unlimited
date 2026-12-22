class_name ZoneLooks
extends RefCounted
## Looks for the zoned buildings that are more than a house, shop or office: farms, heavy works, laboratories and apartment
## towers. +Z is the street front, units are meters. Each builder fills three meshes: near, middle distance and far away.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")
const TRIM: float = OPS.MAT_TRIM
const STONE: float = OPS.MAT_STONE
const LAWN: float = OPS.MAT_LAWN
const ROOF: float = OPS.MAT_ROOF
const GLASS: float = OPS.MAT_GLASS
const SIGN: float = OPS.MAT_SIGN
const SOIL: Color = Color(0.33, 0.25, 0.17)
const CROPS: Array[Color] = [Color(0.62, 0.52, 0.20), Color(0.27, 0.41, 0.15), Color(0.40, 0.47, 0.17), Color(0.46, 0.33, 0.20)]
const STYLES: Array[String] = ["farm", "heavy_works", "tech_campus", "condo_tower"]


## Returns false when the style is not one of these.
static func build(style: String, meshes: Array[SurfaceTool], w: float, d: float, floors: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> bool:
	match style:
		"farm":
			if w < 20.0:
				_orchard(meshes, w, d, rng, abandoned)
			else:
				_farm(meshes, w, d, rng, abandoned)
		"heavy_works":
			_heavy_works(meshes, w, d, rng, seed_f, abandoned)
		"tech_campus":
			_tech_campus(meshes, w, d, rng, seed_f, abandoned)
		"condo_tower":
			_condo_tower(meshes, w, d, floors, rng, seed_f, abandoned)
		_:
			return false
	return true


static func _faded(col: Color, abandoned: bool) -> Color:
	return col.lerp(Color(0.29, 0.27, 0.23), 0.55) if abandoned else col


## The same simple shape in the two cheaper meshes.
static func _far_box(meshes: Array[SurfaceTool], c: Vector3, sz: Vector3, col: Color, mat_id: float, style_c: float, seed_f: float, top: float = -1.0) -> void:
	for i: int in [1, 2]:
		OPS.add_box(meshes[i], c, sz, col, mat_id, style_c, seed_f, top)


static func _ground(meshes: Array[SurfaceTool], w: float, d: float, col: Color, mat_id: float) -> void:
	for st: SurfaceTool in meshes:
		LB._slab(st, w, d, col, mat_id)


static func _fence(st: SurfaceTool, w: float, d: float) -> void:
	var wood: Color = Color(0.43, 0.35, 0.26)
	for h: float in [0.55, 1.05]:
		for s: float in [-1.0, 1.0]:
			OPS.add_box(st, Vector3(s * (w * 0.5 - 0.3), h, 0.0), Vector3(0.08, 0.12, d - 0.6), wood, TRIM, 1.0, 0.1)
		OPS.add_box(st, Vector3(0.0, h, -d * 0.5 + 0.3), Vector3(w - 0.6, 0.12, 0.08), wood, TRIM, 1.0, 0.1)
	var posts: int = int(w / 4.0)
	for i: int in range(posts + 1):
		var x: float = lerpf(-w * 0.5 + 0.3, w * 0.5 - 0.3, float(i) / float(posts))
		OPS.add_box(st, Vector3(x, 0.65, -d * 0.5 + 0.3), Vector3(0.16, 1.3, 0.16), wood, TRIM, 1.0, 0.1)


static func _barn(meshes: Array[SurfaceTool], c: Vector3, w: float, d: float, h: float, col: Color) -> void:
	var roof: Color = Color(0.36, 0.37, 0.38)
	OPS.add_box(meshes[0], c + Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d), col, TRIM, 1.0, 0.3)
	OPS.add_gable_roof(meshes[0], c + Vector3(0.0, h, 0.0), w, d, w * 0.36, roof, col, TRIM, 1.0, 0.3, 0.4)
	OPS.add_box(meshes[0], c + Vector3(0.0, h * 0.42, d * 0.5 + 0.05), Vector3(w * 0.42, h * 0.84, 0.12), col.darkened(0.35), TRIM, 1.0, 0.3)
	for s: float in [-1.0, 1.0]:
		LB.add_beam(meshes[0], c + Vector3(-s * w * 0.20, 0.1, d * 0.5 + 0.15), c + Vector3(s * w * 0.20, h * 0.82, d * 0.5 + 0.15), 0.16, LB.WHITE)
	for s: float in [-0.5, 0.5]:
		OPS.add_box(meshes[0], c + Vector3(s * w, h * 0.5, d * 0.5), Vector3(0.24, h, 0.24), LB.WHITE, TRIM, 1.0, 0.3)
	_far_box(meshes, c + Vector3(0.0, h * 0.62, 0.0), Vector3(w, h * 1.24, d), col, TRIM, 1.0, 0.3, ROOF)


## Barn, farmhouse and silos at the street, crop fields behind.
static func _farm(meshes: Array[SurfaceTool], w: float, d: float, rng: RandomNumberGenerator, abandoned: bool) -> void:
	_ground(meshes, w, d, _faded(Color(0.33, 0.40, 0.17), abandoned), LAWN)
	var st: SurfaceTool = meshes[0]
	var yard_d: float = 12.0
	OPS.add_flat_slab(st, Vector3(0.0, 0.13, d * 0.5 - yard_d * 0.5), w * 0.94, yard_d, Color(0.47, 0.41, 0.31), STONE, 1.0, 0.2)
	var barn_col: Color = _faded([Color(0.53, 0.17, 0.13), Color(0.46, 0.33, 0.22), Color(0.62, 0.60, 0.55)][rng.randi_range(0, 2)], abandoned)
	_barn(meshes, Vector3(-w * 0.26, 0.0, d * 0.5 - 6.6), 7.6, 10.0, 4.6, barn_col)
	var house: Vector3 = Vector3(w * 0.28, 0.0, d * 0.5 - 5.6)
	var wall: Color = _faded(Color(0.80, 0.77, 0.68), abandoned)
	OPS.add_box(st, house + Vector3(0.0, 1.8, 0.0), Vector3(7.0, 3.6, 5.6), wall, OPS.MAT_WALL, 0.0, 0.42)
	OPS.add_gable_roof(st, house + Vector3(0.0, 3.6, 0.0), 7.0, 5.6, 2.0, _faded(Color(0.45, 0.25, 0.18), abandoned), wall, OPS.MAT_WALL, 0.0, 0.42)
	_far_box(meshes, house + Vector3(0.0, 2.3, 0.0), Vector3(7.0, 4.6, 5.6), wall, OPS.MAT_WALL, 0.0, 0.42, ROOF)
	var silos: int = 1 if w < 28.0 else 3
	for i: int in range(silos):
		var p: Vector3 = Vector3(-w * 0.26 + 6.0 + float(i) * 3.3, 0.0, d * 0.5 - 8.8)
		LB.add_frustum(st, p, 1.45, 1.45, 7.6, 12, Color(0.70, 0.72, 0.73), TRIM, false)
		LB.add_frustum(st, p + Vector3(0.0, 7.6, 0.0), 1.5, 0.15, 1.4, 12, Color(0.55, 0.57, 0.59), TRIM)
		_far_box(meshes, p + Vector3(0.0, 4.2, 0.0), Vector3(2.6, 8.4, 2.6), Color(0.70, 0.72, 0.73), TRIM, 1.0, 0.3)
	if not abandoned:
		_tractor(st, Vector3(w * 0.06, 0.12, d * 0.5 - 4.0))
	# Two or three fields side by side, each with its own crop in rows.
	var fields: int = 2 if w < 28.0 else 3
	var field_d: float = d - yard_d - 1.6
	var fw: float = (w - 1.6) / float(fields)
	var first: int = rng.randi_range(0, CROPS.size() - 1)
	for f: int in range(fields):
		var cx: float = -w * 0.5 + 0.8 + (float(f) + 0.5) * fw
		var cz: float = -d * 0.5 + 0.8 + field_d * 0.5
		var crop: Color = _faded(CROPS[(first + f) % CROPS.size()], abandoned)
		OPS.add_flat_slab(st, Vector3(cx, 0.14, cz), fw - 0.7, field_d, SOIL, STONE, 1.0, 0.2)
		_far_box(meshes, Vector3(cx, 0.3, cz), Vector3(fw - 0.7, 0.4, field_d), crop.lerp(SOIL, 0.25), LAWN, 1.0, 0.2)
		var rows: int = int((fw - 0.9) / 1.15)
		var tall: float = [1.0, 0.45, 0.7, 0.2][(first + f) % 4]
		for r: int in range(rows):
			var x: float = cx - (fw - 1.4) * 0.5 + (float(r) + 0.5) * (fw - 1.4) / float(rows)
			OPS.add_box(st, Vector3(x, 0.14 + tall * 0.5, cz), Vector3(0.72, tall, field_d - 0.6), crop.lightened(0.05 * float(r % 2)), LAWN, 1.0, 0.2)
	_fence(st, w, d)


static func _tractor(st: SurfaceTool, p: Vector3) -> void:
	var red: Color = Color(0.66, 0.20, 0.12)
	OPS.add_box(st, p + Vector3(0.0, 1.05, 0.7), Vector3(0.9, 0.8, 2.0), red, TRIM, 1.0, 0.3)
	OPS.add_box(st, p + Vector3(0.0, 1.75, -0.6), Vector3(1.3, 1.5, 1.2), LB.DARK, TRIM, 1.0, 0.3)
	OPS.add_box(st, p + Vector3(0.0, 2.55, -0.6), Vector3(1.5, 0.12, 1.4), red, TRIM, 1.0, 0.3)
	for s: float in [-1.0, 1.0]:
		OPS.add_box(st, p + Vector3(s * 0.85, 0.75, -0.7), Vector3(0.36, 1.5, 1.5), Color(0.08, 0.08, 0.09), TRIM, 1.0, 0.3)
		OPS.add_box(st, p + Vector3(s * 0.65, 0.42, 1.3), Vector3(0.28, 0.84, 0.84), Color(0.08, 0.08, 0.09), TRIM, 1.0, 0.3)


static func _orchard(meshes: Array[SurfaceTool], w: float, d: float, rng: RandomNumberGenerator, abandoned: bool) -> void:
	_ground(meshes, w, d, _faded(Color(0.36, 0.43, 0.19), abandoned), LAWN)
	var leaf: Color = _faded(Color(0.25, 0.38, 0.14), abandoned)
	var fruit: Color = [Color(0.72, 0.18, 0.12), Color(0.86, 0.50, 0.14), Color(0.76, 0.70, 0.20)][rng.randi_range(0, 2)]
	var n: int = maxi(2, int(w / 4.6))
	for ix: int in range(n):
		for iz: int in range(n):
			if ix == n - 1 and iz == n - 1:
				continue
			var p: Vector3 = Vector3(lerpf(-w * 0.38, w * 0.38, float(ix) / float(n - 1)), 0.05, lerpf(-d * 0.38, d * 0.34, float(iz) / float(n - 1)))
			var h: float = rng.randf_range(3.2, 3.9)
			LB._tree(meshes[0], p, h, leaf.lightened(rng.randf_range(0.0, 0.08)))
			_far_box(meshes, p + Vector3(0.0, h * 0.6, 0.0), Vector3(1.9, h * 0.6, 1.9), leaf, LAWN, 1.0, 0.2)
			if not abandoned:
				for k: int in range(4):
					var a: float = float(k) * 1.57 + rng.randf()
					OPS.add_box(meshes[0], p + Vector3(cos(a) * h * 0.27, h * rng.randf_range(0.48, 0.7), sin(a) * h * 0.27), Vector3(0.22, 0.22, 0.22), fruit, TRIM, 1.0, 0.2)
	_barn(meshes, Vector3(w * 0.33, 0.0, d * 0.33), 3.6, 3.8, 2.6, _faded(Color(0.44, 0.33, 0.23), abandoned))
	_fence(meshes[0], w, d)


## Furnace hall, pipes, chimneys and tanks: the kind of place that needs a wide berth.
static func _heavy_works(meshes: Array[SurfaceTool], w: float, d: float, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	_ground(meshes, w, d, Color(0.31, 0.30, 0.28), STONE)
	var st: SurfaceTool = meshes[0]
	var clad: Color = _faded([Color(0.47, 0.42, 0.37), Color(0.40, 0.44, 0.47), Color(0.52, 0.36, 0.27)][rng.randi_range(0, 2)], abandoned)
	var stripe: Color = _faded([Color(0.72, 0.44, 0.14), Color(0.62, 0.18, 0.13), Color(0.70, 0.62, 0.20)][rng.randi_range(0, 2)], abandoned)
	var big: bool = w >= 22.0
	var hall_h: float = 14.0 if big else 9.0
	var hall: Vector3 = Vector3(w * 0.56, hall_h, d * 0.40)
	var hall_c: Vector3 = Vector3(-w * 0.17, 0.0, -d * 0.20)
	IndustryLandmarks.shed(st, hall_c, hall, clad, stripe)
	_far_box(meshes, hall_c + Vector3(0.0, hall_h * 0.5, 0.0), hall, clad, TRIM, 1.0, seed_f, ROOF)
	# Roof lantern that lets the heat out
	OPS.add_box(st, hall_c + Vector3(0.0, hall_h + 1.0, 0.0), Vector3(hall.x * 0.8, 1.8, hall.z * 0.28), clad.darkened(0.2), TRIM, 1.0, seed_f, ROOF)
	var low: Vector3 = Vector3(w * 0.56, hall_h * 0.5, d * 0.26)
	var low_c: Vector3 = Vector3(-w * 0.17, 0.0, d * 0.14)
	IndustryLandmarks.shed(st, low_c, low, clad.darkened(0.12), stripe)
	_far_box(meshes, low_c + Vector3(0.0, low.y * 0.5, 0.0), low, clad.darkened(0.12), TRIM, 1.0, seed_f, ROOF)
	for i: int in range(3 if big else 2):
		OPS.add_box(st, low_c + Vector3((float(i) - (1.0 if big else 0.5)) * w * 0.17, 1.9, low.z * 0.5 + 0.06), Vector3(w * 0.12, 3.6, 0.14), LB.DARK, TRIM, 1.0, seed_f)
	var stacks: int = 3 if w >= 30.0 else (2 if big else 1)
	for i: int in range(stacks):
		var p: Vector3 = Vector3(w * (0.20 + 0.11 * float(i)), 0.0, -d * 0.36)
		var h: float = (30.0 if big else 19.0) - float(i) * 3.0
		IndustryLandmarks.chimney(st, p, 1.25 if big else 0.85, h, stripe)
		_far_box(meshes, p + Vector3(0.0, h * 0.5, 0.0), Vector3(1.9, h, 1.9), Color(0.68, 0.65, 0.60), STONE, 1.0, seed_f)
		LB.add_beam(st, Vector3(hall_c.x + hall.x * 0.5, hall_h * 0.7, p.z + 1.0), p + Vector3(0.0, hall_h * 0.7, 0.0), 0.9, LB.STEEL)
	var tanks: int = 2 if big else 1
	for i: int in range(tanks):
		var r: float = w * 0.105
		var tc: Vector3 = Vector3(w * 0.33, 0.0, d * (0.04 + 0.27 * float(i)))
		IndustryLandmarks.tank(st, tc, r, 5.0, Color(0.66, 0.65, 0.61))
		_far_box(meshes, tc + Vector3(0.0, 2.5, 0.0), Vector3(r * 1.7, 5.0, r * 1.7), Color(0.66, 0.65, 0.61), TRIM, 1.0, seed_f)
	# Slanted conveyor and a heap of ore or coal
	if big:
		LB.add_frustum(st, Vector3(-w * 0.30, 0.05, d * 0.38), 3.2, 0.5, 2.4, 11, Color(0.20, 0.18, 0.17), STONE)
		LB.add_beam(st, Vector3(-w * 0.26, 2.0, d * 0.36), Vector3(-w * 0.05, hall_h * 0.9, -d * 0.04), 1.1, stripe.darkened(0.2))
	if not abandoned:
		LB._vehicle(st, Vector3(w * 0.06, 0.1, d * 0.38), 6.4, 2.4, 2.8, stripe, LB.WHITE, Color(1.0, 0.6, 0.2))


## Low glass laboratories round a garden, with solar roofs.
static func _tech_campus(meshes: Array[SurfaceTool], w: float, d: float, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	_ground(meshes, w, d, _faded(LB.GRASS.lightened(0.05), abandoned), LAWN)
	var st: SurfaceTool = meshes[0]
	var glass: Color = _faded(OPS.glass_tint if OPS.glass_tint.a > 0.0 else Color(0.36, 0.54, 0.62), abandoned)
	var white: Color = _faded(Color(0.86, 0.87, 0.86), abandoned)
	var accent: Color = [Color(0.12, 0.52, 0.52), Color(0.80, 0.42, 0.14), Color(0.28, 0.42, 0.72)][rng.randi_range(0, 2)]
	OPS.add_flat_slab(st, Vector3(0.0, 0.13, d * 0.30), w * 0.9, d * 0.26, Color(0.62, 0.61, 0.58), STONE, 1.0, seed_f)
	var tall: float = 11.0 if w < 30.0 else 18.0
	var blocks: Array[Array] = [
		[Vector3(-w * 0.22, 0.0, -d * 0.20), Vector3(w * 0.46, tall, d * 0.40)],
		[Vector3(w * 0.26, 0.0, -d * 0.10), Vector3(w * 0.34, 7.4, d * 0.58)],
	]
	for i: int in range(blocks.size()):
		var c: Vector3 = blocks[i][0] as Vector3
		var sz: Vector3 = blocks[i][1] as Vector3
		OPS.add_box(st, c + Vector3(0.0, sz.y * 0.5, 0.0), sz, glass, GLASS, 0.85, seed_f + float(i) * 0.1, ROOF)
		_far_box(meshes, c + Vector3(0.0, sz.y * 0.5, 0.0), sz, glass, GLASS, 0.85, seed_f, ROOF)
		# White floor bands wrap the glass
		var levels: int = roundi(sz.y / 3.6)
		for l: int in range(levels + 1):
			OPS.add_box(st, c + Vector3(0.0, float(l) * sz.y / float(levels), 0.0), Vector3(sz.x + 0.5, 0.42, sz.z + 0.5), white, TRIM, 1.0, seed_f, ROOF)
		OPS.add_box(st, c + Vector3(sz.x * 0.5 - 0.8, sz.y * 0.5 + 0.6, sz.z * 0.5 + 0.12), Vector3(1.8, sz.y + 1.2, 0.5), accent, TRIM, 1.0, seed_f)
		var panels: int = maxi(2, int(sz.x / 3.4))
		for k: int in range(panels):
			var px: float = c.x + lerpf(-0.4, 0.4, float(k) / float(panels - 1)) * sz.x
			OPS.add_box(st, Vector3(px, sz.y + 0.75, c.z - sz.z * 0.12), Vector3(1.9, 0.12, sz.z * 0.5), Color(0.08, 0.14, 0.28), TRIM, 1.0, seed_f)
	# Dome for the clean room, only where there is space for it
	if w >= 30.0:
		var p: Vector3 = Vector3(-w * 0.24, 0.0, d * 0.20)
		LB.add_frustum(st, p, 4.4, 4.4, 2.2, 16, white, TRIM, false)
		for k: int in range(4):
			var a0: float = float(k) / 4.0 * PI * 0.5
			var a1: float = float(k + 1) / 4.0 * PI * 0.5
			LB.add_frustum(st, p + Vector3(0.0, 2.2 + sin(a0) * 3.4, 0.0), cos(a0) * 4.4, cos(a1) * 4.4, (sin(a1) - sin(a0)) * 3.4, 16, white.darkened(0.04 * float(k % 2)), TRIM, k == 3)
		_far_box(meshes, p + Vector3(0.0, 2.6, 0.0), Vector3(7.0, 5.2, 7.0), white, TRIM, 1.0, seed_f)
	CivicLandmarks.tree_row(st, Vector3(-w * 0.44, 0.05, d * 0.45), Vector3(w * 0.44, 0.05, d * 0.45), maxi(3, int(w / 5.0)), 4.2)
	if not abandoned:
		for k: int in range(3):
			OPS.add_mini_car(st, Vector3(w * (0.10 + 0.12 * float(k)), 0.12, d * 0.33), BuildingLotBuilder.CAR_COLORS[(k * 2 + int(seed_f * 10.0)) % 6], seed_f)
		OPS.add_box(st, Vector3(0.02 * w, 1.3, d * 0.42), Vector3(3.4, 1.5, 0.3), accent.lightened(0.15), SIGN, 1.0, seed_f)


## Slim tower with a balcony on every floor and a garden on the roof of its base.
static func _condo_tower(meshes: Array[SurfaceTool], w: float, d: float, floors: int, rng: RandomNumberGenerator, seed_f: float, abandoned: bool) -> void:
	var st: SurfaceTool = meshes[0]
	BuildingLotBuilder.add_office_plaza(st, w, d, seed_f)
	for i: int in [1, 2]:
		LB._slab(meshes[i], w, d, Color(0.56, 0.54, 0.50), STONE)
	var h: float = float(floors) * 3.3
	var white: Color = _faded([Color(0.84, 0.82, 0.77), Color(0.72, 0.70, 0.66), Color(0.80, 0.72, 0.62), Color(0.58, 0.61, 0.64)][rng.randi_range(0, 3)], abandoned)
	var glass: Color = _faded(OPS.glass_tint if OPS.glass_tint.a > 0.0 else Color(0.40, 0.52, 0.58), abandoned)
	var base_h: float = 6.6
	OPS.add_box(st, Vector3(0.0, base_h * 0.5, -d * 0.03), Vector3(w * 0.84, base_h, d * 0.80), white.darkened(0.12), STONE, 0.45, seed_f, ROOF)
	OPS.add_box(st, Vector3(0.0, base_h + 0.15, -d * 0.03), Vector3(w * 0.80, 0.3, d * 0.76), Color(0.26, 0.36, 0.15), LAWN, 0.45, seed_f)
	var tw: float = w * rng.randf_range(0.50, 0.60)
	var td: float = d * rng.randf_range(0.46, 0.56)
	var c: Vector3 = Vector3(0.0, 0.0, -d * 0.06)
	OPS.add_box(st, c + Vector3(0.0, base_h + (h - base_h) * 0.5, 0.0), Vector3(tw, h - base_h, td), glass, GLASS, 0.45, seed_f, ROOF)
	# Solid core that rises above the flats
	OPS.add_box(st, c + Vector3(0.0, base_h + (h - base_h) * 0.5 + 1.6, 0.0), Vector3(tw * 0.34, h - base_h + 3.2, td + 1.0), white, STONE, 1.0, seed_f, ROOF)
	var levels: int = maxi(2, int((h - base_h) / 3.3))
	for l: int in range(levels + 1):
		var y: float = base_h + float(l) * (h - base_h) / float(levels)
		OPS.add_box(st, c + Vector3(0.0, y, 0.0), Vector3(tw + 2.6, 0.26, td + 1.2), white, TRIM, 1.0, seed_f, TRIM)
		if l < levels:
			for s: float in [-1.0, 1.0]:
				OPS.add_box(st, c + Vector3(s * (tw * 0.5 + 1.25), y + 0.62, 0.0), Vector3(0.08, 1.0, td + 1.1), glass.darkened(0.2), TRIM, 1.0, seed_f)
	OPS.add_hvac_unit(st, c + Vector3(tw * 0.32, h + 0.1, 0.0), seed_f, 1.0)
	CivicLandmarks.tree_row(st, Vector3(-w * 0.36, base_h + 0.2, d * 0.30), Vector3(w * 0.36, base_h + 0.2, d * 0.30), 4, 3.0)
	_far_box(meshes, Vector3(0.0, base_h * 0.5, -d * 0.03), Vector3(w * 0.84, base_h, d * 0.80), white.darkened(0.12), STONE, 0.45, seed_f, ROOF)
	_far_box(meshes, c + Vector3(0.0, base_h + (h - base_h) * 0.5, 0.0), Vector3(tw + 1.6, h - base_h, td + 0.8), glass, GLASS, 0.45, seed_f, ROOF)
	_far_box(meshes, c + Vector3(0.0, base_h + (h - base_h) * 0.5 + 1.6, 0.0), Vector3(tw * 0.34, h - base_h + 3.2, td + 1.4), white, STONE, 1.0, seed_f, ROOF)
