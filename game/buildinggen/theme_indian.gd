class_name ThemeIndian
extends RefCounted
## Indian town and city look: painted concrete, flat roofs with black water tanks, balconies, bazaar shops with bright
## signboards, street stalls, chawls with long open galleries, small shikhara temples and mosques, and glass-and-concrete tech parks.

const K := preload("res://game/buildinggen/theme_kit.gd")
const O := preload("res://game/buildinggen/building_mesh_ops.gd")


static func build(sts: Array[SurfaceTool], c: Dictionary) -> bool:
	match str(c["role"]):
		"low":
			_low(sts, c)
		"mid":
			_mid(sts, c)
		"tall":
			_tall(sts, c)
		"shop":
			_bazaar(sts, c)
		"kiosk":
			_kirana(sts, c)
		"office":
			_office(sts, c)
		_:
			return false
	return true


static func _low(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var rng: RandomNumberGenerator = c["rng"]
	var wall: Color = ThemeLooks.col(c, "wall")
	var accent: Color = ThemeLooks.col(c, "accent")
	var trim: Color = ThemeLooks.col(c, "trim")
	var roof: Color = ThemeLooks.col(c, "roof")
	K.slab(st, lw, ld, Color(0.56, 0.50, 0.42), K.STONE, K.STUCCO, sd)
	K.patch(st, 0.0, ld * 0.5 - 2.0, 3.0, 4.0, Color(0.64, 0.60, 0.54), K.STONE, sd)
	var f: int = K.form(int(c["variant"]), 4)
	var hw: float = clampf(lw * 0.72, 6.0, lw - 2.2)
	var hd: float = clampf(ld * 0.58, 5.4, ld - 4.0)
	var z0: float = -ld * 0.5 + hd * 0.5 + 1.6
	if f == 3:
		# One plot in four of this shape is a place of worship; the others stay homes.
		if sd < 0.3:
			_temple(sts, c, hw, hd, z0)
			return
		if sd < 0.55:
			_mosque(sts, c, hw, hd, z0)
			return
	var storeys: int = 2 if f != 2 else 1
	if f == 0 and int(c["tier"]) >= 3:
		storeys = 3
	var h: float = 3.3 * float(storeys)
	K.flat_roofed(st, 0.0, z0, hw, hd, h, wall, K.WALL, K.STUCCO, sd, roof, trim, 0.7)
	O.add_box(st, Vector3(0.0, 0.22, z0), Vector3(hw + 0.2, 0.44, hd + 0.2), Color(0.5, 0.46, 0.42), K.STONE, K.STUCCO, sd)
	O.add_box(st, Vector3(0.0, h - 0.5, z0 + hd * 0.5 + 0.12), Vector3(hw + 0.3, 0.3, 0.3), trim, K.TRIM, K.STUCCO, sd)
	O.add_box(st, Vector3(-hw * 0.18, 1.1, z0 + hd * 0.5 + 0.07), Vector3(1.1, 2.2, 0.14), accent.darkened(0.2), K.TRIM, K.STUCCO, sd)
	if f == 0:
		K.balcony(st, hw * 0.18, z0 + hd * 0.5, hw * 0.46, 1.3, 3.4, trim, accent, K.STUCCO, sd)
		K.tank(st, Vector3(hw * 0.28, h + 0.1, z0 - hd * 0.2), sd)
		O.add_box(st, Vector3(-hw * 0.3, h + 1.2, z0 - hd * 0.2), Vector3(2.0, 2.2, 2.0), wall.darkened(0.06), K.WALL, K.STUCCO, sd, K.ROOF)
	elif f == 1:
		# Haveli: a projecting bay window with its own dome and a pavilion on each roof corner.
		O.add_box(st, Vector3(0.0, 4.6, z0 + hd * 0.5 + 0.6), Vector3(hw * 0.32, 2.5, 1.3), trim, K.STONE, K.STUCCO, sd, K.STONE)
		K.dome(st, Vector3(0.0, 5.85, z0 + hd * 0.5 + 0.6), hw * 0.15, 1.3, accent, K.STONE, sd, 5, 8)
		K.chhatri(st, Vector3(-hw * 0.38, h + 0.1, z0 - hd * 0.3), 2.0, trim, accent, sd)
		K.chhatri(st, Vector3(hw * 0.38, h + 0.1, z0 - hd * 0.3), 2.0, trim, accent, sd)
	else:
		# Single storey with a clay-tile porch over the door.
		O.add_gable_roof(st, Vector3(0.0, 2.6, z0 + hd * 0.5 + 1.0), 3.8, 3.2, 1.2, Color(0.64, 0.30, 0.20), trim, K.STONE, K.STUCCO, sd, 0.2)
		for sx: float in [-1.5, 1.5]:
			O.add_box(st, Vector3(sx, 1.3, z0 + hd * 0.5 + 2.4), Vector3(0.28, 2.6, 0.28), trim, K.STONE, K.STUCCO, sd)
		K.tank(st, Vector3(hw * 0.25, h + 0.1, z0 - hd * 0.1), sd)
	K.compound_wall(st, lw, ld, 1.5, wall.lightened(0.1), accent, sd, 3.2)
	K.tree(st, lw * 0.38, -ld * 0.2, rng.randf_range(4.5, 6.0), Color(0.22, 0.38, 0.16), sd)
	K.lod(sts, 0.0, z0, hw, hd, h, wall, K.WALL, K.STUCCO, sd, roof)


static func _temple(sts: Array[SurfaceTool], c: Dictionary, hw: float, hd: float, z0: float) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var stone: Color = Color(0.93, 0.89, 0.80)
	var saffron: Color = Color(0.88, 0.45, 0.12)
	O.add_box(st, Vector3(0.0, 0.3, z0), Vector3(hw * 0.9, 0.6, hd * 0.9), Color(0.74, 0.70, 0.62), K.STONE, K.STUCCO, sd)
	var sw: float = minf(hw, hd) * 0.5
	K.block(st, 0.0, z0 - 0.4, sw, sw, 3.4, stone, K.STONE, K.STUCCO, sd, 0.6)
	var y: float = 4.0
	var s: float = sw * 0.92
	for i: int in range(5):
		K.block(st, 0.0, z0 - 0.4, s, s, 1.1, stone if i % 2 == 0 else stone.darkened(0.04), K.STONE, K.STUCCO, sd, y)
		y += 1.1
		s *= 0.8
	K.dome(st, Vector3(0.0, y, z0 - 0.4), s * 0.7, 1.0, saffron, K.STONE, sd, 3, 8)
	K.pole(st, Vector3(0.0, y + 0.9, z0 - 0.4), 2.4, Color(0.5, 0.45, 0.4), sd, saffron)
	K.block(st, 0.0, z0 + sw * 0.5 + 1.1, sw * 0.8, 2.2, 2.4, stone, K.STONE, K.STUCCO, sd, 0.6)
	O.add_gable_roof(st, Vector3(0.0, 3.0, z0 + sw * 0.5 + 1.1), sw * 0.8, 2.2, 1.0, saffron, stone, K.STONE, K.STUCCO, sd, 0.2)
	K.compound_wall(st, lw, ld, 1.2, stone, saffron, sd, 3.4)
	K.tree(st, -lw * 0.36, -ld * 0.1, 6.0, Color(0.20, 0.36, 0.14), sd)
	K.lod(sts, 0.0, z0 - 0.4, sw, sw, 8.0, stone, K.STONE, K.STUCCO, sd, saffron, 0.0)


## A small mosque: a white prayer hall with a green dome, three arched doors and two slim minarets.
static func _mosque(sts: Array[SurfaceTool], c: Dictionary, hw: float, hd: float, z0: float) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var white: Color = Color(0.94, 0.93, 0.88)
	var green: Color = Color(0.10, 0.46, 0.30)
	var w: float = minf(hw * 0.86, lw - 2.6)
	var d: float = hd * 0.8
	K.block(st, 0.0, z0, w, d, 4.4, white, K.STONE, K.STUCCO, sd)
	K.block(st, 0.0, z0, w + 0.3, d + 0.3, 0.4, green, K.TRIM, K.STUCCO, sd, 4.4)
	for i: int in range(3):
		var x: float = (float(i) - 1.0) * w * 0.3
		var tall: float = 3.2 if i == 1 else 2.4
		O.add_box(st, Vector3(x, tall * 0.5, z0 + d * 0.5 + 0.06), Vector3(w * 0.18, tall, 0.12), green.darkened(0.35), K.TRIM, K.STUCCO, sd)
		K.dome(st, Vector3(x, tall, z0 + d * 0.5 + 0.02), w * 0.09, 0.6, green.darkened(0.35), K.TRIM, sd, 3, 8)
	O.add_oct_prism(st, Vector3(0.0, 4.8, z0), minf(w, d) * 0.28, 0.9, 10, white, K.STONE, K.STUCCO, sd)
	K.dome(st, Vector3(0.0, 5.7, z0), minf(w, d) * 0.32, 2.6, green, K.STONE, sd, 5, 12)
	K.pole(st, Vector3(0.0, 8.2, z0), 1.3, Color(0.86, 0.68, 0.26), sd)
	for sx: float in [-1.0, 1.0]:
		var at: Vector3 = Vector3(sx * (w * 0.5 + 0.35), 0.0, z0 + d * 0.5 - 0.3)
		O.add_oct_prism(st, at, 0.42, 9.4, 8, white, K.STONE, K.STUCCO, sd)
		O.add_oct_prism(st, at + Vector3(0.0, 7.4, 0.0), 0.68, 0.3, 8, green, K.TRIM, K.STUCCO, sd)
		K.dome(st, at + Vector3(0.0, 9.4, 0.0), 0.55, 1.2, green, K.STONE, sd, 4, 8)
	K.compound_wall(st, lw, ld, 1.2, white, green, sd, 3.4)
	K.lod(sts, 0.0, z0, w, d, 6.0, white, K.STONE, K.STUCCO, sd, green, 0.0)


## A chawl: three or four floors of one-room homes opening on to long shared galleries, under a tiled roof, with washing out.
static func _chawl(sts: Array[SurfaceTool], c: Dictionary, hd: float, z0: float) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var sd: float = c["seed"]
	var floors: int = clampi(int(c["floors"]), 3, 4)
	var wall: Color = ThemeLooks.col(c, "wall")
	var accent: Color = ThemeLooks.col(c, "accent")
	var trim: Color = ThemeLooks.col(c, "trim")
	var tiles: Color = Color(0.60, 0.27, 0.18)
	var w: float = lw - 0.8
	var d: float = hd - 1.4
	var z: float = z0 - 0.7
	var h: float = 3.1 * float(floors)
	K.block(st, 0.0, z, w, d, h, wall, K.WALL, K.STUCCO, sd)
	O.add_gable_roof(st, Vector3(0.0, h, z), w, d + 1.6, 1.9, tiles, wall, K.STONE, K.STUCCO, sd, 0.3)
	var front: float = z + d * 0.5
	var rooms: int = maxi(3, int(w / 3.0))
	for level: int in range(floors):
		var y: float = 3.1 * float(level)
		for i: int in range(rooms):
			var x: float = -w * 0.5 + (float(i) + 0.5) * w / float(rooms)
			O.add_box(st, Vector3(x - 0.4, y + 1.15, front + 0.05), Vector3(0.9, 2.1, 0.1), accent.darkened(0.15), K.TRIM, K.STUCCO, sd)
			if level > 0 and (i + level * 2) % 3 == 0:
				var cloth: Color = [Color(0.86, 0.18, 0.30), Color(0.95, 0.72, 0.10), Color(0.12, 0.48, 0.66), Color(0.93, 0.93, 0.90)][(i + level) % 4] as Color
				O.add_box(st, Vector3(x + 0.6, y + 0.65, front + 1.32), Vector3(1.0, 0.9, 0.05), cloth, K.TRIM, K.STUCCO, sd)
		if level > 0:
			O.add_box(st, Vector3(0.0, y, front + 0.65), Vector3(w, 0.18, 1.3), trim, K.STONE, K.STUCCO, sd)
			O.add_box(st, Vector3(0.0, y + 1.0, front + 1.27), Vector3(w, 0.12, 0.1), accent, K.TRIM, K.STUCCO, sd)
	for i: int in range(rooms + 1):
		var px: float = clampf(-w * 0.5 + float(i) * w / float(rooms), -w * 0.5 + 0.1, w * 0.5 - 0.1)
		O.add_box(st, Vector3(px, h * 0.5, front + 1.22), Vector3(0.14, h, 0.14), trim, K.STONE, K.STUCCO, sd)
	K.tank(st, Vector3(-w * 0.3, h + 1.1, z - d * 0.25), sd)
	K.lod(sts, 0.0, z0, w, hd, h, wall, K.WALL, K.STUCCO, sd, tiles, 1.9)


## A vendor's cart or stall with a bright awning, heaped with fruit and vegetables.
static func _stall(st: SurfaceTool, x: float, z: float, awning: Color, sd: float) -> void:
	var wood: Color = Color(0.45, 0.30, 0.18)
	O.add_box(st, Vector3(x, 0.75, z), Vector3(1.7, 0.16, 1.0), wood, K.TRIM, K.SHOP, sd)
	for sx: float in [-0.7, 0.7]:
		O.add_box(st, Vector3(x + sx, 0.36, z), Vector3(0.1, 0.72, 0.9), wood.darkened(0.25), K.TRIM, K.SHOP, sd)
		O.add_box(st, Vector3(x + sx, 1.45, z - 0.4), Vector3(0.07, 1.3, 0.07), wood, K.TRIM, K.SHOP, sd)
	for i: int in range(3):
		var goods: Color = [Color(0.85, 0.22, 0.12), Color(0.95, 0.70, 0.12), Color(0.30, 0.55, 0.16)][i] as Color
		O.add_box(st, Vector3(x - 0.55 + 0.55 * float(i), 0.98, z), Vector3(0.45, 0.3, 0.75), goods, K.TRIM, K.SHOP, sd)
	O.add_box(st, Vector3(x, 2.15, z - 0.1), Vector3(2.0, 0.1, 1.4), awning, K.TRIM, K.SHOP, sd)


static func _mid(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var floors: int = clampi(int(c["floors"]), 3, 6)
	var f: int = K.form(int(c["variant"]), 4)
	var roof: Color = ThemeLooks.col(c, "roof")
	var trim: Color = ThemeLooks.col(c, "trim")
	var accent: Color = ThemeLooks.col(c, "accent")
	K.slab(st, lw, ld, Color(0.55, 0.50, 0.44), K.STONE, K.STUCCO, sd)
	var hd: float = clampf(ld * 0.74, 7.0, ld - 1.4)
	var z0: float = -ld * 0.5 + hd * 0.5 + 0.6
	if f == 3:
		_chawl(sts, c, hd, z0)
		return
	if f == 0:
		# A row of narrow painted house-fronts, each a different colour and height.
		var n: int = maxi(2, int(lw / 5.0))
		var uw: float = (lw - 0.6) / float(n)
		var tallest: float = 0.0
		for i: int in range(n):
			var wall: Color = ThemeLooks.col(c, "wall")
			var h: float = 3.2 * float(maxi(2, floors - 1 + (i % 2)))
			var x: float = -lw * 0.5 + 0.3 + (float(i) + 0.5) * uw
			K.flat_roofed(st, x, z0, uw - 0.1, hd, h, wall, K.WALL, K.STUCCO, sd + float(i) * 0.07, roof, trim, 0.6)
			K.balcony(st, x, z0 + hd * 0.5, uw * 0.7, 1.0, 3.3, trim, accent, K.STUCCO, sd)
			O.add_box(st, Vector3(x, 1.2, z0 + hd * 0.5 + 0.05), Vector3(uw * 0.7, 2.4, 0.1), accent, K.TRIM, K.STUCCO, sd)
			if i % 2 == 0:
				K.tank(st, Vector3(x, h + 0.1, z0 - hd * 0.2), sd)
			tallest = maxf(tallest, h)
		K.lod(sts, 0.0, z0, lw - 0.6, hd, tallest * 0.9, ThemeLooks.col(c, "wall"), K.WALL, K.STUCCO, sd, roof)
		return
	var wall2: Color = ThemeLooks.col(c, "wall")
	var h2: float = 3.2 * float(floors)
	var w2: float = clampf(lw * 0.86, 7.0, lw - 1.0)
	if f == 1:
		K.flat_roofed(st, 0.0, z0, w2, hd, h2, wall2, K.WALL, K.STUCCO, sd, roof, trim, 0.8)
		K.balcony_grid(st, w2 * 0.9, z0 + hd * 0.5, floors, 3.3, 3.2, maxi(2, int(w2 / 4.2)), trim, accent, K.STUCCO, sd)
		K.block(st, w2 * 0.5 - 0.7, z0 + hd * 0.5 + 0.03, 1.4, 0.12, h2, accent, K.WALL, K.STUCCO, sd)
		for i: int in range(3):
			K.tank(st, Vector3(-w2 * 0.3 + float(i) * 1.9, h2 + 0.1, z0 - hd * 0.2), sd)
		K.block(st, w2 * 0.28, z0 - hd * 0.1, 2.4, 2.4, 2.6, wall2.darkened(0.08), K.WALL, K.STUCCO, sd, h2 + 0.2)
	else:
		# Housing society: two wings round a shared courtyard with a tree.
		var wing: float = w2 * 0.3
		K.flat_roofed(st, -w2 * 0.5 + wing * 0.5, z0, wing, hd, h2, wall2, K.WALL, K.STUCCO, sd, roof, trim, 0.8)
		K.flat_roofed(st, w2 * 0.5 - wing * 0.5, z0, wing, hd, h2, wall2, K.WALL, K.STUCCO, sd, roof, trim, 0.8)
		K.flat_roofed(st, 0.0, z0 - hd * 0.5 + 1.8, w2 - wing * 2.0 + 0.1, 3.6, h2 - 3.2, wall2.lightened(0.05), K.WALL, K.STUCCO, sd, roof, trim, 0.8)
		for sx: float in [-1.0, 1.0]:
			K.balcony(st, sx * (w2 * 0.5 - wing * 0.5), z0 + hd * 0.5, wing * 0.6, 1.0, 3.3, trim, accent, K.STUCCO, sd)
			K.tank(st, Vector3(sx * (w2 * 0.5 - wing * 0.5), h2 + 0.1, z0 - hd * 0.2), sd)
		K.patch(st, 0.0, z0 + 1.0, w2 - wing * 2.0, hd - 2.0, Color(0.30, 0.42, 0.18), K.LAWN, sd)
		K.tree(st, 0.0, z0 + 1.0, 5.2, Color(0.22, 0.38, 0.16), sd)
	K.lod(sts, 0.0, z0, w2, hd, h2, wall2, K.WALL, K.STUCCO, sd, roof)


static func _tall(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var floors: int = clampi(int(c["floors"]), 8, 24)
	var f: int = K.form(int(c["variant"]), 5)
	var wall: Color = ThemeLooks.col(c, "wall")
	var wall2: Color = ThemeLooks.col(c, "wall")
	var accent: Color = ThemeLooks.col(c, "accent")
	var trim: Color = ThemeLooks.col(c, "trim")
	var roof: Color = ThemeLooks.col(c, "roof")
	K.slab(st, lw, ld, Color(0.52, 0.50, 0.46), K.STONE, K.STUCCO, sd)
	var h: float = 3.2 * float(floors) + 4.0
	var tw: float = clampf(lw * 0.7, 9.0, lw - 2.0)
	var td: float = clampf(ld * 0.62, 9.0, ld - 4.0)
	var z0: float = -ld * 0.5 + td * 0.5 + 1.6
	# A two-floor podium for parking and shops under every tall block.
	K.flat_roofed(st, 0.0, z0 + 1.0, lw * 0.9, td + 2.0, 4.6, Color(0.60, 0.58, 0.55), K.STONE, K.SHOP, sd, roof, trim, 0.6)
	if f == 0:
		K.block(st, 0.0, z0, tw, td, h, wall, K.WALL, K.STUCCO, sd, 4.6)
		K.block(st, 0.0, z0 + td * 0.5 + 0.04, 2.4, 0.1, h, accent, K.WALL, K.STUCCO, sd, 4.6)
		K.balcony_grid(st, tw * 0.94, z0 + td * 0.5, floors, 7.2, 3.2, maxi(2, int(tw / 4.0)), trim, accent, K.STUCCO, sd, 1)
		var top: float = h + 4.6
		K.block(st, 0.0, z0, tw, td, 0.9, trim, K.STONE, K.STUCCO, sd, top)
		for i: int in range(3):
			K.tank(st, Vector3(-tw * 0.3 + float(i) * 2.2, top + 0.9, z0 - td * 0.2), sd)
		K.lod(sts, 0.0, z0, tw, td, top, wall, K.WALL, K.STUCCO, sd, roof)
	elif f == 1:
		var aw: float = tw * 0.48
		K.block(st, -tw * 0.26, z0, aw, td, h, wall, K.WALL, K.STUCCO, sd, 4.6)
		K.block(st, tw * 0.26, z0, aw, td, h * 0.78, wall2, K.WALL, K.STUCCO, sd, 4.6)
		K.balcony_grid(st, aw * 0.9, z0 + td * 0.5, floors, 7.2, 3.2, 2, trim, accent, K.STUCCO, sd)
		for sx: float in [-1.0, 1.0]:
			K.tank(st, Vector3(sx * tw * 0.26, h * (1.0 if sx < 0.0 else 0.78) + 4.7, z0 - td * 0.2), sd)
		K.block(st, 0.0, z0, tw * 0.1, td * 0.6, 3.0, accent, K.STONE, K.STUCCO, sd, 4.6 + h * 0.6)
		K.lod(sts, -tw * 0.26, z0, aw, td, h + 4.6, wall, K.WALL, K.STUCCO, sd, roof)
		K.lod(sts, tw * 0.26, z0, aw, td, h * 0.78 + 4.6, wall2, K.WALL, K.STUCCO, sd, roof)
	elif f == 3:
		# Twin towers on a shared podium, joined by a sky-bridge, each topped with a chhatri.
		var bw: float = tw * 0.42
		for sx: float in [-1.0, 1.0]:
			var hh: float = h * (1.0 if sx < 0.0 else 0.88)
			K.block(st, sx * tw * 0.29, z0, bw, td, hh, wall if sx < 0.0 else wall2, K.WALL, K.STUCCO, sd, 4.6)
			K.balcony_grid(st, bw * 0.9, z0 + td * 0.5, floors, 7.2, 3.2, 2, trim, accent, K.STUCCO, sd, 2)
			K.chhatri(st, Vector3(sx * tw * 0.29, hh + 4.6, z0), 2.6, trim, accent, sd)
			K.lod(sts, sx * tw * 0.29, z0, bw, td, hh + 4.6, wall, K.WALL, K.STUCCO, sd, roof)
		K.block(st, 0.0, z0, tw * 0.2, td * 0.5, 3.2, Color(0.30, 0.42, 0.5), K.GLASS, K.OFFICE, sd, 4.6 + h * 0.62)
		K.patch(st, 0.0, z0 + td * 0.5 + 1.2, tw * 0.6, 1.6, Color(0.30, 0.45, 0.2), K.LAWN, sd, 4.75)
	elif f == 4:
		# A terraced tower: it steps back every few floors, each setback a green terrace, with a golden dome on top.
		var y4: float = 4.6
		var w4: float = tw
		var d4: float = td
		for i4: int in range(4):
			var sg: float = h / 4.0
			K.block(st, 0.0, z0 - (td - d4) * 0.5, w4, d4, sg, wall if i4 % 2 == 0 else wall2, K.WALL, K.STUCCO, sd, y4)
			K.balcony_grid(st, w4 * 0.94, z0 - (td - d4) * 0.5 + d4 * 0.5, maxi(2, floors / 4), y4 + 2.6, 3.2, maxi(2, int(w4 / 4.2)), trim, accent, K.STUCCO, sd, 2)
			K.lod(sts, 0.0, z0 - (td - d4) * 0.5, w4, d4, y4 + sg, wall, K.WALL, K.STUCCO, sd, roof)
			y4 += sg
			K.patch(st, 0.0, z0 - (td - d4 * 0.88) * 0.5 + d4 * 0.2, w4 * 0.84, d4 * 0.2, Color(0.28, 0.46, 0.2), K.LAWN, sd, y4 + 0.06)
			w4 *= 0.84
			d4 *= 0.88
		K.dome(st, Vector3(0.0, y4, z0 - td * 0.1), minf(w4, d4) * 0.34, 4.2, Color(0.86, 0.68, 0.26), K.STONE, sd, 5, 10)
	else:
		var y: float = 4.6
		var w: float = tw
		var d: float = td
		var steps: int = 3
		var seg: float = h / float(steps)
		for i: int in range(steps):
			var col: Color = wall if i % 2 == 0 else wall2
			K.block(st, 0.0, z0 - (td - d) * 0.5, w, d, seg, col, K.WALL, K.STUCCO, sd, y)
			K.balcony_grid(st, w * 0.94, z0 - (td - d) * 0.5 + d * 0.5, maxi(2, floors / steps), y + 2.6, 3.2, maxi(2, int(w / 4.2)), trim, accent, K.STUCCO, sd)
			K.lod(sts, 0.0, z0 - (td - d) * 0.5, w, d, y + seg, col, K.WALL, K.STUCCO, sd, roof)
			y += seg
			w *= 0.78
			d *= 0.84
		K.chhatri(st, Vector3(0.0, y, z0 - td * 0.1), 3.0, trim, accent, sd)
		K.tank(st, Vector3(w * 0.3, y, z0 - td * 0.2), sd)
	K.tree(st, lw * 0.38, ld * 0.42, 4.5, Color(0.22, 0.38, 0.16), sd)


static func _bazaar(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var rng: RandomNumberGenerator = c["rng"]
	var f: int = K.form(int(c["variant"]), 3)
	var wall: Color = ThemeLooks.col(c, "wall")
	var trim: Color = ThemeLooks.col(c, "trim")
	var roof: Color = ThemeLooks.col(c, "roof")
	var accent: Color = ThemeLooks.col(c, "accent")
	K.slab(st, lw, ld, Color(0.50, 0.46, 0.41), K.STONE, K.SHOP, sd)
	var hd: float = clampf(ld * 0.7, 6.0, ld - 2.4)
	var z0: float = -ld * 0.5 + hd * 0.5 + 0.4
	var floors: int = clampi(int(c["floors"]), 2, 4)
	var h: float = 4.2 + 3.2 * float(floors - 1)
	var n: int = maxi(2, int(lw / 4.0))
	var uw: float = (lw - 0.4) / float(n)
	if f == 2:
		# A modern market hall: glass front under a big signboard.
		K.flat_roofed(st, 0.0, z0, lw * 0.92, hd, h, wall, K.WALL, K.SHOP, sd, roof, trim, 0.7)
		K.block(st, 0.0, z0 + hd * 0.5 + 0.06, lw * 0.8, 0.12, 3.6, Color(0.20, 0.34, 0.42), K.GLASS, K.SHOP, sd, 0.5)
		K.sign(st, 0.0, h - 0.2, z0 + hd * 0.5 + 0.2, lw * 0.7, 1.6, accent.lightened(0.15), sd)
		O.add_box(st, Vector3(0.0, 4.4, z0 + hd * 0.5 + 1.1), Vector3(lw * 0.86, 0.2, 2.2), accent, K.TRIM, K.SHOP, sd)
		K.tank(st, Vector3(lw * 0.3, h + 0.1, z0 - hd * 0.2), sd)
		K.lod(sts, 0.0, z0, lw * 0.92, hd, h, wall, K.WALL, K.SHOP, sd, roof)
		return
	K.flat_roofed(st, 0.0, z0, lw - 0.4, hd, h, wall, K.WALL, K.SHOP, sd, roof, trim, 0.7)
	for i: int in range(n):
		var x: float = -lw * 0.5 + 0.2 + (float(i) + 0.5) * uw
		var shutter: Color = ThemeLooks.col(c, "accent")
		O.add_box(st, Vector3(x, 1.7, z0 + hd * 0.5 + 0.1), Vector3(uw * 0.8, 3.0, 0.2), shutter, K.TRIM, K.SHOP, sd)
		K.sign(st, x, 3.95, z0 + hd * 0.5 + 0.22, uw * 0.86, 0.9, ThemeLooks.col(c, "wall").lightened(0.1) if rng.randf() < 0.5 else ThemeLooks.col(c, "accent").lightened(0.1), sd)
		if floors > 1:
			K.balcony(st, x, z0 + hd * 0.5, uw * 0.72, 0.9, 4.3, trim, ThemeLooks.col(c, "accent"), K.SHOP, sd)
	if f == 1:
		# Awning stripes over the pavement.
		for i: int in range(n):
			var x2: float = -lw * 0.5 + 0.2 + (float(i) + 0.5) * uw
			O.add_box(st, Vector3(x2, 3.45, z0 + hd * 0.5 + 1.0), Vector3(uw * 0.9, 0.12, 1.8), ThemeLooks.col(c, "accent"), K.TRIM, K.SHOP, sd)
	K.tank(st, Vector3(lw * 0.3, h + 0.1, z0 - hd * 0.2), sd)
	if f == 0:
		var front: float = minf(z0 + hd * 0.5 + 1.7, ld * 0.5 - 0.6)
		for sx: float in [-0.36, -0.1]:
			_stall(st, lw * sx, front, ThemeLooks.col(c, "accent").lightened(0.12), sd)
	K.lod(sts, 0.0, z0, lw - 0.4, hd, h, wall, K.WALL, K.SHOP, sd, roof)


static func _kirana(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var wall: Color = ThemeLooks.col(c, "wall")
	var accent: Color = ThemeLooks.col(c, "accent")
	var trim: Color = ThemeLooks.col(c, "trim")
	var roof: Color = ThemeLooks.col(c, "roof")
	K.slab(st, lw, ld, Color(0.52, 0.48, 0.42), K.STONE, K.SHOP, sd)
	var hw: float = clampf(lw * 0.8, 5.4, lw - 1.0)
	var hd: float = clampf(ld * 0.5, 5.0, ld - 3.4)
	var z0: float = -ld * 0.5 + hd * 0.5 + 0.5
	K.flat_roofed(st, 0.0, z0, hw, hd, 4.4, wall, K.WALL, K.SHOP, sd, roof, trim, 0.5)
	O.add_box(st, Vector3(0.0, 1.8, z0 + hd * 0.5 + 0.1), Vector3(hw * 0.84, 3.0, 0.2), accent, K.TRIM, K.SHOP, sd)
	O.add_box(st, Vector3(0.0, 3.4, z0 + hd * 0.5 + 1.0), Vector3(hw * 0.92, 0.14, 2.0), accent.lightened(0.1), K.TRIM, K.SHOP, sd)
	K.sign(st, 0.0, 4.0, z0 + hd * 0.5 + 0.22, hw * 0.8, 0.8, trim, sd)
	for i: int in range(3):
		O.add_box(st, Vector3(-hw * 0.3 + float(i) * 1.0, 0.4, z0 + hd * 0.5 + 0.9), Vector3(0.8, 0.8, 0.7), Color(0.74, 0.52, 0.22), K.TRIM, K.SHOP, sd)
	# An auto-rickshaw waiting at the kerb.
	var rx: float = lw * 0.5 - 1.5
	O.add_box(st, Vector3(rx, 0.7, ld * 0.5 - 2.2), Vector3(1.2, 0.9, 2.2), Color(0.95, 0.78, 0.12), K.TRIM, K.SHOP, sd)
	O.add_box(st, Vector3(rx, 1.55, ld * 0.5 - 2.4), Vector3(1.2, 0.12, 1.7), Color(0.12, 0.14, 0.12), K.TRIM, K.SHOP, sd)
	for px: float in [-0.55, 0.55]:
		O.add_box(st, Vector3(rx + px, 1.1, ld * 0.5 - 1.55), Vector3(0.08, 0.9, 0.08), Color(0.12, 0.14, 0.12), K.TRIM, K.SHOP, sd)
	K.lod(sts, 0.0, z0, hw, hd, 4.4, wall, K.WALL, K.SHOP, sd, roof)


static func _office(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var f: int = K.form(int(c["variant"]), 4)
	var floors: int = clampi(int(c["floors"]), 5, 22)
	var wall: Color = ThemeLooks.col(c, "stone")
	var accent: Color = ThemeLooks.col(c, "accent")
	var trim: Color = ThemeLooks.col(c, "trim")
	var roof: Color = ThemeLooks.col(c, "roof")
	K.slab(st, lw, ld, Color(0.58, 0.55, 0.50), K.STONE, K.OFFICE, sd)
	K.patch(st, lw * 0.3, ld * 0.38, lw * 0.3, ld * 0.2, Color(0.30, 0.42, 0.18), K.LAWN, sd)
	var hw: float = clampf(lw * 0.82, 10.0, lw - 1.6)
	var hd: float = clampf(ld * 0.66, 10.0, ld - 3.0)
	var z0: float = -ld * 0.5 + hd * 0.5 + 1.2
	var h: float = 3.6 * float(floors)
	var glass: Color = Color(0.22, 0.38, 0.46)
	if f >= 2:
		K.lod(sts, 0.0, z0, hw if f == 3 else r2(hw, hd), hd if f == 3 else r2(hw, hd), h, wall, K.STONE, K.OFFICE, sd, roof)
		_office_special(sts, c, f, hw, hd, z0, h, glass, wall, accent, trim, roof)
		K.tree(st, -lw * 0.36, ld * 0.4, 4.4, Color(0.22, 0.38, 0.16), sd)
		return
	K.block(st, 0.0, z0, hw, hd, h, wall, K.STONE, K.OFFICE, sd)
	if f == 0:
		# Tech park: horizontal ribbons of tinted glass between concrete bands.
		for i: int in range(floors):
			K.block(st, 0.0, z0 + hd * 0.5 + 0.03, hw * 0.94, 0.06, 2.0, glass, K.GLASS, K.OFFICE, sd, 3.6 * float(i) + 1.0)
		K.block(st, hw * 0.5 - 1.2, z0 + hd * 0.5 + 0.12, 2.4, 0.24, h, accent, K.STONE, K.OFFICE, sd)
	else:
		# Corporate tower: concrete sun-shade fins in front of the glass.
		K.block(st, 0.0, z0 + hd * 0.5 + 0.03, hw * 0.96, 0.06, h - 2.0, glass, K.GLASS, K.OFFICE, sd, 1.4)
		var n: int = maxi(4, int(hw / 1.8))
		for i: int in range(n + 1):
			var x: float = -hw * 0.5 + 0.2 + float(i) * ((hw - 0.4) / float(n))
			K.block(st, x, z0 + hd * 0.5 + 0.55, 0.22, 1.1, h, trim, K.STONE, K.OFFICE, sd)
	O.add_parapet_roof(st, Vector3(0.0, h, z0), hw, hd, roof, trim, 0.9, K.OFFICE, sd)
	K.block(st, -hw * 0.2, z0, hw * 0.3, hd * 0.3, 3.0, wall.darkened(0.1), K.STONE, K.OFFICE, sd, h)
	K.pole(st, Vector3(hw * 0.3, h, z0), 6.0, Color(0.6, 0.6, 0.62), sd)
	K.tree(st, -lw * 0.36, ld * 0.4, 4.4, Color(0.22, 0.38, 0.16), sd)
	K.lod(sts, 0.0, z0, hw, hd, h, wall, K.STONE, K.OFFICE, sd, roof)


## Two more office shapes: a round glass tower with sun-shade rings, and a stepped campus block with a green terrace and a crown dome.
static func _office_special(sts: Array[SurfaceTool], c: Dictionary, f: int, hw: float, hd: float, z0: float, h: float, glass: Color, wall: Color, accent: Color, trim: Color, roof: Color) -> void:
	var st: SurfaceTool = sts[0]
	var sd: float = c["seed"]
	var r: float = minf(hw, hd) * 0.5
	if f == 2:
		LandmarkBuilder.add_frustum(st, Vector3(0.0, 0.0, z0), r, r * 0.9, h, 12, glass, K.GLASS)
		for k: int in range(int(h / 3.6)):
			O.add_oct_prism(st, Vector3(0.0, 3.6 * float(k) + 3.4, z0), r * 1.03, 0.3, 12, trim, K.STONE, K.OFFICE, sd)
		K.dome(st, Vector3(0.0, h, z0), r * 0.6, 3.6, accent, K.STONE, sd, 5, 12)
	else:
		var y: float = 0.0
		var w: float = hw
		for i: int in range(3):
			var sg: float = h / 3.0
			K.block(st, hw * 0.1 * float(i), z0, w, hd * (1.0 - 0.15 * float(i)), sg, wall, K.STONE, K.OFFICE, sd, y)
			K.block(st, hw * 0.1 * float(i), z0 + hd * (1.0 - 0.15 * float(i)) * 0.5 + 0.03, w * 0.94, 0.06, sg - 1.6, glass, K.GLASS, K.OFFICE, sd, y + 0.8)
			K.patch(st, -w * 0.2 + hw * 0.1 * float(i), z0, w * 0.5, hd * 0.2, Color(0.3, 0.46, 0.2), K.LAWN, sd, y + sg + 0.06)
			y += sg
			w *= 0.72
		K.chhatri(st, Vector3(hw * 0.2, y, z0), 3.0, trim, accent, sd)


static func r2(a: float, b: float) -> float:
	return minf(a, b) * 0.95
