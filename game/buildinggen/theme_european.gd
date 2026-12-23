class_name ThemeEuropean
extends RefCounted
## European look: steep tile roofs, plaster walls with shutters, step-gabled town houses, courtyard blocks with mansard roofs,
## arcaded shops with café tables, and neoclassical offices with a copper cupola.

const K := preload("res://game/buildinggen/theme_kit.gd")
const O := preload("res://game/buildinggen/building_mesh_ops.gd")


static func build(sts: Array[SurfaceTool], c: Dictionary) -> bool:
	match str(c["role"]):
		"low":
			_cottage(sts, c)
		"mid":
			_mid(sts, c)
		"tall":
			_tall(sts, c)
		"shop":
			_arcade(sts, c)
		"kiosk":
			_cafe(sts, c)
		"office":
			_office(sts, c)
		_:
			return false
	return true


static func _cobbles(st: SurfaceTool, lw: float, ld: float, sd: float) -> void:
	K.slab(st, lw, ld, Color(0.52, 0.50, 0.46), K.STONE, K.STUCCO, sd)


static func _shutters(st: SurfaceTool, w: float, z_face: float, floors: int, floor_h: float, col: Color, sd: float, per_floor: int) -> void:
	for fl: int in range(floors):
		for i: int in range(per_floor):
			var x: float = -w * 0.5 + (float(i) + 0.5) * (w / float(per_floor))
			for sx: float in [-0.75, 0.75]:
				O.add_box(st, Vector3(x + sx, floor_h * (float(fl) + 0.5) + 0.2, z_face + 0.06), Vector3(0.4, 1.4, 0.08), col, K.TRIM, K.STUCCO, sd)


static func _cottage(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var rng: RandomNumberGenerator = c["rng"]
	var wall: Color = ThemeLooks.col(c, "wall")
	var roof: Color = ThemeLooks.col(c, "roof")
	var accent: Color = ThemeLooks.col(c, "accent")
	var trim: Color = ThemeLooks.col(c, "trim")
	K.slab(st, lw, ld, Color(0.30, 0.38, 0.17), K.LAWN, 0.0, sd)
	K.patch(st, 0.0, ld * 0.5 - 2.4, 1.6, 4.8, Color(0.56, 0.53, 0.48), K.STONE, sd)
	var f: int = K.form(int(c["variant"]), 4)
	var hw: float = clampf(lw * 0.68, 6.0, lw - 2.2)
	var hd: float = clampf(ld * 0.5, 5.6, ld - 4.4)
	var z0: float = -ld * 0.5 + hd * 0.5 + 2.4
	var h: float = 3.4
	var ridge: float = 3.6
	O.add_box(st, Vector3(0.0, 0.2, z0), Vector3(hw + 0.2, 0.4, hd + 0.2), Color(0.5, 0.48, 0.45), K.STONE, 0.0, sd)
	match f:
		0:
			# Farm cottage: a steep hip roof and one chimney.
			K.block(st, 0.0, z0, hw, hd, h, wall, K.WALL, K.STUCCO, sd, 0.0, K.ROOF)
			O.add_hip_roof(st, Vector3(0.0, h, z0), hw, hd, 3.2, roof, 0.0, sd, 0.5)
			K.block(st, hw * 0.25, z0 - 0.4, 0.8, 0.8, 4.8, Color(0.55, 0.32, 0.26), K.BRICK, 0.0, sd, h + 1.0)
		1:
			# Half-timbered house: dark beams across a pale wall, jettied upper floor, tall gable.
			h = 6.0
			K.block(st, 0.0, z0, hw, hd, h, wall.lightened(0.1), K.WALL, K.STUCCO, sd, 0.0, K.ROOF)
			K.block(st, 0.0, z0 + 0.35, hw + 0.7, hd + 0.7, h - 3.2, wall.lightened(0.1), K.WALL, K.STUCCO, sd, 3.2, K.ROOF)
			var beam: Color = Color(0.26, 0.18, 0.12)
			for i: int in range(5):
				K.block(st, -hw * 0.5 - 0.3 + float(i) * (hw + 0.6) / 4.0, z0 + hd * 0.5 + 0.7, 0.18, 0.1, h - 3.2, beam, K.TRIM, K.STUCCO, sd, 3.2, K.TRIM)
			K.block(st, 0.0, z0 + hd * 0.5 + 0.72, hw + 0.7, 0.12, 0.2, beam, K.TRIM, K.STUCCO, sd, 3.1, K.TRIM)
			O.add_gable_roof(st, Vector3(0.0, h, z0 + 0.35), hw + 0.7, hd + 0.7, 3.8, roof, wall.lightened(0.1), K.WALL, K.STUCCO, sd, 0.5)
			ridge = 3.8
		2:
			# Villa with a round tower under a pointed roof.
			h = 5.6
			K.block(st, 0.0, z0, hw, hd, h, wall, K.WALL, K.STUCCO, sd, 0.0, K.ROOF)
			O.add_hip_roof(st, Vector3(0.0, h, z0), hw, hd, 2.6, roof, 0.0, sd, 0.5)
			var tx: float = -hw * 0.5
			O.add_oct_prism(st, Vector3(tx, 0.0, z0 + hd * 0.5 - 0.3), 1.7, h + 1.6, 10, wall.darkened(0.03), K.WALL, K.STUCCO, sd, K.ROOF)
			K.dome(st, Vector3(tx, h + 1.6, z0 + hd * 0.5 - 0.3), 2.1, 4.2, ThemeLooks.col(c, "copper"), K.ROOF, sd, 6, 10, false)
		_:
			# Gabled townhouse: the narrow front rises in steps to a point.
			h = 6.4
			K.block(st, 0.0, z0, hw * 0.8, hd, h, wall, K.WALL, K.STUCCO, sd, 0.0, K.ROOF)
			O.add_gable_roof(st, Vector3(0.0, h, z0), hw * 0.8, hd, 3.4, roof, wall, K.WALL, K.STUCCO, sd, 0.45)
			var gw: float = hw * 0.8
			for i: int in range(3):
				var sw: float = gw * (0.84 - 0.26 * float(i))
				K.block(st, 0.0, z0 + hd * 0.5 + 0.1, sw, 0.5, 0.8, wall.darkened(0.02), K.WALL, K.STUCCO, sd, h + 0.8 * float(i), K.ROOF)
			ridge = 3.4
	if f != 3:
		_shutters(st, hw * 0.9, z0 + hd * 0.5, 1 if f == 0 else 2, 3.0, accent, sd, 2)
	O.add_box(st, Vector3(0.0, 1.1, z0 + hd * 0.5 + 0.06), Vector3(1.1, 2.2, 0.14), accent.darkened(0.2), K.TRIM, K.STUCCO, sd)
	var hedge: Color = Color(0.2, 0.32, 0.13)
	O.add_box(st, Vector3(0.0, 0.5, ld * 0.5 - 0.3), Vector3(lw - 0.6, 1.0, 0.6), hedge, K.LAWN, 0.0, sd)
	O.add_box(st, Vector3(0.0, 0.1, ld * 0.5 - 0.3), Vector3(2.0, 0.3, 0.8), Color(0.5, 0.48, 0.45), K.STONE, 0.0, sd)
	K.tree(st, lw * 0.38, -ld * 0.05, rng.randf_range(4.8, 6.4), Color(0.26, 0.38, 0.14), sd)
	K.lod(sts, 0.0, z0, hw * (0.8 if f == 3 else 1.0), hd, h, wall, K.WALL, K.STUCCO, sd, roof, ridge)


static func _mid(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var f: int = K.form(int(c["variant"]), 4)
	var floors: int = clampi(int(c["floors"]), 3, 6)
	var roof: Color = ThemeLooks.col(c, "roof")
	var trim: Color = ThemeLooks.col(c, "trim")
	var accent: Color = ThemeLooks.col(c, "accent")
	_cobbles(st, lw, ld, sd)
	var hd: float = clampf(ld * 0.74, 7.0, ld - 1.2)
	var z0: float = -ld * 0.5 + hd * 0.5 + 0.7
	var h: float = 3.2 * float(floors)
	if f == 0:
		# A terrace of narrow town houses, each with its own colour and a stepped gable.
		var n: int = maxi(2, int(lw / 5.0))
		var uw: float = (lw - 0.4) / float(n)
		for i: int in range(n):
			var x: float = -lw * 0.5 + 0.2 + (float(i) + 0.5) * uw
			var col: Color = ThemeLooks.col(c, "wall")
			var hi: float = h + 0.9 * float(i % 3)
			K.block(st, x, z0, uw - 0.05, hd, hi, col, K.WALL, K.STUCCO, sd + float(i) * 0.06, 0.0, K.ROOF)
			O.add_gable_roof(st, Vector3(x, hi, z0), uw - 0.05, hd, 2.4, roof, col, K.WALL, K.STUCCO, sd, 0.25)
			K.block(st, x, z0 + hd * 0.5 + 0.12, uw - 0.4, 0.3, 0.7, trim, K.STONE, K.STUCCO, sd, hi, K.ROOF)
			K.block(st, x, z0 + hd * 0.5 + 0.12, uw - 1.4, 0.3, 0.7, trim, K.STONE, K.STUCCO, sd, hi + 0.7, K.ROOF)
			O.add_box(st, Vector3(x, 1.1, z0 + hd * 0.5 + 0.06), Vector3(1.0, 2.2, 0.14), accent, K.TRIM, K.STUCCO, sd)
			_shutters(st, uw * 0.7, z0 + hd * 0.5, floors - 1, 3.2, accent, sd, 1)
		K.lod(sts, 0.0, z0, lw - 0.4, hd, h + 1.0, ThemeLooks.col(c, "wall"), K.WALL, K.STUCCO, sd, roof, 2.4)
		return
	var w: float = clampf(lw * 0.9, 8.0, lw - 0.8)
	var wall: Color = ThemeLooks.col(c, "wall")
	if f == 3:
		# Canal houses: tall narrow brick fronts side by side, each with a different stepped or bell gable and a hoist beam.
		var n3: int = maxi(2, int(lw / 4.4))
		var uw3: float = (lw - 0.4) / float(n3)
		var bricks: Array[Color] = [Color(0.58, 0.30, 0.24), Color(0.50, 0.27, 0.22), Color(0.72, 0.52, 0.36), Color(0.62, 0.38, 0.30), Color(0.78, 0.70, 0.56)]
		for i: int in range(n3):
			var x3: float = -lw * 0.5 + 0.2 + (float(i) + 0.5) * uw3
			var bc: Color = bricks[(i * 2 + int(sd * 10.0)) % bricks.size()]
			if bool(c["ab"]):
				bc = bc.lerp(Color(0.28, 0.27, 0.25), 0.52)
			var hi3: float = 3.2 * float(floors + (i % 2))
			K.block(st, x3, z0, uw3 - 0.1, hd, hi3, bc, K.BRICK, K.STUCCO, sd + float(i) * 0.07, 0.0, K.ROOF)
			# Stepped gable: three narrowing blocks, a pale cap and a hoist beam
			for k: int in range(3):
				var gw: float = (uw3 - 0.1) * (0.85 - 0.25 * float(k))
				K.block(st, x3, z0 + hd * 0.5 - 0.5, gw, 0.9, 0.9, bc.lightened(0.04), K.BRICK, K.STUCCO, sd, hi3 + 0.9 * float(k), K.ROOF)
			K.block(st, x3, z0 + hd * 0.5 - 0.5, uw3 * 0.2, 0.9, 0.5, trim, K.STONE, K.STUCCO, sd, hi3 + 2.7, K.ROOF)
			O.add_box(st, Vector3(x3, hi3 + 2.2, z0 + hd * 0.5 + 0.5), Vector3(0.12, 0.12, 1.4), Color(0.2, 0.16, 0.12), K.TRIM, K.STUCCO, sd)
			O.add_gable_roof(st, Vector3(x3, hi3, z0 - 0.3), uw3 - 0.1, hd - 1.0, 1.8, roof, bc, K.WALL, K.STUCCO, sd, 0.2)
			for fl: int in range(1, floors):
				K.block(st, x3, z0 + hd * 0.5 + 0.1, uw3 - 0.5, 0.2, 0.25, trim, K.STONE, K.STUCCO, sd, 3.2 * float(fl) - 0.1, K.ROOF)
			O.add_box(st, Vector3(x3, 1.2, z0 + hd * 0.5 + 0.06), Vector3(1.0, 2.4, 0.14), accent, K.TRIM, K.STUCCO, sd)
		K.lod(sts, 0.0, z0, lw - 0.4, hd, 3.2 * float(floors) + 1.6, bricks[int(sd * 10.0) % bricks.size()], K.BRICK, K.STUCCO, sd, roof, 1.8)
		return
	if f == 1:
		# Perimeter block: four wings round a green courtyard under mansard roofs, with a carriage arch.
		var t: float = minf(4.4, hd * 0.3)
		K.block(st, 0.0, z0 + hd * 0.5 - t * 0.5, w, t, h, wall, K.WALL, K.STUCCO, sd, 0.0, K.ROOF)
		K.block(st, 0.0, z0 - hd * 0.5 + t * 0.5, w, t, h, wall, K.WALL, K.STUCCO, sd, 0.0, K.ROOF)
		K.block(st, -w * 0.5 + t * 0.5, z0, t, hd - t * 2.0 + 0.1, h, wall, K.WALL, K.STUCCO, sd, 0.0, K.ROOF)
		K.block(st, w * 0.5 - t * 0.5, z0, t, hd - t * 2.0 + 0.1, h, wall, K.WALL, K.STUCCO, sd, 0.0, K.ROOF)
		K.patch(st, 0.0, z0, w - t * 2.0, hd - t * 2.0, Color(0.30, 0.42, 0.18), K.LAWN, sd)
		K.tree(st, 0.0, z0, 5.0, Color(0.26, 0.38, 0.14), sd)
		for zz: float in [-1.0, 1.0]:
			O.add_hip_roof(st, Vector3(0.0, h, z0 + zz * (hd * 0.5 - t * 0.5)), w, t, 2.2, roof, 0.0, sd, 0.3)
		for sx: float in [-1.0, 1.0]:
			O.add_hip_roof(st, Vector3(sx * (w * 0.5 - t * 0.5), h, z0), t, hd - t * 2.0 + 0.1, 2.0, roof, 0.0, sd, 0.3)
		O.add_box(st, Vector3(0.0, 1.7, z0 + hd * 0.5 + 0.08), Vector3(2.6, 3.4, 0.16), Color(0.2, 0.16, 0.13), K.TRIM, K.STUCCO, sd)
		_shutters(st, w * 0.9, z0 + hd * 0.5, floors, 3.2, accent, sd, maxi(2, int(w / 4.0)))
		K.lod(sts, 0.0, z0 + hd * 0.5 - t * 0.5, w, t, h, wall, K.WALL, K.STUCCO, sd, roof, 2.2)
		K.lod(sts, 0.0, z0 - hd * 0.5 + t * 0.5, w, t, h, wall, K.WALL, K.STUCCO, sd, roof, 2.2)
		K.lod(sts, -w * 0.5 + t * 0.5, z0, t, hd - t * 2.0, h, wall, K.WALL, K.STUCCO, sd, roof, 2.0)
		K.lod(sts, w * 0.5 - t * 0.5, z0, t, hd - t * 2.0, h, wall, K.WALL, K.STUCCO, sd, roof, 2.0)
		return
	# Haussmann style: pale stone, iron balconies, mansard with dormers and chimney stacks.
	var stone: Color = ThemeLooks.col(c, "stone").lightened(0.2)
	K.block(st, 0.0, z0, w, hd, h, stone, K.STONE, K.STUCCO, sd, 0.0, K.ROOF)
	for fl: int in range(2, floors, 2):
		K.block(st, 0.0, z0 + hd * 0.5 + 0.15, w + 0.2, 0.3, 0.3, trim, K.STONE, K.STUCCO, sd, 3.2 * float(fl) - 0.15, K.ROOF)
	for fl: int in range(floors):
		K.balcony(st, 0.0, z0 + hd * 0.5, w * 0.85, 0.7, 3.2 * float(fl) + 0.2, Color(0.2, 0.21, 0.22), Color(0.14, 0.15, 0.16), K.STUCCO, sd)
	O.add_hip_roof(st, Vector3(0.0, h, z0), w, hd, 3.6, ThemeLooks.col(c, "copper"), 0.0, sd, 0.3)
	for i: int in range(maxi(2, int(w / 5.0))):
		O.add_dormer(st, Vector3(-w * 0.38 + float(i) * (w * 0.76 / float(maxi(1, maxi(2, int(w / 5.0)) - 1))), h + 0.7, z0 + hd * 0.5 - 1.0), 1.6, 1.3, 1.2, stone, ThemeLooks.col(c, "copper"), K.STONE, K.STUCCO, sd)
	for sx: float in [-1.0, 1.0]:
		K.block(st, sx * w * 0.3, z0 - hd * 0.2, 1.1, 1.1, 2.6, Color(0.55, 0.32, 0.26), K.BRICK, K.STUCCO, sd, h + 2.0)
	K.lod(sts, 0.0, z0, w, hd, h, stone, K.STONE, K.STUCCO, sd, ThemeLooks.col(c, "copper"), 3.2)


static func _tall(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var f: int = K.form(int(c["variant"]), 5)
	var floors: int = clampi(int(c["floors"]), 8, 22)
	var stone: Color = ThemeLooks.col(c, "stone").lightened(0.15)
	var copper: Color = ThemeLooks.col(c, "copper")
	var roof: Color = ThemeLooks.col(c, "roof")
	var wall: Color = ThemeLooks.col(c, "wall")
	var trim: Color = ThemeLooks.col(c, "trim")
	_cobbles(st, lw, ld, sd)
	var tw: float = clampf(lw * 0.74, 10.0, lw - 2.0)
	var td: float = clampf(ld * 0.66, 10.0, ld - 3.0)
	var z0: float = -ld * 0.5 + td * 0.5 + 1.2
	var h: float = 3.3 * float(floors)
	if f == 0:
		# A grand hotel: a long stone block with a mansard roof and a clock tower.
		K.block(st, 0.0, z0, tw, td, h, stone, K.STONE, K.STUCCO, sd, 0.0, K.ROOF)
		for fl: int in range(floors):
			K.balcony(st, 0.0, z0 + td * 0.5, tw * 0.8, 0.6, 3.3 * float(fl) + 0.2, Color(0.2, 0.21, 0.22), Color(0.14, 0.15, 0.16), K.STUCCO, sd)
		O.add_hip_roof(st, Vector3(0.0, h, z0), tw, td, 4.0, copper, 0.0, sd, 0.4)
		var ct: float = tw * 0.22
		K.block(st, 0.0, z0 + td * 0.5 - ct * 0.5, ct, ct, 7.0, stone, K.STONE, K.STUCCO, sd, h + 1.5, K.ROOF)
		O.add_box(st, Vector3(0.0, h + 7.4, z0 + td * 0.5 + 0.02), Vector3(ct * 0.6, ct * 0.6, 0.14), Color(0.95, 0.93, 0.85), K.SIGN, K.OFFICE, sd)
		K.dome(st, Vector3(0.0, h + 8.5, z0 + td * 0.5 - ct * 0.5), ct * 0.62, 4.0, copper, K.ROOF, sd, 5, 8, false)
		K.lod(sts, 0.0, z0, tw, td, h + 3.0, stone, K.STONE, K.STUCCO, sd, copper, 4.0)
	elif f == 1:
		# A slim modern tower in plaster colours, crowned by a steep pitched roof.
		K.block(st, 0.0, z0, tw * 0.7, td * 0.8, h, wall, K.WALL, K.STUCCO, sd, 0.0, K.ROOF)
		O.add_gable_roof(st, Vector3(0.0, h, z0), tw * 0.7, td * 0.8, 6.0, roof, wall, K.WALL, K.STUCCO, sd, 0.5)
		for i: int in range(floors / 2):
			var side: float = 1.0 if i % 2 == 0 else -1.0
			K.block(st, side * tw * 0.36, z0, 1.0, td * 0.6, 3.0, trim, K.STONE, K.STUCCO, sd, 6.0 * float(i) + 3.0, K.ROOF)
		K.lod(sts, 0.0, z0, tw * 0.7, td * 0.8, h, wall, K.WALL, K.STUCCO, sd, roof, 6.0)
	elif f == 3:
		# A corner-turret block: four round towers with copper cones at the corners of a stone mass with a lead roof.
		K.block(st, 0.0, z0, tw, td, h, stone, K.STONE, K.STUCCO, sd, 0.0, K.ROOF)
		O.add_hip_roof(st, Vector3(0.0, h, z0), tw * 0.9, td * 0.9, 2.4, roof, 0.0, sd, 0.3)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var tx: float = sx * tw * 0.5
				var tz: float = z0 + sz * td * 0.5
				O.add_oct_prism(st, Vector3(tx, 0.0, tz), 1.9, h + 3.0, 10, stone.darkened(0.06), K.STONE, K.STUCCO, sd, K.STONE)
				K.dome(st, Vector3(tx, h + 3.0, tz), 2.2, 6.0, copper, K.ROOF, sd, 5, 10, false)
		K.lod(sts, 0.0, z0, tw, td, h, stone, K.STONE, K.STUCCO, sd, roof, 2.4)
	elif f == 4:
		# A cathedral-like landmark tower: a tall slim shaft with buttress fins and a needle spire.
		var sw: float = tw * 0.55
		var sdp: float = td * 0.6
		K.block(st, 0.0, z0, sw, sdp, h * 1.1, stone, K.STONE, K.STUCCO, sd, 0.0, K.ROOF)
		for sx: float in [-1.0, 1.0]:
			K.block(st, sx * (sw * 0.5 + 0.5), z0, 1.0, sdp * 0.7, h * 0.7, stone.darkened(0.05), K.STONE, K.STUCCO, sd, 0.0, K.STONE)
		K.block(st, 0.0, z0 + sdp * 0.5 + 0.6, sw * 0.5, 1.2, h * 0.25, stone.lightened(0.05), K.STONE, K.STUCCO, sd, 0.0, K.STONE)
		K.dome(st, Vector3(0.0, h * 1.1, z0), sw * 0.55, 15.0, copper, K.ROOF, sd, 7, 8, false)
		K.lod(sts, 0.0, z0, sw, sdp, h * 1.1, stone, K.STONE, K.STUCCO, sd, copper)
	else:
		# Two linked houses with tall steep roofs and a glazed bridge between them.
		var bw: float = tw * 0.44
		for sx: float in [-1.0, 1.0]:
			var hh: float = h * (1.0 if sx < 0.0 else 0.8)
			K.block(st, sx * tw * 0.28, z0, bw, td, hh, wall if sx < 0.0 else stone, K.WALL, K.STUCCO, sd, 0.0, K.ROOF)
			O.add_gable_roof(st, Vector3(sx * tw * 0.28, hh, z0), bw, td, 4.4, roof, wall if sx < 0.0 else stone, K.WALL, K.STUCCO, sd, 0.4)
			K.lod(sts, sx * tw * 0.28, z0, bw, td, hh, wall, K.WALL, K.STUCCO, sd, roof, 4.4)
		K.block(st, 0.0, z0, tw * 0.2, td * 0.6, 3.2, Color(0.2, 0.34, 0.42), K.GLASS, K.OFFICE, sd, h * 0.5)
	K.tree(st, lw * 0.4, ld * 0.42, 4.6, Color(0.26, 0.38, 0.14), sd)


static func _arcade(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var f: int = K.form(int(c["variant"]), 3)
	var floors: int = clampi(int(c["floors"]), 2, 4)
	var wall: Color = ThemeLooks.col(c, "wall")
	var roof: Color = ThemeLooks.col(c, "roof")
	var trim: Color = ThemeLooks.col(c, "trim")
	var accent: Color = ThemeLooks.col(c, "accent")
	_cobbles(st, lw, ld, sd)
	var hd: float = clampf(ld * 0.68, 6.0, ld - 2.6)
	var z0: float = -ld * 0.5 + hd * 0.5 + 0.4
	var h: float = 4.4 + 3.1 * float(floors - 1)
	var w: float = lw * 0.94
	K.block(st, 0.0, z0, w, hd, h, wall, K.WALL, K.SHOP, sd, 0.0, K.ROOF)
	# Arcade: pillars along the front with the shop set back behind, and arches (round caps) between them.
	var n: int = maxi(3, int(w / 2.8))
	for i: int in range(n + 1):
		var x: float = -w * 0.5 + 0.3 + float(i) * ((w - 0.6) / float(n))
		K.block(st, x, z0 + hd * 0.5 + 1.2, 0.5, 0.5, 3.6, trim, K.STONE, K.SHOP, sd, 0.0, K.STONE)
	K.block(st, 0.0, z0 + hd * 0.5 + 1.2, w, 0.6, 0.7, trim, K.STONE, K.SHOP, sd, 3.6, K.STONE)
	K.block(st, 0.0, z0 + hd * 0.5 + 0.1, w * 0.92, 0.12, 3.0, Color(0.2, 0.32, 0.4), K.GLASS, K.SHOP, sd, 0.4, K.GLASS)
	if f == 2:
		# Gabled front with a tall roof, like a guild house.
		O.add_gable_roof(st, Vector3(0.0, h, z0), w, hd, 4.4, roof, wall, K.WALL, K.SHOP, sd, 0.4)
		K.lod(sts, 0.0, z0, w, hd, h, wall, K.WALL, K.SHOP, sd, roof, 4.4)
	else:
		O.add_hip_roof(st, Vector3(0.0, h, z0), w, hd, 2.8, roof, 0.0, sd, 0.4)
		K.lod(sts, 0.0, z0, w, hd, h, wall, K.WALL, K.SHOP, sd, roof, 2.8)
	for i: int in range(3):
		var tx: float = -w * 0.3 + float(i) * w * 0.3
		O.add_box(st, Vector3(tx, 0.75, z0 + hd * 0.5 + 3.1), Vector3(0.9, 0.08, 0.9), accent, K.TRIM, K.SHOP, sd)
		O.add_box(st, Vector3(tx, 0.4, z0 + hd * 0.5 + 3.1), Vector3(0.1, 0.8, 0.1), Color(0.2, 0.2, 0.2), K.TRIM, K.SHOP, sd)
	K.sign(st, 0.0, 4.4, z0 + hd * 0.5 + 1.52, w * 0.4, 0.7, accent.lightened(0.2), sd)


static func _cafe(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var wall: Color = ThemeLooks.col(c, "wall")
	var roof: Color = ThemeLooks.col(c, "roof")
	var accent: Color = ThemeLooks.col(c, "accent")
	_cobbles(st, lw, ld, sd)
	var hw: float = clampf(lw * 0.7, 6.0, lw - 1.6)
	var hd: float = clampf(ld * 0.4, 4.6, ld - 5.0)
	var z0: float = -ld * 0.5 + hd * 0.5 + 0.6
	K.block(st, 0.0, z0, hw, hd, 4.2, wall, K.WALL, K.SHOP, sd, 0.0, K.ROOF)
	O.add_gable_roof(st, Vector3(0.0, 4.2, z0), hw, hd, 2.4, roof, wall, K.WALL, K.SHOP, sd, 0.4)
	K.block(st, 0.0, z0 + hd * 0.5 + 0.06, hw * 0.8, 0.12, 2.6, Color(0.2, 0.32, 0.4), K.GLASS, K.SHOP, sd, 0.5, K.GLASS)
	O.add_box(st, Vector3(0.0, 3.2, z0 + hd * 0.5 + 1.1), Vector3(hw * 0.9, 0.14, 2.2), accent, K.TRIM, K.SHOP, sd)
	for i: int in range(4):
		var tx: float = -hw * 0.34 + float(i) * hw * 0.23
		O.add_box(st, Vector3(tx, 0.78, z0 + hd * 0.5 + 1.6), Vector3(0.9, 0.08, 0.9), accent.lightened(0.2), K.TRIM, K.SHOP, sd)
		O.add_box(st, Vector3(tx, 0.4, z0 + hd * 0.5 + 1.6), Vector3(0.1, 0.8, 0.1), Color(0.2, 0.2, 0.2), K.TRIM, K.SHOP, sd)
		O.add_oct_prism(st, Vector3(tx, 0.0, z0 + hd * 0.5 + 3.4), 0.5, 0.15, 6, Color(0.75, 0.7, 0.6), K.TRIM, K.SHOP, sd)
	K.lod(sts, 0.0, z0, hw, hd, 4.2, wall, K.WALL, K.SHOP, sd, roof, 2.4)


static func _office(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var f: int = K.form(int(c["variant"]), 2)
	var floors: int = clampi(int(c["floors"]), 5, 18)
	var stone: Color = ThemeLooks.col(c, "stone").lightened(0.2)
	var copper: Color = ThemeLooks.col(c, "copper")
	var trim: Color = ThemeLooks.col(c, "trim")
	_cobbles(st, lw, ld, sd)
	var hw: float = clampf(lw * 0.84, 10.0, lw - 1.2)
	var hd: float = clampf(ld * 0.7, 10.0, ld - 2.6)
	var z0: float = -ld * 0.5 + hd * 0.5 + 1.0
	var h: float = 3.6 * float(floors)
	K.block(st, 0.0, z0, hw, hd, h, stone, K.STONE, K.OFFICE, sd, 0.0, K.ROOF)
	K.block(st, 0.0, z0 + hd * 0.5 + 1.0, hw * 0.5, 2.0, 0.5, trim, K.STONE, K.OFFICE, sd, 6.0, K.STONE)
	var n: int = 6
	for i: int in range(n):
		K.block(st, -hw * 0.22 + float(i) * (hw * 0.44 / float(n - 1)), z0 + hd * 0.5 + 1.7, 0.55, 0.55, 6.0, trim, K.STONE, K.OFFICE, sd, 0.0, K.STONE)
	O.add_gable_roof(st, Vector3(0.0, 6.5, z0 + hd * 0.5 + 1.0), hw * 0.5, 2.4, 1.6, trim, stone, K.STONE, K.OFFICE, sd, 0.1)
	if f == 0:
		O.add_hip_roof(st, Vector3(0.0, h, z0), hw, hd, 3.2, copper, 0.0, sd, 0.4)
		O.add_oct_prism(st, Vector3(0.0, h + 2.0, z0), 2.4, 2.2, 10, stone, K.STONE, K.OFFICE, sd)
		K.dome(st, Vector3(0.0, h + 4.2, z0), 2.6, 3.2, copper, K.ROOF, sd, 6, 10)
		K.lod(sts, 0.0, z0, hw, hd, h, stone, K.STONE, K.OFFICE, sd, copper, 3.2)
	else:
		O.add_parapet_roof(st, Vector3(0.0, h, z0), hw, hd, Color(0.38, 0.4, 0.42), trim, 1.0, K.OFFICE, sd)
		K.block(st, hw * 0.28, z0, 2.0, 2.0, 12.0, stone, K.STONE, K.OFFICE, sd, h, K.ROOF)
		K.dome(st, Vector3(hw * 0.28, h + 12.0, z0), 1.5, 4.5, copper, K.ROOF, sd, 5, 8, false)
		K.lod(sts, 0.0, z0, hw, hd, h, stone, K.STONE, K.OFFICE, sd, copper)
	K.tree(st, -lw * 0.38, ld * 0.42, 4.2, Color(0.26, 0.38, 0.14), sd)
