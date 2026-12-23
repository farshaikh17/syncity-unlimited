class_name ThemeAmerican
extends RefCounted
## American look: clapboard houses with porches and picket fences, brownstone rows with stoops, diners and brick main streets,
## and stepped art-deco and glass skyscrapers.

const K := preload("res://game/buildinggen/theme_kit.gd")
const O := preload("res://game/buildinggen/building_mesh_ops.gd")


static func build(sts: Array[SurfaceTool], c: Dictionary) -> bool:
	match str(c["role"]):
		"low":
			_house(sts, c)
		"mid":
			_mid(sts, c)
		"tall":
			_tall(sts, c)
		"shop":
			_main_street(sts, c)
		"kiosk":
			_diner(sts, c)
		"office":
			_skyscraper(sts, c)
		_:
			return false
	return true


static func _lawn(st: SurfaceTool, lw: float, ld: float, sd: float, ab: bool) -> void:
	K.slab(st, lw, ld, Color(0.27, 0.35, 0.14) if not ab else Color(0.26, 0.27, 0.13), K.LAWN, 0.0, sd)
	K.patch(st, 0.0, ld * 0.5 - 2.2, 1.4, 4.4, Color(0.62, 0.60, 0.56), K.STONE, sd)


static func _house(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var rng: RandomNumberGenerator = c["rng"]
	var ab: bool = c["ab"]
	var wall: Color = ThemeLooks.col(c, "wall")
	var trim: Color = ThemeLooks.col(c, "trim")
	var roof: Color = ThemeLooks.col(c, "roof")
	var accent: Color = ThemeLooks.col(c, "accent")
	_lawn(st, lw, ld, sd, ab)
	var f: int = K.form(int(c["variant"]), 4)
	var hw: float = clampf(lw * 0.66, 6.0, lw - 2.0)
	var hd: float = clampf(ld * 0.5, 5.6, ld - 4.2)
	var z0: float = -ld * 0.5 + hd * 0.5 + 2.2
	var h: float = 3.2
	O.add_box(st, Vector3(0.0, 0.2, z0), Vector3(hw + 0.2, 0.4, hd + 0.2), Color(0.5, 0.48, 0.45), K.STONE, 0.0, sd)
	match f:
		0:
			# Victorian: tall gable, turret with a pointed roof, porch all along the front.
			h = 6.4
			K.block(st, 0.0, z0, hw, hd, h, wall, K.WALL, 0.0, sd)
			O.add_gable_roof(st, Vector3(0.0, h, z0), hw, hd, 3.2, roof, wall, K.WALL, 0.0, sd, 0.5)
			var tx: float = hw * 0.5 - 0.4
			O.add_oct_prism(st, Vector3(tx, 0.0, z0 + hd * 0.5 - 0.2), 1.6, h + 1.0, 8, wall.darkened(0.04), K.WALL, 0.0, sd, K.ROOF)
			K.dome(st, Vector3(tx, h + 1.0, z0 + hd * 0.5 - 0.2), 1.9, 3.4, roof, K.ROOF, sd, 5, 8, false)
			O.add_box(st, Vector3(0.0, 0.45, z0 + hd * 0.5 + 1.0), Vector3(hw * 0.8, 0.3, 2.0), trim, K.TRIM, 0.0, sd)
			O.add_box(st, Vector3(0.0, 2.95, z0 + hd * 0.5 + 1.0), Vector3(hw * 0.84, 0.18, 2.1), roof.darkened(0.05), K.ROOF, 0.0, sd, K.ROOF)
			for sx: float in [-1.0, 0.0, 1.0]:
				O.add_box(st, Vector3(sx * hw * 0.36, 1.7, z0 + hd * 0.5 + 1.9), Vector3(0.16, 2.5, 0.16), trim, K.TRIM, 0.0, sd)
		1:
			# Ranch: one long low house under a wide hip roof, double garage at one end.
			var rw: float = hw * 1.18
			K.block(st, 0.0, z0, rw, hd * 0.9, 3.0, wall, K.WALL, 0.0, sd)
			O.add_hip_roof(st, Vector3(0.0, 3.0, z0), rw, hd * 0.9, 1.6, roof, 0.0, sd, 0.6)
			K.block(st, rw * 0.5 + 1.8, z0 + 0.8, 3.6, hd * 0.8, 2.8, wall.darkened(0.04), K.WALL, 0.0, sd)
			O.add_hip_roof(st, Vector3(rw * 0.5 + 1.8, 2.8, z0 + 0.8), 3.6, hd * 0.8, 1.2, roof, 0.0, sd, 0.4)
			O.add_garage_door(st, Vector3(rw * 0.5 + 1.8, 1.2, z0 + 0.8 + hd * 0.4 + 0.02), 2.8, 2.1, 0.0, sd)
			K.patch(st, rw * 0.5 + 1.8, ld * 0.2, 3.2, ld * 0.5, Color(0.42, 0.41, 0.4), K.STONE, sd)
			if not ab and rng.randf() < 0.6:
				K.parked_car(st, Vector3(rw * 0.5 + 1.8, 0.1, ld * 0.3), ThemeLooks.col(c, "accent").lightened(0.1), sd)
			h = 3.0
		2:
			# Colonial: two floors, shutters, white columns on a central porch, chimneys either side.
			h = 6.2
			K.block(st, 0.0, z0, hw, hd, h, wall, K.BRICK if wall.r > wall.b + 0.12 else K.WALL, 0.0, sd)
			O.add_gable_roof(st, Vector3(0.0, h, z0), hw, hd, 2.4, roof, wall, K.WALL, 0.0, sd, 0.5)
			for sx: float in [-1.0, 1.0]:
				K.block(st, sx * (hw * 0.5 + 0.2), z0 - 0.5, 0.8, 1.2, h + 3.4, wall.darkened(0.12), K.BRICK, 0.0, sd)
				O.add_box(st, Vector3(sx * hw * 0.38, 1.6, z0 + hd * 0.5 + 0.08), Vector3(0.55, 3.0, 0.1), accent, K.TRIM, 0.0, sd)
				O.add_box(st, Vector3(sx * hw * 0.38, 4.8, z0 + hd * 0.5 + 0.08), Vector3(0.55, 2.2, 0.1), accent, K.TRIM, 0.0, sd)
			O.add_box(st, Vector3(0.0, 5.3, z0 + hd * 0.5 + 1.2), Vector3(hw * 0.4, 0.2, 2.4), trim, K.TRIM, 0.0, sd)
			O.add_gable_roof(st, Vector3(0.0, 5.4, z0 + hd * 0.5 + 1.2), hw * 0.4, 2.4, 1.2, roof, trim, K.TRIM, 0.0, sd, 0.1)
			for sx: float in [-0.7, 0.7]:
				O.add_box(st, Vector3(sx * hw * 0.2, 2.7, z0 + hd * 0.5 + 2.0), Vector3(0.28, 5.0, 0.28), trim, K.TRIM, 0.0, sd)
		_:
			# Cape cod: a steep roof with three dormers and a covered porch.
			h = 3.8
			K.block(st, 0.0, z0, hw, hd, h, wall, K.WALL, 0.0, sd)
			O.add_gable_roof(st, Vector3(0.0, h, z0), hw, hd, 3.2, roof, wall, K.WALL, 0.0, sd, 0.5)
			for dx: float in [-1.0, 0.0, 1.0]:
				O.add_dormer(st, Vector3(dx * hw * 0.28, h + 0.9, z0 + hd * 0.2), 1.7, 1.3, 1.6, wall, roof, K.WALL, 0.0, sd)
			K.block(st, 0.0, z0 + hd * 0.5 + 1.0, hw * 0.5, 2.0, 0.4, Color(0.5, 0.42, 0.34), K.TRIM, 0.0, sd)
			O.add_gable_roof(st, Vector3(0.0, 2.9, z0 + hd * 0.5 + 1.0), hw * 0.5, 2.2, 0.9, roof, trim, K.TRIM, 0.0, sd, 0.1)
			K.block(st, -hw * 0.3, z0 - 0.2, 0.8, 1.0, h + 3.4, Color(0.55, 0.3, 0.24), K.BRICK, 0.0, sd)
	O.add_box(st, Vector3(0.0, 1.1, z0 + hd * 0.5 + 0.06), Vector3(1.1, 2.2, 0.14), accent.darkened(0.15), K.TRIM, 0.0, sd)
	K.picket_fence(st, lw, ld, trim, sd, 2.6)
	K.tree(st, -lw * 0.38, -ld * 0.05, rng.randf_range(4.5, 6.5), Color(0.24, 0.36, 0.14), sd)
	if f != 1 and not ab and rng.randf() < 0.5:
		K.parked_car(st, Vector3(lw * 0.5 - 2.3, 0.1, ld * 0.2), accent.lightened(0.15), sd)
	K.lod(sts, 0.0, z0, hw * (1.15 if f == 1 else 1.0), hd, h, wall, K.WALL, 0.0, sd, roof, 0.0 if f == 1 else 2.4)


static func _mid(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var f: int = K.form(int(c["variant"]), 4)
	var floors: int = clampi(int(c["floors"]), 3, 6)
	var brown: Color = ThemeLooks.col(c, "brick")
	var trim: Color = ThemeLooks.col(c, "trim")
	var roof: Color = ThemeLooks.col(c, "roof")
	var accent: Color = ThemeLooks.col(c, "accent")
	K.slab(st, lw, ld, Color(0.54, 0.52, 0.48), K.STONE, K.STUCCO, sd)
	var hd: float = clampf(ld * 0.72, 7.0, ld - 1.4)
	var z0: float = -ld * 0.5 + hd * 0.5 + 0.8
	var h: float = 3.2 * float(floors)
	if f == 0:
		# Brownstones: a terrace with high stoops, bay windows and heavy cornices.
		var n: int = maxi(2, int(lw / 5.5))
		var uw: float = (lw - 0.4) / float(n)
		for i: int in range(n):
			var x: float = -lw * 0.5 + 0.2 + (float(i) + 0.5) * uw
			var col: Color = brown if i % 2 == 0 else brown.darkened(0.12)
			K.block(st, x, z0, uw - 0.06, hd, h, col, K.BRICK, K.STUCCO, sd + float(i) * 0.05)
			K.block(st, x, z0 + hd * 0.5 + 0.1, uw - 0.0, 0.5, 0.5, trim, K.STONE, K.STUCCO, sd, h - 0.5)
			K.block(st, x, z0 + hd * 0.5 + 0.1, uw - 0.2, 0.4, 0.3, trim, K.STONE, K.STUCCO, sd, 3.3)
			K.block(st, x - uw * 0.2, z0 + hd * 0.5 + 0.5, uw * 0.45, 1.0, h * 0.6, col.lightened(0.05), K.BRICK, K.STUCCO, sd, 1.2)
			for s: int in range(5):
				K.block(st, x + uw * 0.22, z0 + hd * 0.5 + 0.9 + float(4 - s) * 0.0 + 0.4 * float(5 - s) * 0.0, uw * 0.34, 0.5 + 0.35 * float(s), 0.28 * float(s + 1), Color(0.6, 0.58, 0.54), K.STONE, K.STUCCO, sd)
			O.add_box(st, Vector3(x + uw * 0.22, 1.9, z0 + hd * 0.5 + 0.06), Vector3(0.9, 1.8, 0.14), accent, K.TRIM, K.STUCCO, sd)
		O.add_parapet_roof(st, Vector3(0.0, h, z0), lw - 0.4, hd, roof, trim, 0.5, K.STUCCO, sd)
		K.lod(sts, 0.0, z0, lw - 0.4, hd, h, brown, K.BRICK, K.STUCCO, sd, roof)
		return
	if f == 2:
		# Garden apartments: a white clapboard block under a gable roof, with a long front porch on slim columns.
		var cw: float = clampf(lw * 0.86, 8.0, lw - 1.0)
		var white: Color = ThemeLooks.col(c, "wall").lightened(0.12)
		var ch: float = 3.1 * float(mini(floors, 4))
		K.block(st, 0.0, z0, cw, hd, ch, white, K.WALL, 0.0, sd, 0.0, K.ROOF)
		O.add_gable_roof(st, Vector3(0.0, ch, z0), cw, hd, 3.2, roof, white, K.WALL, 0.0, sd, 0.5)
		K.block(st, 0.0, z0 + hd * 0.5 + 1.1, cw * 0.9, 2.2, 0.25, trim, K.STONE, K.STUCCO, sd, 0.0, K.ROOF)
		K.block(st, 0.0, z0 + hd * 0.5 + 1.1, cw * 0.9, 2.2, 0.2, roof, K.ROOF, K.STUCCO, sd, 3.0, K.ROOF)
		for i: int in range(maxi(3, int(cw / 3.0))):
			var px: float = -cw * 0.45 + (cw * 0.9) * float(i) / float(maxi(2, int(cw / 3.0) - 1))
			O.add_box(st, Vector3(px, 1.5, z0 + hd * 0.5 + 2.0), Vector3(0.22, 3.0, 0.22), trim, K.TRIM, K.STUCCO, sd)
		O.add_box(st, Vector3(0.0, 1.1, z0 + hd * 0.5 + 0.06), Vector3(1.2, 2.2, 0.14), accent, K.TRIM, K.STUCCO, sd)
		O.add_box(st, Vector3(cw * 0.3, ch + 2.2, z0 - hd * 0.1), Vector3(0.9, 2.2, 0.9), Color(0.55, 0.32, 0.26), K.BRICK, K.STUCCO, sd)
		K.lod(sts, 0.0, z0, cw, hd, ch, white, K.WALL, 0.0, sd, roof, 3.2)
		return
	if f == 3:
		# Art deco apartments: pale brick with vertical piers, a stepped crown and a canopy over the door.
		var dw: float = clampf(lw * 0.82, 8.0, lw - 1.2)
		var deco: Color = brown.lerp(Color(0.86, 0.80, 0.66), 0.55)
		K.block(st, 0.0, z0, dw, hd, h, deco, K.BRICK, K.STUCCO, sd, 0.0, K.ROOF)
		var np: int = maxi(3, int(dw / 2.6))
		for i: int in range(np + 1):
			K.block(st, -dw * 0.5 + float(i) * dw / float(np), z0 + hd * 0.5 + 0.2, 0.5, 0.4, h + (1.2 if i % 2 == 0 else 0.0), trim, K.STONE, K.STUCCO, sd, 0.0, K.STONE)
		K.block(st, 0.0, z0, dw * 0.7, hd * 0.7, 1.6, trim, K.STONE, K.STUCCO, sd, h, K.ROOF)
		K.block(st, 0.0, z0, dw * 0.4, hd * 0.45, 1.6, trim, K.STONE, K.STUCCO, sd, h + 1.6, K.ROOF)
		O.add_box(st, Vector3(0.0, 2.9, z0 + hd * 0.5 + 0.9), Vector3(2.8, 0.2, 1.8), Color(0.2, 0.34, 0.30), K.TRIM, K.STUCCO, sd)
		O.add_box(st, Vector3(0.0, 1.2, z0 + hd * 0.5 + 0.06), Vector3(1.4, 2.4, 0.14), accent, K.TRIM, K.STUCCO, sd)
		K.lod(sts, 0.0, z0, dw, hd, h + 3.2, deco, K.BRICK, K.STUCCO, sd, roof)
		return
	# Walk-up apartments with a zig-zag steel fire escape and a rooftop water tank.
	var w: float = clampf(lw * 0.84, 7.0, lw - 1.2)
	K.block(st, 0.0, z0, w, hd, h, brown, K.BRICK, K.STUCCO, sd)
	O.add_parapet_roof(st, Vector3(0.0, h, z0), w, hd, roof, trim, 0.7, K.STUCCO, sd)
	var ex: float = w * 0.28
	for fl: int in range(1, floors):
		var y: float = 3.2 * float(fl)
		O.add_box(st, Vector3(ex, y, z0 + hd * 0.5 + 0.7), Vector3(2.4, 0.1, 1.4), Color(0.16, 0.17, 0.18), K.TRIM, K.STUCCO, sd)
		O.add_box(st, Vector3(ex, y + 0.45, z0 + hd * 0.5 + 1.38), Vector3(2.4, 0.9, 0.06), Color(0.16, 0.17, 0.18), K.TRIM, K.STUCCO, sd)
		O.add_box(st, Vector3(ex + (1.0 if fl % 2 == 0 else -1.0), y - 1.6, z0 + hd * 0.5 + 0.9), Vector3(0.35, 3.2, 0.06), Color(0.16, 0.17, 0.18), K.TRIM, K.STUCCO, sd)
	O.add_box(st, Vector3(-w * 0.2, 0.9, z0 + hd * 0.5 + 0.07), Vector3(1.1, 1.8, 0.14), accent, K.TRIM, K.STUCCO, sd)
	O.add_water_tower(st, Vector3(-w * 0.22, h, z0 - hd * 0.2), K.STUCCO, sd)
	K.lod(sts, 0.0, z0, w, hd, h, brown, K.BRICK, K.STUCCO, sd, roof)


static func _tall(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var f: int = K.form(int(c["variant"]), 5)
	var floors: int = clampi(int(c["floors"]), 8, 26)
	var wall: Color = ThemeLooks.col(c, "stone")
	var brick: Color = ThemeLooks.col(c, "brick")
	var roof: Color = ThemeLooks.col(c, "roof")
	var trim: Color = ThemeLooks.col(c, "trim")
	K.slab(st, lw, ld, Color(0.55, 0.53, 0.5), K.STONE, K.OFFICE, sd)
	var tw: float = clampf(lw * 0.76, 10.0, lw - 2.0)
	var td: float = clampf(ld * 0.7, 10.0, ld - 2.0)
	var h: float = 3.3 * float(floors)
	var z0: float = -ld * 0.5 + td * 0.5 + 1.0
	if f == 0:
		# Setback apartment tower, brick with a stone crown and a rooftop water tank.
		var y: float = 0.0
		var w: float = tw
		var d: float = td
		for i: int in range(3):
			var seg: float = h * (0.45 if i == 0 else 0.3 if i == 1 else 0.25)
			K.block(st, 0.0, z0 - (td - d) * 0.5, w, d, seg, brick if i < 2 else wall, K.BRICK if i < 2 else K.STONE, K.STUCCO, sd, y)
			K.block(st, 0.0, z0 - (td - d) * 0.5, w + 0.5, d + 0.5, 0.5, trim, K.STONE, K.STUCCO, sd, y + seg - 0.5)
			K.lod(sts, 0.0, z0 - (td - d) * 0.5, w, d, y + seg, brick, K.BRICK, K.STUCCO, sd, roof)
			y += seg
			w *= 0.78
			d *= 0.8
		O.add_water_tower(st, Vector3(0.0, y, z0 - td * 0.1), K.STUCCO, sd)
	elif f == 1:
		# Slab with vertical piers and a flat top.
		K.block(st, 0.0, z0, tw, td, h, wall, K.STONE, K.OFFICE, sd)
		var n: int = maxi(3, int(tw / 3.0))
		for i: int in range(n + 1):
			K.block(st, -tw * 0.5 + float(i) * tw / float(n), z0 + td * 0.5 + 0.2, 0.4, 0.4, h, trim, K.STONE, K.OFFICE, sd)
		K.block(st, 0.0, z0, tw * 0.5, td * 0.5, 3.6, wall.darkened(0.1), K.STONE, K.OFFICE, sd, h)
		O.add_box(st, Vector3(tw * 0.2, h + 6.0, z0), Vector3(0.2, 6.0, 0.2), Color(0.5, 0.5, 0.52), K.TRIM, K.OFFICE, sd)
		K.lod(sts, 0.0, z0, tw, td, h + 3.6, wall, K.STONE, K.OFFICE, sd, roof)
	elif f == 3:
		# Stepped art deco tower: four setbacks in pale stone, corner fins and a needle on top.
		var y3: float = 0.0
		var w3: float = tw
		var d3: float = td
		for i: int in range(4):
			var seg3: float = h * (0.34 if i == 0 else 0.26 if i == 1 else 0.2 if i == 2 else 0.14)
			K.block(st, 0.0, z0, w3, d3, seg3, wall.lightened(0.04 * float(i)), K.STONE, K.OFFICE, sd, y3)
			K.block(st, 0.0, z0, w3 + 0.5, d3 + 0.5, 0.5, trim, K.STONE, K.OFFICE, sd, y3 + seg3 - 0.5)
			for sx: float in [-1.0, 1.0]:
				K.block(st, sx * w3 * 0.5, z0 + d3 * 0.5, 0.7, 0.7, seg3 + 1.0, trim, K.STONE, K.OFFICE, sd, y3)
			y3 += seg3
			w3 *= 0.74
			d3 *= 0.76
		O.add_oct_prism(st, Vector3(0.0, y3, z0), 1.4, 4.0, 8, trim, K.STONE, K.OFFICE, sd)
		O.add_box(st, Vector3(0.0, y3 + 9.0, z0), Vector3(0.22, 10.0, 0.22), Color(0.6, 0.6, 0.62), K.TRIM, K.OFFICE, sd)
		K.lod(sts, 0.0, z0, tw * 0.9, td * 0.9, h * 0.8, wall, K.STONE, K.OFFICE, sd, roof)
	elif f == 4:
		# Glass shaft on a stone podium, with a plant room on the roof.
		var pod: float = 8.0
		K.block(st, 0.0, z0, tw, td, pod, wall, K.STONE, K.OFFICE, sd)
		K.block(st, 0.0, z0, tw * 0.74, td * 0.74, h - pod, Color(0.30, 0.46, 0.58), K.GLASS, K.OFFICE, sd, pod)
		for i: int in range(1, maxi(2, int(tw * 0.74 / 3.2))):
			K.block(st, -tw * 0.37 + float(i) * tw * 0.74 / float(maxi(2, int(tw * 0.74 / 3.2))), z0 + td * 0.37 + 0.1, 0.18, 0.2, h - pod, trim, K.STONE, K.OFFICE, sd, pod)
		K.block(st, 0.0, z0, tw * 0.4, td * 0.4, 3.4, wall.darkened(0.12), K.STONE, K.OFFICE, sd, h)
		K.lod(sts, 0.0, z0, tw * 0.9, td * 0.9, h, Color(0.34, 0.5, 0.6), K.GLASS, K.OFFICE, sd, roof)
	else:
		K.block(st, 0.0, z0, tw, td, h * 0.62, brick, K.BRICK, K.STUCCO, sd)
		K.block(st, -tw * 0.18, z0 - td * 0.1, tw * 0.6, td * 0.7, h * 0.38, wall, K.STONE, K.STUCCO, sd, h * 0.62)
		K.block(st, -tw * 0.18, z0 - td * 0.1, tw * 0.6 + 0.4, td * 0.7 + 0.4, 0.5, trim, K.STONE, K.STUCCO, sd, h * 0.62)
		O.add_oct_prism(st, Vector3(-tw * 0.18, h, z0 - td * 0.1), 1.2, 2.4, 8, wall.lightened(0.1), K.STONE, K.STUCCO, sd)
		K.dome(st, Vector3(-tw * 0.18, h + 2.4, z0 - td * 0.1), 1.3, 4.0, Color(0.36, 0.55, 0.48), K.ROOF, sd, 5, 8, false)
		K.lod(sts, 0.0, z0, tw, td, h * 0.62, brick, K.BRICK, K.STUCCO, sd, roof)
		K.lod(sts, -tw * 0.18, z0 - td * 0.1, tw * 0.6, td * 0.7, h, wall, K.STONE, K.STUCCO, sd, roof)
	K.tree(st, lw * 0.4, ld * 0.42, 4.6, Color(0.24, 0.36, 0.14), sd)


static func _main_street(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var f: int = K.form(int(c["variant"]), 3)
	var floors: int = clampi(int(c["floors"]), 2, 4)
	var brick: Color = ThemeLooks.col(c, "brick")
	var trim: Color = ThemeLooks.col(c, "trim")
	var roof: Color = ThemeLooks.col(c, "roof")
	var accent: Color = ThemeLooks.col(c, "accent")
	K.slab(st, lw, ld, Color(0.55, 0.53, 0.5), K.STONE, K.SHOP, sd)
	var hd: float = clampf(ld * 0.72, 6.0, ld - 2.0)
	var z0: float = -ld * 0.5 + hd * 0.5 + 0.4
	var h: float = 4.6 + 3.2 * float(floors - 1)
	var w: float = lw * 0.94
	K.block(st, 0.0, z0, w, hd, h, brick, K.BRICK, K.SHOP, sd)
	# The street front is higher than the roof behind it, with a cornice: the "false front".
	K.block(st, 0.0, z0 + hd * 0.5 - 0.2, w + 0.2, 0.4, 1.6, brick.lightened(0.04), K.BRICK, K.SHOP, sd, h)
	K.block(st, 0.0, z0 + hd * 0.5 + 0.1, w + 0.5, 0.6, 0.5, trim, K.STONE, K.SHOP, sd, h + 1.3)
	K.block(st, 0.0, z0 + hd * 0.5 + 0.06, w * 0.9, 0.12, 3.2, Color(0.2, 0.32, 0.4), K.GLASS, K.SHOP, sd, 0.5)
	O.add_box(st, Vector3(0.0, 3.9, z0 + hd * 0.5 + 1.0), Vector3(w * 0.92, 0.2, 2.0), accent, K.TRIM, K.SHOP, sd)
	for i: int in range(maxi(3, int(w / 1.2))):
		var x: float = -w * 0.46 + float(i) * (w * 0.92 / float(maxi(3, int(w / 1.2)) - 1))
		O.add_box(st, Vector3(x, 3.55, z0 + hd * 0.5 + 1.9), Vector3(0.9, 0.7, 0.05), accent.lightened(0.2) if i % 2 == 0 else trim, K.TRIM, K.SHOP, sd)
	if f == 1:
		K.sign(st, 0.0, h + 2.2, z0 + hd * 0.5 + 0.2, w * 0.5, 1.4, accent.lightened(0.2), sd)
	elif f == 2:
		# Corner drugstore with a blade sign sticking out.
		O.add_box(st, Vector3(w * 0.42, h * 0.8, z0 + hd * 0.5 + 0.7), Vector3(0.14, 3.0, 1.4), accent.lightened(0.2), K.SIGN, K.SHOP, sd)
	K.tree(st, -w * 0.5 + 1.0, ld * 0.5 - 0.8, 3.6, Color(0.24, 0.36, 0.14), sd)
	K.lod(sts, 0.0, z0, w, hd, h, brick, K.BRICK, K.SHOP, sd, roof)


static func _diner(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var rng: RandomNumberGenerator = c["rng"]
	var accent: Color = ThemeLooks.col(c, "accent")
	K.slab(st, lw, ld, Color(0.29, 0.29, 0.28), K.STONE, K.SHOP, sd)
	var hw: float = clampf(lw * 0.7, 6.0, lw - 2.0)
	var hd: float = clampf(ld * 0.34, 4.0, ld - 6.0)
	var z0: float = -ld * 0.5 + hd * 0.5 + 0.8
	# Chrome-and-red diner: a long low box with a band of windows, a curved roof and a tall neon sign.
	K.block(st, 0.0, z0, hw, hd, 3.2, Color(0.82, 0.83, 0.84), K.TRIM, K.SHOP, sd)
	K.block(st, 0.0, z0 + hd * 0.5 + 0.05, hw * 0.94, 0.1, 1.3, Color(0.14, 0.2, 0.26), K.GLASS, K.SHOP, sd, 1.0)
	K.block(st, 0.0, z0 + hd * 0.5 + 0.08, hw * 1.0, 0.16, 0.5, accent, K.TRIM, K.SHOP, sd, 2.4)
	O.add_box(st, Vector3(0.0, 3.35, z0), Vector3(hw + 0.4, 0.3, hd + 0.4), Color(0.78, 0.79, 0.8), K.TRIM, K.SHOP, sd)
	O.add_gable_roof(st, Vector3(0.0, 3.5, z0), hw * 0.96, hd * 0.9, 0.7, Color(0.7, 0.71, 0.72), Color(0.8, 0.8, 0.8), K.TRIM, K.SHOP, sd, 0.1)
	K.pole(st, Vector3(-hw * 0.5 - 0.6, 0.0, z0 + hd * 0.5 + 1.0), 6.0, Color(0.3, 0.3, 0.32), sd)
	K.sign(st, -hw * 0.5 - 0.6, 6.6, z0 + hd * 0.5 + 1.0, 2.6, 1.5, accent.lightened(0.3), sd)
	for i: int in range(maxi(2, int((lw - 2.0) / 3.0))):
		var sx: float = -lw * 0.5 + 2.0 + float(i) * 3.0
		if absf(sx) < lw * 0.5 - 1.0:
			K.parked_car(st, Vector3(sx, 0.12, ld * 0.5 - 4.0), ThemeLooks.col(c, "accent").lightened(0.1) if rng.randf() < 0.6 else Color(0.8, 0.8, 0.78), sd)
	K.lod(sts, 0.0, z0, hw, hd, 3.8, Color(0.82, 0.83, 0.84), K.TRIM, K.SHOP, sd, Color(0.7, 0.71, 0.72))


static func _skyscraper(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var f: int = K.form(int(c["variant"]), 2)
	var floors: int = clampi(int(c["floors"]), 6, 28)
	var stone: Color = ThemeLooks.col(c, "stone")
	var trim: Color = ThemeLooks.col(c, "trim")
	var roof: Color = ThemeLooks.col(c, "roof")
	K.slab(st, lw, ld, Color(0.56, 0.54, 0.5), K.STONE, K.OFFICE, sd)
	var hw: float = clampf(lw * 0.84, 10.0, lw - 1.2)
	var hd: float = clampf(ld * 0.8, 10.0, ld - 1.2)
	var h: float = 3.6 * float(floors)
	if f == 0:
		# Art-deco skyscraper: three setbacks, stone piers, a lit spire.
		var y: float = 0.0
		var w: float = hw
		var d: float = hd
		for i: int in range(4):
			var seg: float = h * (0.34 if i == 0 else 0.26 if i == 1 else 0.2 if i == 2 else 0.2)
			K.block(st, 0.0, 0.0, w, d, seg, stone.lightened(0.02 * float(i)), K.STONE, K.OFFICE, sd, y)
			for px: float in [-1.0, 1.0]:
				for pz: float in [-1.0, 1.0]:
					K.block(st, px * (w * 0.5 - 0.3), pz * (d * 0.5 - 0.3), 0.7, 0.7, seg + 0.5, trim, K.STONE, K.OFFICE, sd, y)
			K.lod(sts, 0.0, 0.0, w, d, y + seg, stone, K.STONE, K.OFFICE, sd, roof)
			y += seg
			w *= 0.76
			d *= 0.76
		O.add_oct_prism(st, Vector3(0.0, y, 0.0), 1.4, 3.0, 8, trim, K.STONE, K.OFFICE, sd)
		K.dome(st, Vector3(0.0, y + 3.0, 0.0), 1.5, 8.0, Color(0.7, 0.72, 0.74), K.TRIM, sd, 6, 8, false)
		K.sign(st, 0.0, y + 8.0, 0.0, 0.4, 5.0, Color(1.0, 0.86, 0.5), sd)
	else:
		# Steel-and-glass box with a stepped crown and a mechanical penthouse.
		var glass: Color = Color(0.2, 0.34, 0.44)
		K.block(st, 0.0, 0.0, hw * 0.9, hd * 0.9, h, glass, K.GLASS, K.OFFICE, sd, 0.0)
		K.block(st, 0.0, 0.0, hw, hd, 4.0, stone, K.STONE, K.OFFICE, sd)
		O.add_parapet_roof(st, Vector3(0.0, h, 0.0), hw * 0.9, hd * 0.9, roof, Color(0.3, 0.33, 0.36), 1.0, K.OFFICE, sd)
		K.block(st, 0.0, 0.0, hw * 0.5, hd * 0.5, 3.6, Color(0.38, 0.4, 0.43), K.TRIM, K.OFFICE, sd, h)
		K.block(st, 0.0, 0.0, hw * 0.28, hd * 0.28, 3.0, Color(0.5, 0.52, 0.55), K.TRIM, K.OFFICE, sd, h + 3.6)
		O.add_box(st, Vector3(hw * 0.1, h + 12.0, 0.0), Vector3(0.22, 6.0, 0.22), Color(0.55, 0.56, 0.58), K.TRIM, K.OFFICE, sd)
		K.lod(sts, 0.0, 0.0, hw * 0.9, hd * 0.9, h + 4.0, glass, K.GLASS, K.OFFICE, sd, roof)
	for sx: float in [-1.0, 1.0]:
		K.tree(st, sx * lw * 0.38, ld * 0.42, 3.8, Color(0.24, 0.36, 0.14), sd)
