class_name LandmarkBuilder
extends RefCounted
## Builds original procedural meshes for civic services, parks, utilities and power poles. +Z is the street front, units are meters.

const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")
const TRIM: float = OPS.MAT_TRIM
const STONE: float = OPS.MAT_STONE
const BRICK: float = OPS.MAT_BRICK
const LAWN: float = OPS.MAT_LAWN
const ROOF: float = OPS.MAT_ROOF
const GLASS: float = OPS.MAT_GLASS
const SIGN: float = OPS.MAT_SIGN

const CONCRETE: Color = Color(0.60, 0.59, 0.56)
const ASPHALT: Color = Color(0.31, 0.31, 0.32)
const GRASS: Color = Color(0.27, 0.35, 0.14)
const STEEL: Color = Color(0.56, 0.58, 0.60)
const DARK: Color = Color(0.17, 0.18, 0.20)
const WHITE: Color = Color(0.86, 0.85, 0.82)
const LEAF: Color = Color(0.24, 0.36, 0.15)
const PARK_VARIANTS: int = 4

const POLE_HEIGHT: float = 9.0
const PYLON_HEIGHT: float = 17.0
const TURBINE_HUB_HEIGHT: float = 36.0

static var _cache: Dictionary = {}


## Pieces shorter than this can't be made out in the views that use the far models.
const FAR_MIN_PIECE_M: float = 2.2


## The same model for views from further away: round parts have few sides and pieces too small to see are left out.
static func get_far_mesh(def_id: String, size_tiles: Vector2i, ts: float, variant: int = 0) -> ArrayMesh:
	var key: String = "far|%s|%d|%d|%.2f|%d" % [def_id, size_tiles.x, size_tiles.y, ts, variant]
	if not _cache.has(key):
		OPS.rough = true
		var plain: ArrayMesh = _build(def_id, size_tiles, ts, variant)
		OPS.rough = false
		_cache[key] = MeshThinner.thinned(plain, FAR_MIN_PIECE_M)
	return _cache[key] as ArrayMesh


static func get_mesh(def_id: String, size_tiles: Vector2i, ts: float, variant: int = 0) -> ArrayMesh:
	var key: String = "%s|%d|%d|%.2f|%d" % [def_id, size_tiles.x, size_tiles.y, ts, variant]
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var mesh: ArrayMesh = _build(def_id, size_tiles, ts, variant)
	_cache[key] = mesh
	return mesh


static func _build(def_id: String, size_tiles: Vector2i, ts: float, variant: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = float(size_tiles.x) * ts
	var d: float = float(size_tiles.y) * ts
	match def_id:
		"police_station":
			_police(st, w, d)
		"fire_station":
			_fire(st, w, d)
		"casino":
			_casino(st, w, d)
		"casino_resort":
			_casino_resort(st, w, d)
		# The Day Centre uses the existing clinic mesh while its art is on hold.
		"health_clinic", "day_centre":
			_clinic(st, w, d)
		"elementary_school":
			_school(st, w, d)
		# Cemetery grounds reuse the existing park geometry until dedicated art is available.
		"park", "cemetery":
			_park(st, w, d, variant)
		"footpath":
			_footpath(st, w, d)
		"cycle_path":
			_cycle_path(st, w, d)
		"coal_plant":
			_coal_plant(st, w, d)
		"gas_plant":
			_gas_plant(st, w, d)
		"wind_turbine":
			_wind_turbine(st, w, d)
		"water_tower":
			_water_tower(st, w, d)
		"water_pump":
			_water_pump(st, w, d)
		"wood_pole":
			_wood_pole(st, variant)
		"steel_pylon":
			_steel_pylon(st)
		"turbine_rotor":
			_turbine_rotor(st)
		_:
			if not CivicLandmarks.build(st, def_id, w, d) and not IndustryLandmarks.build(st, def_id, w, d) and not SpecialLandmarks.build(st, def_id, w, d) and not FutureLandmarks.build(st, def_id, w, d, variant) and not WonderLandmarks.build(st, def_id, w, d) and not ExtensionModels.build(st, def_id, w, d) and not ResourceModels.build(st, def_id, w, d):
				_fallback(st, w, d)
	SiteDressing.dress(st, def_id, w, d)
	return st.commit()


## Local-space chimney mouths, used to place smoke.
static func get_chimney_tops(def_id: String, size_tiles: Vector2i, ts: float) -> Array[Vector3]:
	var w: float = float(size_tiles.x) * ts
	var d: float = float(size_tiles.y) * ts
	if def_id == "coal_plant":
		return [Vector3(-w * 0.30, 34.5, -d * 0.30), Vector3(0.0, 34.5, -d * 0.30)]
	if def_id == "gas_plant":
		return [Vector3(-w * 0.22, 17.2, -d * 0.26), Vector3(w * 0.12, 17.2, -d * 0.26)]
	if def_id == "steel_mill":
		return [Vector3(-w * 0.26 - 5.0, 17.0, -d * 0.18), Vector3(-w * 0.26 + 5.0, 23.0, -d * 0.18)]
	return IndustryLandmarks.chimney_tops(def_id, w, d)


## Tapered vertical cylinder. radius_top may be 0 for a cone.
static func add_frustum(st: SurfaceTool, base: Vector3, r0: float, r1: float, height: float, sides: int, col: Color, mat_id: float, cap: bool = true) -> void:
	var uv2: Vector2 = Vector2(1.0, 0.37)
	var c: Color = Color(col.r, col.g, col.b, mat_id)
	var slope: float = (r0 - r1) / maxf(0.01, height)
	if OPS.rough:
		sides = mini(sides, 6)
	for i: int in range(sides):
		var a0: float = float(i) / float(sides) * TAU
		var a1: float = float(i + 1) / float(sides) * TAU
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var top: Vector3 = base + Vector3(0.0, height, 0.0)
		var n0: Vector3 = Vector3(d0.x, slope, d0.z).normalized()
		var n1: Vector3 = Vector3(d1.x, slope, d1.z).normalized()
		var u0: float = a0 * r0
		var u1: float = a1 * r0
		if r1 > 0.0:
			_vert(st, base + d1 * r0, n1, Vector2(u1, base.y), c, uv2)
			_vert(st, top + d1 * r1, n1, Vector2(u1, top.y), c, uv2)
			_vert(st, top + d0 * r1, n0, Vector2(u0, top.y), c, uv2)
		if r0 > 0.0:
			_vert(st, base + d1 * r0, n1, Vector2(u1, base.y), c, uv2)
			_vert(st, top + d0 * r1, n0, Vector2(u0, top.y), c, uv2)
			_vert(st, base + d0 * r0, n0, Vector2(u0, base.y), c, uv2)
		if cap and r1 > 0.01:
			_vert(st, top, Vector3.UP, Vector2.ZERO, c, uv2)
			_vert(st, top + d0 * r1, Vector3.UP, Vector2(d0.x, d0.z) * r1, c, uv2)
			_vert(st, top + d1 * r1, Vector3.UP, Vector2(d1.x, d1.z) * r1, c, uv2)


## Square-section bar between any two points, for girders, braces, conveyors and pipes.
static func add_beam(st: SurfaceTool, a: Vector3, b: Vector3, thick: float, col: Color, mat_id: float = TRIM) -> void:
	var dir: Vector3 = (b - a).normalized()
	var ref: Vector3 = Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var u: Vector3 = dir.cross(ref).normalized() * thick * 0.5
	var v: Vector3 = u.normalized().cross(dir).normalized() * thick * 0.5
	var c: Color = Color(col.r, col.g, col.b, mat_id)
	var uv2: Vector2 = Vector2(1.0, 0.37)
	var corners: Array[Vector3] = [u + v, u - v, -u - v, -u + v]
	for i: int in range(4):
		var p: Vector3 = corners[i]
		var q: Vector3 = corners[(i + 1) % 4]
		var n: Vector3 = (p + q).normalized()
		var tri: Array[Vector3] = [a + p, b + p, b + q, a + p, b + q, a + q]
		# Godot front faces wind clockwise: flip if this ordering points inward.
		if (tri[1] - tri[0]).cross(tri[2] - tri[0]).dot(n) > 0.0:
			tri = [a + p, b + q, b + p, a + p, a + q, b + q]
		for pt: Vector3 in tri:
			_vert(st, pt, n, Vector2(pt.x + pt.z, pt.y), c, uv2)


static func _vert(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2, c: Color, uv2: Vector2) -> void:
	st.set_color(c)
	st.set_uv(uv)
	st.set_uv2(uv2)
	st.set_normal(n)
	st.add_vertex(p)


static func _slab(st: SurfaceTool, w: float, d: float, col: Color, mat_id: float) -> void:
	# A thin box, not a floating sheet, so lots on gentle slopes still meet the ground.
	OPS.add_box(st, Vector3(0.0, -0.45, 0.0), Vector3(w - 0.1, 1.1, d - 0.1), col, mat_id, 1.0, 0.2)


static func _stall_lines(st: SurfaceTool, x0: float, x1: float, z: float, depth: float, count: int) -> void:
	for i: int in range(count + 1):
		var x: float = lerpf(x0, x1, float(i) / float(count))
		OPS.add_flat_slab(st, Vector3(x, 0.125, z), 0.12, depth, WHITE, TRIM, 1.0, 0.1)


static func _flagpole(st: SurfaceTool, p: Vector3, col: Color) -> void:
	add_frustum(st, p, 0.09, 0.05, 8.5, 6, STEEL, TRIM)
	OPS.add_box(st, p + Vector3(0.95, 7.7, 0.0), Vector3(1.8, 1.1, 0.05), col, TRIM, 1.0, 0.1)


static func _vehicle(st: SurfaceTool, p: Vector3, length: float, width: float, height: float, body: Color, stripe: Color, beacon: Color) -> void:
	# Cab at +Z. Works for patrol cars, ambulances and fire engines.
	OPS.add_box(st, p + Vector3(0.0, height * 0.36 + 0.2, 0.0), Vector3(width, height * 0.5, length), body, TRIM, 1.0, 0.3)
	OPS.add_box(st, p + Vector3(0.0, height * 0.40 + 0.2, 0.0), Vector3(width + 0.03, 0.18, length * 0.92), stripe, TRIM, 1.0, 0.3)
	var cabin_len: float = length * (0.52 if height < 1.7 else 0.96)
	var cabin_z: float = -length * 0.06 if height < 1.7 else 0.0
	OPS.add_box(st, p + Vector3(0.0, height * 0.78 + 0.2, cabin_z), Vector3(width * 0.88, height * 0.40, cabin_len), DARK if height < 1.7 else body, TRIM, 1.0, 0.3)
	OPS.add_box(st, p + Vector3(0.0, height + 0.26, cabin_z + (0.0 if height < 1.7 else length * 0.34)), Vector3(width * 0.6, 0.14, 0.3), beacon, SIGN, 1.0, 0.3)
	if height >= 1.7:
		OPS.add_box(st, p + Vector3(0.0, height * 0.74 + 0.2, length * 0.5), Vector3(width * 0.84, height * 0.30, 0.06), DARK, TRIM, 1.0, 0.3)
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.31, 0.31]:
			OPS.add_box(st, p + Vector3(sx * width, 0.32, sz * length), Vector3(0.22, 0.62, 0.62), Color(0.09, 0.09, 0.10), TRIM, 1.0, 0.3)


static func _bench(st: SurfaceTool, p: Vector3) -> void:
	var wood: Color = Color(0.45, 0.31, 0.19)
	OPS.add_box(st, p + Vector3(0.0, 0.45, 0.0), Vector3(1.6, 0.08, 0.45), wood, TRIM, 1.0, 0.1)
	OPS.add_box(st, p + Vector3(0.0, 0.78, -0.22), Vector3(1.6, 0.36, 0.06), wood, TRIM, 1.0, 0.1)
	for sx: float in [-0.65, 0.65]:
		OPS.add_box(st, p + Vector3(sx, 0.22, 0.0), Vector3(0.08, 0.44, 0.4), DARK, TRIM, 1.0, 0.1)


static func _tree(st: SurfaceTool, p: Vector3, h: float, col: Color = LEAF) -> void:
	if OPS.rough:
		OPS.add_gem(st, p + Vector3(0.0, h * 0.55, 0.0), h * 0.36, h * 0.38, col, LAWN, 0.37)
		return
	add_frustum(st, p, h * 0.045, h * 0.025, h * 0.45, 6, Color(0.31, 0.23, 0.16), TRIM, false)
	var blobs: Array[Vector4] = [Vector4(0.0, 0.62, 0.0, 0.27), Vector4(0.15, 0.52, 0.07, 0.20), Vector4(-0.13, 0.54, -0.10, 0.20), Vector4(0.02, 0.50, 0.16, 0.18)]
	for i: int in range(blobs.size()):
		var b: Vector4 = blobs[i]
		_blob(st, p + Vector3(b.x, b.y, b.z) * h, b.w * h, col.darkened(0.05 * float(i)), LAWN)


static func _blob(st: SurfaceTool, c: Vector3, r: float, col: Color, mat_id: float) -> void:
	add_frustum(st, c + Vector3(0.0, -r * 0.8, 0.0), r * 0.55, r * 0.98, r * 0.6, 8, col.darkened(0.12), mat_id, false)
	add_frustum(st, c + Vector3(0.0, -r * 0.2, 0.0), r * 0.98, r * 0.80, r * 0.6, 8, col, mat_id, false)
	add_frustum(st, c + Vector3(0.0, r * 0.4, 0.0), r * 0.80, r * 0.25, r * 0.5, 8, col.lightened(0.05), mat_id, true)


static func _police(st: SurfaceTool, w: float, d: float) -> void:
	var blue: Color = Color(0.13, 0.25, 0.52)
	_slab(st, w, d, CONCRETE, STONE)
	OPS.add_flat_slab(st, Vector3(0.0, 0.115, d * 0.28), w - 0.4, d * 0.40, ASPHALT, STONE, 1.0, 0.2)
	var bz: float = -d * 0.20
	OPS.add_box(st, Vector3(0.0, 0.5, bz), Vector3(w * 0.90, 1.0, d * 0.50), Color(0.44, 0.43, 0.41), STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 4.0, bz), Vector3(w * 0.88, 7.4, d * 0.48), Color(0.66, 0.62, 0.55), STONE, 0.85, 0.61, ROOF)
	OPS.add_box(st, Vector3(0.0, 4.05, bz), Vector3(w * 0.885, 0.45, d * 0.485), blue, TRIM, 1.0, 0.2)
	OPS.add_parapet_roof(st, Vector3(0.0, 7.7, bz), w * 0.88, d * 0.48, Color(0.35, 0.35, 0.34), Color(0.50, 0.48, 0.44), 0.8, 1.0, 0.2)
	OPS.add_hvac_unit(st, Vector3(w * 0.22, 7.9, bz - 0.8), 0.3, 1.0)
	var fz: float = bz + d * 0.24
	OPS.add_box(st, Vector3(0.0, 1.7, fz + 0.1), Vector3(3.4, 3.2, 0.3), DARK, GLASS, 0.5, 0.4)
	OPS.add_box(st, Vector3(0.0, 3.55, fz + 0.9), Vector3(4.6, 0.32, 1.9), blue, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 5.9, fz + 0.08), Vector3(4.4, 1.0, 0.16), Color(0.30, 0.48, 0.90), SIGN, 1.0, 0.2)
	for sx: float in [-2.0, 2.0]:
		OPS.add_box(st, Vector3(sx, 1.75, fz + 1.7), Vector3(0.2, 3.4, 0.2), STEEL, TRIM, 1.0, 0.2)
	add_frustum(st, Vector3(-w * 0.30, 7.9, bz), 0.16, 0.05, 7.0, 5, STEEL, TRIM)
	OPS.add_box(st, Vector3(-w * 0.30, 14.9, bz), Vector3(0.24, 0.24, 0.24), Color(0.95, 0.2, 0.15), SIGN, 1.0, 0.2)
	_stall_lines(st, -w * 0.45, -w * 0.10, d * 0.31, 4.4, 2)
	_stall_lines(st, w * 0.10, w * 0.45, d * 0.31, 4.4, 2)
	_vehicle(st, Vector3(-w * 0.365, 0.1, d * 0.31), 4.4, 1.8, 1.4, WHITE, blue, Color(0.35, 0.55, 1.0))
	_vehicle(st, Vector3(w * 0.19, 0.1, d * 0.31), 4.4, 1.8, 1.4, WHITE, blue, Color(0.35, 0.55, 1.0))
	_flagpole(st, Vector3(w * 0.42, 0.1, d * 0.06), blue)


static func _fire(st: SurfaceTool, w: float, d: float) -> void:
	var red: Color = Color(0.66, 0.13, 0.10)
	var brick: Color = Color(0.56, 0.27, 0.19)
	_slab(st, w, d, CONCRETE, STONE)
	var bz: float = -d * 0.18
	var bw: float = w * 0.72
	var bx: float = w * 0.10
	OPS.add_box(st, Vector3(bx, 3.7, bz), Vector3(bw, 7.4, d * 0.56), brick, BRICK, 1.0, 0.3, ROOF)
	OPS.add_parapet_roof(st, Vector3(bx, 7.4, bz), bw, d * 0.56, Color(0.35, 0.34, 0.33), WHITE.darkened(0.1), 0.7, 1.0, 0.3)
	OPS.add_hvac_unit(st, Vector3(bx + 2.0, 7.6, bz - 1.5), 0.3, 1.0)
	var fz: float = bz + d * 0.28
	OPS.add_box(st, Vector3(bx, 4.75, fz + 0.06), Vector3(bw + 0.1, 0.3, 0.22), WHITE, TRIM, 1.0, 0.3)
	for i: int in range(3):
		var dx: float = bx + (float(i) - 1.0) * bw * 0.32
		OPS.add_box(st, Vector3(dx, 2.05, fz + 0.03), Vector3(bw * 0.29, 4.0, 0.12), WHITE, TRIM, 1.0, 0.3)
		OPS.add_box(st, Vector3(dx, 1.95, fz + 0.09), Vector3(bw * 0.25, 3.7, 0.10), red, TRIM, 1.0, 0.3)
		OPS.add_box(st, Vector3(dx, 2.7, fz + 0.15), Vector3(bw * 0.21, 0.5, 0.05), DARK, TRIM, 1.0, 0.3)
		OPS.add_box(st, Vector3(dx, 6.0, fz + 0.04), Vector3(1.7, 1.4, 0.10), WHITE, TRIM, 1.0, 0.3)
		OPS.add_box(st, Vector3(dx, 6.0, fz + 0.10), Vector3(1.4, 1.1, 0.06), Color(0.16, 0.21, 0.27), TRIM, 1.0, 0.3)
	# Hose-drying tower
	var tx: float = -w * 0.36
	OPS.add_box(st, Vector3(tx, 6.5, bz - 0.6), Vector3(3.4, 13.0, 3.6), brick.darkened(0.06), BRICK, 1.0, 0.5, ROOF)
	OPS.add_box(st, Vector3(tx, 11.4, bz - 0.6), Vector3(3.5, 1.6, 3.7), Color(0.20, 0.22, 0.24), TRIM, 1.0, 0.5)
	OPS.add_hip_roof(st, Vector3(tx, 13.0, bz - 0.6), 3.4, 3.6, 1.7, Color(0.33, 0.34, 0.36), 1.0, 0.5, 0.35)
	OPS.add_box(st, Vector3(tx, 8.2, bz + 1.24), Vector3(1.9, 1.9, 0.12), Color(0.95, 0.30, 0.20), SIGN, 1.0, 0.5)
	_vehicle(st, Vector3(bx, 0.1, d * 0.30), 7.0, 2.4, 2.8, red, WHITE, Color(1.0, 0.35, 0.25))
	add_beam(st, Vector3(bx, 3.35, d * 0.30 - 3.2), Vector3(bx, 3.35, d * 0.30 + 2.2), 0.28, STEEL)
	_flagpole(st, Vector3(-w * 0.42, 0.1, d * 0.34), red)


static func _casino(st: SurfaceTool, w: float, d: float) -> void:
	var neon: Color = Color(0.95, 0.2, 0.15)
	_slab(st, w, d, CONCRETE, STONE)
	var bz: float = -d * 0.16
	OPS.add_box(st, Vector3(0.0, 4.2, bz), Vector3(w * 0.82, 6.8, d * 0.82), Color(0.78, 0.72, 0.62), STONE, 1.0, 0.3, ROOF)
	OPS.add_parapet_roof(st, Vector3(0.0, 7.4, bz), w * 0.82, d * 0.82, Color(0.22, 0.22, 0.24), WHITE.darkened(0.1), 0.7, 1.0, 0.3)
	OPS.add_box(st, Vector3(0.0, 7.7, bz), Vector3(w * 0.5, 0.35, d * 0.30), neon, SIGN, 1.0, 0.2)


static func _casino_resort(st: SurfaceTool, w: float, d: float) -> void:
	var neon: Color = Color(0.95, 0.2, 0.15)
	_slab(st, w, d, CONCRETE, STONE)
	var bz: float = -d * 0.14
	OPS.add_box(st, Vector3(0.0, 5.2, bz), Vector3(w * 0.90, 9.0, d * 0.90), Color(0.80, 0.75, 0.65), STONE, 1.0, 0.3, ROOF)
	OPS.add_parapet_roof(st, Vector3(0.0, 9.6, bz), w * 0.90, d * 0.90, Color(0.20, 0.20, 0.22), WHITE.darkened(0.1), 0.7, 1.0, 0.3)
	OPS.add_box(st, Vector3(0.0, 10.2, bz), Vector3(w * 0.55, 0.4, d * 0.28), neon, SIGN, 1.0, 0.2)


static func _clinic(st: SurfaceTool, w: float, d: float) -> void:
	var wall: Color = Color(0.82, 0.81, 0.77)
	var cross: Color = Color(0.90, 0.16, 0.15)
	_slab(st, w, d, CONCRETE, STONE)
	OPS.add_flat_slab(st, Vector3(w * 0.27, 0.115, d * 0.26), w * 0.40, d * 0.46, ASPHALT, STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(-w * 0.10, 5.5, -d * 0.18), Vector3(w * 0.68, 10.8, d * 0.54), wall, 0.0, 0.85, 0.44, ROOF)
	OPS.add_parapet_roof(st, Vector3(-w * 0.10, 10.9, -d * 0.18), w * 0.68, d * 0.54, Color(0.45, 0.45, 0.43), Color(0.32, 0.52, 0.55), 0.7, 1.0, 0.2)
	OPS.add_box(st, Vector3(w * 0.36, 2.3, -d * 0.18), Vector3(w * 0.24, 4.4, d * 0.54), wall.darkened(0.06), 0.0, 1.0, 0.44, ROOF)
	var fz: float = d * 0.09
	OPS.add_box(st, Vector3(-w * 0.10, 1.9, fz + 0.5), Vector3(5.2, 3.6, 1.2), DARK, GLASS, 0.5, 0.4, ROOF)
	OPS.add_box(st, Vector3(-w * 0.10, 8.6, fz + 0.12), Vector3(2.9, 2.9, 0.16), WHITE, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(-w * 0.10, 8.6, fz + 0.24), Vector3(0.7, 2.2, 0.12), cross, SIGN, 1.0, 0.2)
	OPS.add_box(st, Vector3(-w * 0.10, 8.6, fz + 0.24), Vector3(2.2, 0.7, 0.12), cross, SIGN, 1.0, 0.2)
	# Ambulance bay
	OPS.add_box(st, Vector3(w * 0.31, 3.7, d * 0.18), Vector3(w * 0.34, 0.3, d * 0.24), Color(0.32, 0.52, 0.55), TRIM, 1.0, 0.2)
	for sx: float in [0.17, 0.45]:
		OPS.add_box(st, Vector3(w * sx, 1.85, d * 0.28), Vector3(0.24, 3.6, 0.24), STEEL, TRIM, 1.0, 0.2)
	_vehicle(st, Vector3(w * 0.31, 0.1, d * 0.27), 5.2, 2.0, 2.3, WHITE, cross, Color(1.0, 0.3, 0.25))
	# Rooftop helipad
	OPS.add_oct_prism(st, Vector3(-w * 0.10, 11.0, -d * 0.18), 2.7, 0.35, 12, Color(0.36, 0.40, 0.42), TRIM, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(-w * 0.10 - 0.8, 11.37, -d * 0.18), 0.35, 2.4, WHITE, TRIM, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(-w * 0.10 + 0.8, 11.37, -d * 0.18), 0.35, 2.4, WHITE, TRIM, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(-w * 0.10, 11.37, -d * 0.18), 1.5, 0.35, WHITE, TRIM, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(-w * 0.34, 0.12, d * 0.34), w * 0.26, d * 0.24, GRASS, LAWN, 1.0, 0.2)
	_tree(st, Vector3(-w * 0.34, 0.1, d * 0.34), 4.6)


static func _school(st: SurfaceTool, w: float, d: float) -> void:
	var brick: Color = Color(0.62, 0.36, 0.24)
	_slab(st, w, d, GRASS, LAWN)
	OPS.add_flat_slab(st, Vector3(0.0, 0.12, d * 0.22), 2.6, d * 0.54, CONCRETE, STONE, 1.0, 0.2)
	var bz: float = -d * 0.24
	OPS.add_box(st, Vector3(0.0, 3.1, bz), Vector3(w * 0.92, 6.2, d * 0.38), brick, BRICK, 0.0, 0.52)
	OPS.add_gable_roof(st, Vector3(0.0, 6.2, bz), w * 0.92, d * 0.38, 2.5, Color(0.30, 0.38, 0.36), brick, TRIM, 1.0, 0.3, 0.45)
	# Entrance block with clock tower
	var ez: float = bz + d * 0.20
	OPS.add_box(st, Vector3(0.0, 4.4, ez), Vector3(3.8, 8.8, 2.8), brick.lightened(0.05), BRICK, 1.0, 0.3)
	OPS.add_hip_roof(st, Vector3(0.0, 8.8, ez), 3.8, 2.8, 2.2, Color(0.30, 0.38, 0.36), 1.0, 0.3, 0.35)
	OPS.add_box(st, Vector3(0.0, 7.2, ez + 1.45), Vector3(1.6, 1.6, 0.12), Color(0.96, 0.92, 0.80), SIGN, 1.0, 0.3)
	OPS.add_box(st, Vector3(0.0, 7.45, ez + 1.53), Vector3(0.10, 0.6, 0.04), DARK, TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(0.22, 7.2, ez + 1.53), Vector3(0.45, 0.10, 0.04), DARK, TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(0.0, 1.5, ez + 1.42), Vector3(2.0, 2.8, 0.14), Color(0.22, 0.34, 0.44), TRIM, 1.0, 0.3)
	_play_set(st, Vector3(w * 0.29, 0.1, d * 0.26))
	_swings(st, Vector3(-w * 0.29, 0.1, d * 0.30))
	_flagpole(st, Vector3(2.1, 0.1, d * 0.40), Color(0.80, 0.58, 0.16))
	for sx: float in [-1.0, 1.0]:
		for i: int in range(3):
			var px: float = sx * (w * 0.14 + float(i) * w * 0.15)
			OPS.add_box(st, Vector3(px, 0.6, d * 0.47), Vector3(w * 0.13, 0.10, 0.06), WHITE, TRIM, 1.0, 0.2)
			OPS.add_box(st, Vector3(px, 0.5, d * 0.47), Vector3(0.10, 1.0, 0.10), WHITE, TRIM, 1.0, 0.2)


static func _play_set(st: SurfaceTool, p: Vector3) -> void:
	OPS.add_flat_slab(st, p + Vector3(0.0, 0.04, 0.0), 5.2, 4.6, Color(0.70, 0.56, 0.36), STONE, 1.0, 0.2)
	var blue: Color = Color(0.16, 0.40, 0.68)
	var yellow: Color = Color(0.86, 0.66, 0.14)
	var red: Color = Color(0.76, 0.20, 0.15)
	for sx: float in [-0.8, 0.8]:
		for sz: float in [-0.8, 0.8]:
			OPS.add_box(st, p + Vector3(sx, 1.3, sz), Vector3(0.14, 2.6, 0.14), blue, TRIM, 1.0, 0.2)
	OPS.add_box(st, p + Vector3(0.0, 1.35, 0.0), Vector3(1.7, 0.12, 1.7), yellow, TRIM, 1.0, 0.2)
	OPS.add_hip_roof(st, p + Vector3(0.0, 2.6, 0.0), 1.7, 1.7, 0.9, red, 1.0, 0.2, 0.2)
	add_beam(st, p + Vector3(0.85, 1.35, 0.0), p + Vector3(2.4, 0.2, 0.0), 0.55, yellow)
	for i: int in range(4):
		OPS.add_box(st, p + Vector3(-1.0 - float(i) * 0.22, 1.1 - float(i) * 0.3, 0.0), Vector3(0.24, 0.10, 1.0), red, TRIM, 1.0, 0.2)


static func _swings(st: SurfaceTool, p: Vector3) -> void:
	var red: Color = Color(0.76, 0.20, 0.15)
	OPS.add_flat_slab(st, p + Vector3(0.0, 0.04, 0.0), 4.4, 3.2, Color(0.70, 0.56, 0.36), STONE, 1.0, 0.2)
	for sx: float in [-1.7, 1.7]:
		add_beam(st, p + Vector3(sx, 0.0, -0.9), p + Vector3(sx, 2.5, 0.0), 0.12, red)
		add_beam(st, p + Vector3(sx, 0.0, 0.9), p + Vector3(sx, 2.5, 0.0), 0.12, red)
	add_beam(st, p + Vector3(-1.7, 2.5, 0.0), p + Vector3(1.7, 2.5, 0.0), 0.12, red)
	for sx: float in [-0.8, 0.8]:
		OPS.add_box(st, p + Vector3(sx - 0.22, 1.5, 0.0), Vector3(0.03, 1.9, 0.03), DARK, TRIM, 1.0, 0.2)
		OPS.add_box(st, p + Vector3(sx + 0.22, 1.5, 0.0), Vector3(0.03, 1.9, 0.03), DARK, TRIM, 1.0, 0.2)
		OPS.add_box(st, p + Vector3(sx, 0.55, 0.0), Vector3(0.55, 0.06, 0.28), DARK, TRIM, 1.0, 0.2)


static func _park(st: SurfaceTool, w: float, d: float, variant: int) -> void:
	var path: Color = Color(0.68, 0.60, 0.47)
	_slab(st, w, d, GRASS.lightened(0.03), LAWN)
	OPS.add_flat_slab(st, Vector3(0.0, 0.12, 0.0), 1.3, d - 0.1, path, STONE, 1.0, 0.2)
	OPS.add_flat_slab(st, Vector3(0.0, 0.125, 0.0), w - 0.1, 1.3, path, STONE, 1.0, 0.2)
	match posmod(variant, PARK_VARIANTS):
		0: # Fountain
			OPS.add_oct_prism(st, Vector3(0.0, 0.1, 0.0), 1.9, 0.14, 16, path, STONE, 1.0, 0.2)
			OPS.add_oct_prism(st, Vector3(0.0, 0.1, 0.0), 1.35, 0.55, 16, Color(0.66, 0.64, 0.60), STONE, 1.0, 0.2)
			OPS.add_oct_prism(st, Vector3(0.0, 0.2, 0.0), 1.15, 0.47, 16, Color(0.24, 0.50, 0.60), TRIM, 1.0, 0.2)
			add_frustum(st, Vector3(0.0, 0.6, 0.0), 0.20, 0.14, 1.1, 8, Color(0.66, 0.64, 0.60), STONE)
			add_frustum(st, Vector3(0.0, 1.6, 0.0), 0.15, 0.62, 0.25, 12, Color(0.66, 0.64, 0.60), STONE)
			_bench(st, Vector3(-2.6, 0.1, 1.2))
			_bench(st, Vector3(2.6, 0.1, 1.2))
		1: # Pond
			OPS.add_oct_prism(st, Vector3(1.9, 0.0, 1.9), 1.75, 0.17, 14, Color(0.50, 0.48, 0.43), STONE, 1.0, 0.2)
			OPS.add_oct_prism(st, Vector3(1.9, 0.0, 1.9), 1.5, 0.20, 14, Color(0.16, 0.38, 0.46), TRIM, 1.0, 0.2)
			_bench(st, Vector3(-2.2, 0.1, 1.3))
		2: # Playground
			_play_set(st, Vector3(-0.1, 0.12, 0.2))
		3: # Bandstand
			OPS.add_oct_prism(st, Vector3(0.0, 0.1, 0.0), 1.9, 0.45, 8, Color(0.62, 0.60, 0.56), STONE, 1.0, 0.2)
			for i: int in range(8):
				var a: float = (float(i) / 8.0) * TAU
				OPS.add_box(st, Vector3(cos(a) * 1.65, 1.7, sin(a) * 1.65), Vector3(0.12, 2.4, 0.12), WHITE, TRIM, 1.0, 0.2)
			add_frustum(st, Vector3(0.0, 2.9, 0.0), 2.15, 0.2, 1.3, 8, Color(0.30, 0.42, 0.36), TRIM)
	var trees: Array[Vector2] = [Vector2(-0.33, -0.33), Vector2(0.33, -0.33), Vector2(-0.34, 0.34)]
	if posmod(variant, PARK_VARIANTS) != 1:
		trees.append(Vector2(0.34, 0.34))
	for i: int in range(trees.size()):
		_tree(st, Vector3(trees[i].x * w, 0.1, trees[i].y * d), 4.2 + float((i * 7 + variant * 3) % 5) * 0.45, LEAF.lerp(Color(0.34, 0.40, 0.14), float((i + variant) % 3) * 0.3))
	# Flower beds beside the paths
	var beds: Array[Color] = [Color(0.72, 0.24, 0.30), Color(0.82, 0.66, 0.20), Color(0.56, 0.36, 0.64)]
	OPS.add_box(st, Vector3(1.0, 0.2, -d * 0.36), Vector3(0.5, 0.22, 1.7), beds[posmod(variant, 3)], LAWN, 1.0, 0.2)
	OPS.add_box(st, Vector3(-1.0, 0.2, -d * 0.36), Vector3(0.5, 0.22, 1.7), beds[posmod(variant + 1, 3)], LAWN, 1.0, 0.2)


## Paving edge to edge, so that a row of them reads as one wide pavement, with a tree and a bench at the sides.
static func _footpath(st: SurfaceTool, w: float, d: float) -> void:
	_slab(st, w + 0.1, d + 0.1, Color(0.70, 0.66, 0.58), STONE)
	_tree(st, Vector3(-w * 0.34, 0.1, -d * 0.34), 4.0, LEAF)
	_bench(st, Vector3(w * 0.3, 0.1, d * 0.3))


static func _cycle_path(st: SurfaceTool, w: float, d: float) -> void:
	_slab(st, w + 0.1, d + 0.1, GRASS, LAWN)
	OPS.add_flat_slab(st, Vector3(0.0, 0.12, 0.0), w + 0.1, 3.0, Color(0.20, 0.50, 0.45), STONE, 1.0, 0.2) # along the road it faces
	for x: float in [-w * 0.3, w * 0.3]:
		_tree(st, Vector3(x, 0.1, -d * 0.36), 3.2, LEAF)


static func _coal_plant(st: SurfaceTool, w: float, d: float) -> void:
	var clad: Color = Color(0.53, 0.55, 0.56)
	_slab(st, w, d, Color(0.33, 0.32, 0.30), STONE)
	# Boiler house and lower turbine hall
	OPS.add_box(st, Vector3(-w * 0.14, 7.0, -d * 0.02), Vector3(w * 0.50, 14.0, d * 0.34), clad, TRIM, 1.0, 0.3, ROOF)
	OPS.add_box(st, Vector3(-w * 0.14, 4.2, d * 0.27), Vector3(w * 0.62, 8.2, d * 0.28), Color(0.52, 0.32, 0.24), BRICK, 1.0, 0.3, ROOF)
	for i: int in range(5):
		var x: float = -w * 0.14 + (float(i) - 2.0) * w * 0.115
		OPS.add_box(st, Vector3(x, 4.4, d * 0.411), Vector3(w * 0.075, 4.8, 0.12), Color(0.95, 0.74, 0.42), SIGN, 1.0, 0.3)
		OPS.add_box(st, Vector3(x, 4.4, d * 0.414), Vector3(0.10, 4.8, 0.16), DARK, TRIM, 1.0, 0.3)
		OPS.add_box(st, Vector3(-w * 0.14, 2.0 + float(i) * 2.6, -d * 0.02), Vector3(w * 0.505, 0.14, d * 0.345), clad.darkened(0.25), TRIM, 1.0, 0.3)
	OPS.add_box(st, Vector3(-w * 0.14, 15.0, -d * 0.02), Vector3(w * 0.26, 2.0, d * 0.20), clad.darkened(0.12), TRIM, 1.0, 0.3, ROOF)
	for i: int in range(5):
		for y: float in [6.4, 10.6]:
			OPS.add_box(st, Vector3(-w * 0.14 + (float(i) - 2.0) * w * 0.09, y, d * 0.15 + 0.02), Vector3(w * 0.055, 1.5, 0.08), Color(0.20, 0.28, 0.36), GLASS, 0.6, 0.3)
	for sx: float in [-0.30, 0.02]:
		add_frustum(st, Vector3(w * sx, 14.0, d * 0.06), 0.9, 0.9, 1.1, 10, STEEL, TRIM)
		add_frustum(st, Vector3(w * sx, 15.1, d * 0.06), 1.1, 0.3, 0.6, 10, DARK, TRIM)
	# Twin banded chimneys
	for sx: float in [-0.30, 0.0]:
		var p: Vector3 = Vector3(w * sx, 0.0, -d * 0.30)
		add_frustum(st, p, 1.45, 1.10, 25.0, 14, Color(0.70, 0.67, 0.62), STONE)
		add_frustum(st, p + Vector3(0.0, 25.0, 0.0), 1.10, 1.06, 3.0, 14, Color(0.68, 0.18, 0.14), TRIM)
		add_frustum(st, p + Vector3(0.0, 28.0, 0.0), 1.06, 1.02, 3.0, 14, WHITE, TRIM)
		add_frustum(st, p + Vector3(0.0, 31.0, 0.0), 1.02, 0.98, 3.0, 14, Color(0.68, 0.18, 0.14), TRIM)
		add_frustum(st, p + Vector3(0.0, 34.0, 0.0), 1.10, 1.10, 0.5, 14, DARK, TRIM)
		OPS.add_box(st, p + Vector3(0.0, 33.0, 1.05), Vector3(0.24, 0.24, 0.24), Color(1.0, 0.22, 0.16), SIGN, 1.0, 0.3)
	# Coal yard with conveyor up to the boiler house
	add_frustum(st, Vector3(w * 0.32, 0.05, d * 0.22), 3.0, 0.3, 2.9, 12, Color(0.10, 0.10, 0.11), STONE)
	add_frustum(st, Vector3(w * 0.33, 0.05, -d * 0.06), 2.4, 0.3, 2.2, 12, Color(0.12, 0.12, 0.13), STONE)
	add_beam(st, Vector3(w * 0.33, 1.2, d * 0.08), Vector3(w * 0.09, 12.2, d * 0.02), 1.0, Color(0.42, 0.44, 0.45))
	for t: float in [0.3, 0.62]:
		var q: Vector3 = Vector3(w * 0.33, 1.2, d * 0.08).lerp(Vector3(w * 0.09, 12.2, d * 0.02), t)
		add_beam(st, Vector3(q.x - 0.7, 0.0, q.z), q, 0.16, STEEL)
		add_beam(st, Vector3(q.x + 0.7, 0.0, q.z), q, 0.16, STEEL)
	_transformers(st, Vector3(w * 0.32, 0.1, -d * 0.36))


static func _transformers(st: SurfaceTool, p: Vector3) -> void:
	for sx: float in [-1.3, 1.3]:
		OPS.add_box(st, p + Vector3(sx, 0.9, 0.0), Vector3(1.6, 1.7, 1.3), Color(0.40, 0.46, 0.43), TRIM, 1.0, 0.3)
		for k: float in [-0.45, 0.0, 0.45]:
			add_frustum(st, p + Vector3(sx + k, 1.75, 0.0), 0.10, 0.06, 0.8, 6, Color(0.42, 0.24, 0.17), TRIM)


static func _gas_plant(st: SurfaceTool, w: float, d: float) -> void:
	var clad: Color = Color(0.74, 0.76, 0.76)
	_slab(st, w, d, Color(0.46, 0.45, 0.43), STONE)
	IndustryLandmarks.shed(st, Vector3(-w * 0.08, 0.0, d * 0.10), Vector3(w * 0.66, 7.8, d * 0.34), clad, Color(0.18, 0.42, 0.52))
	for sx: float in [-0.22, 0.12]:
		OPS.add_box(st, Vector3(w * sx, 3.4, -d * 0.24), Vector3(3.4, 6.6, 4.0), clad.darkened(0.14), TRIM, 1.0, 0.3)
		add_frustum(st, Vector3(w * sx, 6.6, -d * 0.26), 0.85, 0.80, 10.2, 12, STEEL, TRIM)
		add_frustum(st, Vector3(w * sx, 16.6, -d * 0.26), 0.92, 0.92, 0.5, 12, DARK, TRIM)
	# Spherical gas tanks
	for sz: float in [-0.06, 0.30]:
		var c: Vector3 = Vector3(w * 0.36, 2.6, d * sz)
		_blob(st, c, 1.9, WHITE, TRIM)
		for a: float in [0.0, 1.57, 3.14, 4.71]:
			add_beam(st, c + Vector3(cos(a) * 1.5, -2.5, sin(a) * 1.5), c + Vector3(cos(a) * 1.5, -0.2, sin(a) * 1.5), 0.16, STEEL)
	add_beam(st, Vector3(w * 0.36, 0.6, -d * 0.24), Vector3(w * 0.36, 0.6, d * 0.42), 0.3, Color(0.78, 0.62, 0.18))
	_transformers(st, Vector3(-w * 0.26, 0.1, d * 0.40))


static func _wind_turbine(st: SurfaceTool, w: float, d: float) -> void:
	OPS.add_oct_prism(st, Vector3(0.0, -0.4, 0.0), minf(w, d) * 0.36, 0.7, 14, CONCRETE, STONE, 1.0, 0.2)
	add_frustum(st, Vector3(0.0, 0.2, 0.0), 1.05, 0.52, TURBINE_HUB_HEIGHT - 0.9, 14, WHITE, TRIM)
	OPS.add_box(st, Vector3(0.0, TURBINE_HUB_HEIGHT, -0.4), Vector3(1.5, 1.6, 3.6), WHITE, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, TURBINE_HUB_HEIGHT + 0.95, -1.6), Vector3(0.24, 0.3, 0.24), Color(1.0, 0.22, 0.16), SIGN, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 1.3, 1.06), Vector3(0.8, 2.0, 0.12), STEEL, TRIM, 1.0, 0.2)
	OPS.add_box(st, Vector3(w * 0.32, 0.8, d * 0.22), Vector3(1.1, 1.5, 0.9), Color(0.40, 0.46, 0.43), TRIM, 1.0, 0.2)


## Rotor modelled around its own hub at the origin, spinning about +Z.
static func _turbine_rotor(st: SurfaceTool) -> void:
	_blob(st, Vector3.ZERO, 0.75, WHITE, TRIM)
	for i: int in range(3):
		var a: float = float(i) / 3.0 * TAU
		var dir: Vector3 = Vector3(cos(a), sin(a), 0.0)
		var side: Vector3 = Vector3(-dir.y, dir.x, 0.0)
		var c: Color = Color(WHITE.r, WHITE.g, WHITE.b, TRIM)
		var prev: Array[Vector3] = []
		for s: int in range(5):
			var t: float = float(s) / 4.0
			var half_w: float = lerpf(0.80, 0.14, t) if s > 0 else 0.34
			var twist: float = lerpf(0.42, 0.05, t)
			var mid: Vector3 = dir * lerpf(0.5, 16.5, t)
			var chord: Vector3 = side * half_w + Vector3(0.0, 0.0, twist * half_w)
			var ring: Array[Vector3] = [mid + chord, mid + Vector3(0.0, 0.0, 0.16 * (1.1 - t)), mid - chord, mid - Vector3(0.0, 0.0, 0.16 * (1.1 - t))]
			if s > 0:
				var pm: Vector3 = dir * lerpf(0.5, 16.5, float(s - 1) / 4.0)
				for k: int in range(4):
					var k2: int = (k + 1) % 4
					_oriented_quad(st, prev[k], ring[k], ring[k2], prev[k2], (mid + pm) * 0.5, c)
			prev = ring


static func _oriented_quad(st: SurfaceTool, a: Vector3, b: Vector3, c3: Vector3, d3: Vector3, inside: Vector3, c: Color) -> void:
	var n: Vector3 = (b - a).cross(c3 - a).normalized()
	var uv2: Vector2 = Vector2(1.0, 0.2)
	var pts: Array[Vector3] = [a, b, c3, a, c3, d3]
	if n.dot((a + b + c3 + d3) * 0.25 - inside) > 0.0:
		pts = [a, c3, b, a, d3, c3]
	else:
		n = -n
	for p: Vector3 in pts:
		_vert(st, p, n, Vector2(p.x, p.y), c, uv2)


static func _water_tower(st: SurfaceTool, w: float, d: float) -> void:
	var tank: Color = Color(0.58, 0.70, 0.74)
	_slab(st, w, d, CONCRETE, STONE)
	for i: int in range(6):
		var a: float = float(i) / 6.0 * TAU
		var foot: Vector3 = Vector3(cos(a) * w * 0.40, 0.0, sin(a) * d * 0.40)
		var top: Vector3 = Vector3(cos(a) * 2.3, 14.0, sin(a) * 2.3)
		add_beam(st, foot, top, 0.28, STEEL)
		var a2: float = float(i + 1) / 6.0 * TAU
		var foot2: Vector3 = Vector3(cos(a2) * w * 0.40, 0.0, sin(a2) * d * 0.40)
		var top2: Vector3 = Vector3(cos(a2) * 2.3, 14.0, sin(a2) * 2.3)
		add_beam(st, foot.lerp(top, 0.45), foot2.lerp(top2, 0.45), 0.14, STEEL)
		add_beam(st, foot.lerp(top, 0.03), foot2.lerp(top2, 0.45), 0.09, STEEL)
	add_frustum(st, Vector3(0.0, 0.0, 0.0), 0.5, 0.5, 13.0, 10, tank.darkened(0.1), TRIM, false)
	add_frustum(st, Vector3(0.0, 12.6, 0.0), 0.6, 3.1, 1.8, 16, tank.darkened(0.08), TRIM, false)
	add_frustum(st, Vector3(0.0, 14.4, 0.0), 3.1, 3.1, 3.6, 16, tank, TRIM, false)
	add_frustum(st, Vector3(0.0, 15.9, 0.0), 3.13, 3.13, 0.7, 16, Color(0.16, 0.36, 0.52), TRIM, false)
	add_frustum(st, Vector3(0.0, 18.0, 0.0), 3.25, 0.3, 1.7, 16, tank.darkened(0.2), TRIM)
	add_frustum(st, Vector3(0.0, 14.2, 0.0), 3.5, 3.5, 0.14, 16, STEEL, TRIM)
	OPS.add_box(st, Vector3(0.0, 19.9, 0.0), Vector3(0.24, 0.4, 0.24), Color(1.0, 0.22, 0.16), SIGN, 1.0, 0.2)


static func _water_pump(st: SurfaceTool, w: float, d: float) -> void:
	var pipe: Color = Color(0.20, 0.46, 0.62)
	_slab(st, w, d, CONCRETE, STONE)
	OPS.add_box(st, Vector3(-w * 0.20, 2.4, d * 0.06), Vector3(w * 0.46, 4.8, d * 0.60), Color(0.62, 0.40, 0.29), BRICK, 0.0, 0.71)
	OPS.add_gable_roof(st, Vector3(-w * 0.20, 4.8, d * 0.06), w * 0.46, d * 0.60, 2.2, Color(0.32, 0.36, 0.40), Color(0.62, 0.40, 0.29), TRIM, 1.0, 0.3, 0.4)
	OPS.add_box(st, Vector3(-w * 0.20, 1.5, d * 0.365), Vector3(2.2, 2.8, 0.14), pipe.darkened(0.2), TRIM, 1.0, 0.3)
	# Settling tanks joined by pipes
	for sz: float in [-0.24, 0.24]:
		var p: Vector3 = Vector3(w * 0.28, 0.0, d * sz)
		add_frustum(st, p, 3.0, 3.0, 2.3, 18, Color(0.66, 0.67, 0.66), STONE, false)
		add_frustum(st, p, 2.75, 2.75, 1.95, 18, Color(0.15, 0.36, 0.44), TRIM)
		add_beam(st, p + Vector3(-3.0, 2.35, 0.0), p + Vector3(3.0, 2.35, 0.0), 0.3, STEEL)
		add_beam(st, p + Vector3(-2.9, 0.8, 0.0), Vector3(w * 0.02, 0.8, p.z), 0.5, pipe)
	add_beam(st, Vector3(w * 0.28, 0.7, -d * 0.10), Vector3(w * 0.28, 0.7, d * 0.10), 0.5, pipe)


## Arms run along local X, wires along local Z.
static func _wood_pole(st: SurfaceTool, variant: int) -> void:
	var wood: Color = Color(0.38, 0.29, 0.21)
	add_frustum(st, Vector3(0.0, -0.8, 0.0), 0.17, 0.11, POLE_HEIGHT + 0.8, 7, wood, TRIM)
	OPS.add_box(st, Vector3(0.0, POLE_HEIGHT - 0.55, 0.0), Vector3(2.3, 0.15, 0.15), wood.darkened(0.1), TRIM, 1.0, 0.2)
	for x: float in get_wire_offsets(false):
		add_frustum(st, Vector3(x, POLE_HEIGHT - 0.48, 0.0), 0.07, 0.05, 0.28, 6, Color(0.72, 0.74, 0.72), TRIM)
	if variant == 1:
		add_frustum(st, Vector3(0.32, POLE_HEIGHT - 2.4, 0.0), 0.28, 0.28, 0.95, 9, Color(0.50, 0.53, 0.54), TRIM)


static func _steel_pylon(st: SurfaceTool) -> void:
	var h: float = PYLON_HEIGHT
	var waist: float = h * 0.62
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			OPS.add_box(st, Vector3(sx * 1.66, 0.05, sz * 1.66), Vector3(0.7, 0.5, 0.7), CONCRETE, STONE, 1.0, 0.2)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			add_beam(st, Vector3(sx * 1.7, -0.6, sz * 1.7), Vector3(sx * 0.45, waist, sz * 0.45), 0.17, STEEL)
			add_beam(st, Vector3(sx * 0.45, waist, sz * 0.45), Vector3(sx * 0.12, h, sz * 0.12), 0.13, STEEL)
	var levels: int = 5
	for i: int in range(levels):
		var y0: float = waist * float(i) / float(levels)
		var y1: float = waist * float(i + 1) / float(levels)
		var r0: float = lerpf(1.7, 0.45, float(i) / float(levels))
		var r1: float = lerpf(1.7, 0.45, float(i + 1) / float(levels))
		for s: float in [-1.0, 1.0]:
			add_beam(st, Vector3(-r0, y0, s * r0), Vector3(r1, y1, s * r1), 0.09, STEEL)
			add_beam(st, Vector3(r0, y0, s * r0), Vector3(-r1, y1, s * r1), 0.09, STEEL)
			add_beam(st, Vector3(s * r0, y0, -r0), Vector3(s * r1, y1, r1), 0.09, STEEL)
			add_beam(st, Vector3(s * r0, y0, r0), Vector3(s * r1, y1, -r1), 0.09, STEEL)
	for s: float in [-1.0, 1.0]:
		add_beam(st, Vector3(0.0, h - 2.6, 0.0), Vector3(s * 3.1, h - 2.6, 0.0), 0.15, STEEL)
		add_beam(st, Vector3(0.0, h - 1.4, 0.0), Vector3(s * 3.1, h - 2.6, 0.0), 0.10, STEEL)
		add_frustum(st, Vector3(s * 3.0, h - 3.5, 0.0), 0.09, 0.09, 0.9, 6, Color(0.34, 0.24, 0.20), TRIM)


static func get_wire_offsets(is_pylon: bool) -> Array[float]:
	if is_pylon:
		return [-3.0, 0.0, 3.0]
	return [-1.0, 0.45, 1.0]


static func get_wire_height(is_pylon: bool, index: int) -> float:
	if is_pylon:
		return PYLON_HEIGHT if index == 1 else PYLON_HEIGHT - 3.5
	return POLE_HEIGHT - 0.2


static func _fallback(st: SurfaceTool, w: float, d: float) -> void:
	_slab(st, w, d, CONCRETE, STONE)
	OPS.add_box(st, Vector3(0.0, 4.0, 0.0), Vector3(w * 0.8, 8.0, d * 0.8), Color(0.62, 0.60, 0.55), STONE, 0.85, 0.3, ROOF)
