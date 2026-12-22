class_name ThemeIndustry
extends RefCounted
## Factories and works in each city look. Indian: sawtooth-roof mill, brick chimney and water tank behind a compound wall.
## American: brick warehouse with loading docks, a water tower and a stack. European: gabled brick hall with a tall chimney
## and a clock gable. Glass: a clean glass-and-white plant with silos. Futuristic: white domes and tanks with glowing rings.
## "works" is the heavy kind: a bigger hall, a second building, two stacks.

const K := preload("res://game/buildinggen/theme_kit.gd")
const O := preload("res://game/buildinggen/building_mesh_ops.gd")


static func build(sts: Array[SurfaceTool], c: Dictionary) -> bool:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var heavy: bool = str(c["role"]) == "works"
	var t: String = str(c["theme"])
	var f: int = K.form(int(c["variant"]), 2)
	var hw: float = clampf(lw * 0.84, 8.0, lw - 1.4)
	var hd: float = clampf(ld * (0.62 if heavy else 0.55), 7.0, ld - 3.0)
	var h: float = 7.0 if not heavy else 9.0
	var z0: float = -ld * 0.5 + hd * 0.5 + 1.0
	var brick: Color
	var roof: Color = ThemeLooks.col(c, "roof", Color(0.34, 0.35, 0.37))
	var trim: Color = ThemeLooks.col(c, "trim", Color(0.8, 0.8, 0.78))
	match t:
		"indian":
			brick = Color(0.66, 0.38, 0.28)
		"american":
			brick = Color(0.62, 0.30, 0.24)
		"european":
			brick = Color(0.60, 0.36, 0.27)
		"glass":
			brick = Color(0.90, 0.92, 0.93)
		_:
			brick = Color(0.93, 0.95, 0.96)
	if bool(c["ab"]):
		brick = brick.lerp(Color(0.28, 0.27, 0.25), 0.5)
	K.slab(st, lw, ld, Color(0.43, 0.43, 0.42), K.STONE, K.STUCCO, sd)
	match t:
		"indian":
			_mill(sts, c, hw, hd, z0, h, brick, Color(0.50, 0.31, 0.26) if not bool(c["ab"]) else roof, heavy, f)
		"american":
			_warehouse(sts, c, hw, hd, z0, h, brick, roof, trim, heavy, f)
		"european":
			_hall(sts, c, hw, hd, z0, h, brick, roof, trim, heavy, f)
		"glass":
			_clean(sts, c, hw, hd, z0, h, brick, heavy, f)
		_:
			_future(sts, c, hw, hd, z0, h, brick, heavy, f)
	return true


static func _stack(st: SurfaceTool, x: float, z: float, h: float, r: float, col: Color, band: Color, sd: float) -> void:
	LandmarkBuilder.add_frustum(st, Vector3(x, 0.0, z), r * 1.25, r, h, 8, col, K.BRICK)
	LandmarkBuilder.add_frustum(st, Vector3(x, h - 1.2, z), r * 1.05, r * 1.15, 0.8, 8, band, K.TRIM)


static func _silo(st: SurfaceTool, x: float, z: float, h: float, r: float, col: Color, cap: Color) -> void:
	LandmarkBuilder.add_frustum(st, Vector3(x, 0.0, z), r, r, h, 10, col, K.STONE)
	LandmarkBuilder.add_frustum(st, Vector3(x, h, z), r, r * 0.2, r * 0.7, 10, cap, K.ROOF)


static func _docks(st: SurfaceTool, hw: float, z_front: float, n: int, door: Color, sd: float) -> void:
	for i: int in range(n):
		var x: float = -hw * 0.5 + (float(i) + 0.5) * hw / float(n)
		K.block(st, x, z_front + 0.06, 2.6, 0.14, 3.2, door, K.TRIM, K.STUCCO, sd, 0.0, K.TRIM)
		K.block(st, x, z_front + 1.0, 3.4, 2.0, 1.0, Color(0.5, 0.5, 0.5), K.STONE, K.STUCCO, sd, 0.0, K.STONE)


static func _mill(sts: Array[SurfaceTool], c: Dictionary, hw: float, hd: float, z0: float, h: float, brick: Color, roof: Color, heavy: bool, f: int) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	K.block(st, 0.0, z0, hw, hd, h, brick, K.BRICK, K.OFFICE, sd, 0.0, K.ROOF)
	var teeth: int = maxi(3, int(hw / 4.0))
	for i: int in range(teeth):
		var x: float = -hw * 0.5 + (float(i) + 0.5) * hw / float(teeth)
		O.add_gable_roof(st, Vector3(x, h, z0), hw / float(teeth) * 0.98, hd, 2.2, roof, brick, K.BRICK, K.OFFICE, sd, 0.05)
	_stack(st, hw * 0.36, z0 - hd * 0.3, h + 12.0, 0.8, Color(0.55, 0.30, 0.22), Color(0.85, 0.8, 0.7), sd)
	if heavy:
		_stack(st, -hw * 0.36, z0 - hd * 0.3, h + 9.0, 0.7, Color(0.55, 0.30, 0.22), Color(0.85, 0.8, 0.7), sd)
	K.tank(st, Vector3(-hw * 0.3, h, z0 + hd * 0.2), sd)
	K.compound_wall(st, lw, ld, 1.6, Color(0.82, 0.74, 0.6), Color(0.6, 0.5, 0.4), sd, 5.0)
	_docks(st, hw, z0 + hd * 0.5, 2, Color(0.25, 0.3, 0.4), sd)
	K.lod(sts, 0.0, z0, hw, hd, h, brick, K.BRICK, K.OFFICE, sd, roof, 2.2)


static func _warehouse(sts: Array[SurfaceTool], c: Dictionary, hw: float, hd: float, z0: float, h: float, brick: Color, roof: Color, trim: Color, heavy: bool, f: int) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	K.block(st, 0.0, z0, hw, hd, h, brick, K.BRICK, K.OFFICE, sd, 0.0, K.ROOF)
	O.add_parapet_roof(st, Vector3(0.0, h, z0), hw, hd, Color(0.30, 0.31, 0.32), trim, 0.8, K.OFFICE, sd)
	_docks(st, hw, z0 + hd * 0.5, maxi(2, int(hw / 5.0)), Color(0.78, 0.78, 0.74), sd)
	O.add_water_tower(st, Vector3(-hw * 0.3, h, z0 - hd * 0.2), K.OFFICE, sd)
	_stack(st, hw * 0.38, z0 - hd * 0.3, h + (9.0 if f == 0 else 13.0), 0.75, Color(0.4, 0.38, 0.36), Color(0.8, 0.25, 0.2), sd)
	if heavy:
		K.block(st, hw * 0.5 - 2.0, z0 + hd * 0.5 + 2.4, 3.6, 4.0, 5.0, brick, K.BRICK, K.OFFICE, sd, 0.0, K.ROOF)
	K.parked_car(st, Vector3(-lw * 0.3, 0.0, ld * 0.38), Color(0.2, 0.3, 0.6), sd)
	K.lod(sts, 0.0, z0, hw, hd, h, brick, K.BRICK, K.OFFICE, sd, Color(0.3, 0.31, 0.32))


static func _hall(sts: Array[SurfaceTool], c: Dictionary, hw: float, hd: float, z0: float, h: float, brick: Color, roof: Color, trim: Color, heavy: bool, f: int) -> void:
	var st: SurfaceTool = sts[0]
	var sd: float = c["seed"]
	K.block(st, 0.0, z0, hw, hd, h, brick, K.BRICK, K.OFFICE, sd, 0.0, K.ROOF)
	O.add_gable_roof(st, Vector3(0.0, h, z0), hw, hd, 3.2, roof, brick, K.BRICK, K.OFFICE, sd, 0.2)
	K.block(st, 0.0, z0 + hd * 0.5 + 0.2, hw * 0.34, 0.5, 2.0, trim, K.STONE, K.OFFICE, sd, h + 1.6, K.STONE)
	_stack(st, -hw * 0.34, z0 - hd * 0.3, h + 15.0, 0.9, Color(0.58, 0.32, 0.24), trim, sd)
	if heavy:
		K.block(st, hw * 0.55 - 3.0, z0 - hd * 0.1, 5.0, hd * 0.6, h * 0.7, brick, K.BRICK, K.OFFICE, sd, 0.0, K.ROOF)
		_stack(st, hw * 0.3, z0 - hd * 0.3, h + 10.0, 0.8, Color(0.58, 0.32, 0.24), trim, sd)
	K.tree(st, hw * 0.4, z0 + hd * 0.5 + 3.0, 4.0, Color(0.26, 0.38, 0.14), sd)
	K.lod(sts, 0.0, z0, hw, hd, h, brick, K.BRICK, K.OFFICE, sd, roof, 3.2)


static func _clean(sts: Array[SurfaceTool], c: Dictionary, hw: float, hd: float, z0: float, h: float, white: Color, heavy: bool, f: int) -> void:
	var st: SurfaceTool = sts[0]
	var sd: float = c["seed"]
	var glass: Color = ThemeLooks.col(c, "glass", Color(0.55, 0.72, 0.82))
	K.block(st, 0.0, z0, hw, hd, h * 0.8, glass, K.GLASS, K.OFFICE, sd, 0.0, K.ROOF, Color(0.82, 0.85, 0.87))
	K.block(st, -hw * 0.3, z0, hw * 0.34, hd * 0.9, h * 1.15, white, K.STONE, K.OFFICE, sd, 0.0, K.ROOF, Color(0.82, 0.85, 0.87))
	for i: int in range(3 if heavy else 2):
		_silo(st, hw * (0.18 + 0.2 * float(i)), z0 - hd * 0.28, h * 1.3, 1.5, white, Color(0.6, 0.75, 0.85))
	K.tree(st, hw * 0.42, z0 + hd * 0.5 + 2.4, 3.4, Color(0.3, 0.5, 0.25), sd)
	K.lod(sts, 0.0, z0, hw, hd, h * 0.8, glass, K.GLASS, K.OFFICE, sd, Color(0.82, 0.85, 0.87))


static func _future(sts: Array[SurfaceTool], c: Dictionary, hw: float, hd: float, z0: float, h: float, white: Color, heavy: bool, f: int) -> void:
	var st: SurfaceTool = sts[0]
	var sd: float = c["seed"]
	var glow: Color = ThemeLooks.col(c, "glow", Color(0.3, 0.9, 0.9))
	var r: float = minf(hw, hd) * 0.38
	K.dome(st, Vector3(-hw * 0.18, 0.0, z0), r, r * 0.9, white, K.STONE, sd, 6, 12)
	ThemeFuture.ring(st, -hw * 0.18, z0, r * 0.2, r * 1.02, 12, glow, sd)
	for i: int in range(3 if heavy else 2):
		LandmarkBuilder.add_frustum(st, Vector3(hw * (0.22 + 0.17 * float(i)), 0.0, z0 - hd * 0.2), 1.4, 1.1, h * (0.9 + 0.2 * float(i)), 10, white, K.STONE)
		ThemeFuture.ring(st, hw * (0.22 + 0.17 * float(i)), z0 - hd * 0.2, h * (0.6 + 0.2 * float(i)), 1.5, 10, glow, sd, 0.3)
	K.block(st, hw * 0.3, z0 + hd * 0.25, hw * 0.45, hd * 0.3, 3.0, white, K.STONE, K.OFFICE, sd, 0.0, K.ROOF, Color(0.82, 0.88, 0.9))
	K.lod(sts, -hw * 0.18, z0, r * 1.6, r * 1.6, r * 0.9, white, K.STONE, K.OFFICE, sd, Color(0.85, 0.9, 0.92))
