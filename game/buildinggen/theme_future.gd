class_name ThemeFuture
extends RefCounted
## Futuristic look: white domes and pods, spiral and needle towers, terraced sky gardens, and disc-roofed markets. Thin bands
## in cyan, mint, violet or gold glow after dark. Everything is round or stepped, nothing here is a plain box.

const K := preload("res://game/buildinggen/theme_kit.gd")
const O := preload("res://game/buildinggen/building_mesh_ops.gd")


static func build(sts: Array[SurfaceTool], c: Dictionary) -> bool:
	match str(c["role"]):
		"low":
			_pod(sts, c)
		"mid":
			_terrace(sts, c)
		"tall":
			_tower(sts, c)
		"shop":
			_market(sts, c)
		"kiosk":
			_kiosk(sts, c)
		"office":
			_sky_office(sts, c)
		_:
			return false
	return true


static func _ground(st: SurfaceTool, lw: float, ld: float, sd: float, green: Color) -> void:
	K.slab(st, lw, ld, Color(0.80, 0.84, 0.86), K.STONE, K.OFFICE, sd)
	K.patch(st, 0.0, 0.0, lw * 0.9, ld * 0.9, green.darkened(0.25), K.LAWN, sd, 0.1)
	K.patch(st, 0.0, ld * 0.5 - 2.0, 2.4, 4.0, Color(0.86, 0.9, 0.92), K.STONE, sd, 0.12)


## A ring of light round a round tower or dome.
static func ring(st: SurfaceTool, x: float, z: float, y: float, r: float, sides: int, glow: Color, sd: float, h: float = 0.45) -> void:
	O.add_oct_prism(st, Vector3(x, y, z), r, h, sides, glow, K.SIGN, K.OFFICE, sd, K.SIGN)
	# A thin pale lid so the ring reads as a band of light, not a coloured disc.
	O.add_oct_prism(st, Vector3(x, y + h, z), r * 0.985, 0.03, sides, Color(0.88, 0.91, 0.93), K.STONE, K.OFFICE, sd, K.STONE)


static func _pod(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var white: Color = ThemeLooks.col(c, "wall")
	var glass: Color = ThemeLooks.col(c, "glass")
	var glow: Color = ThemeLooks.col(c, "glow")
	var green: Color = ThemeLooks.col(c, "green")
	_ground(st, lw, ld, sd, green)
	var f: int = K.form(int(c["variant"]), 4)
	var r: float = clampf(minf(lw, ld) * 0.3, 3.0, 8.0)
	var z0: float = -ld * 0.5 + r + 2.4
	match f:
		0:
			# A white dome on a glowing base ring, with a solar petal roof.
			O.add_oct_prism(st, Vector3(0.0, 0.0, z0), r * 1.02, 1.6, 14, white, K.STONE, K.STUCCO, sd, K.STONE)
			ring(st, 0.0, z0, 1.2, r * 1.06, 14, glow, sd)
			K.dome(st, Vector3(0.0, 1.6, z0), r, r * 0.9, glass, K.GLASS, sd, 6, 14)
			K.tree(st, r * 0.5, z0 + r * 0.9, 3.0, green, sd)
		1:
			# Two white cubes cut at an angle with glowing seams and a garden on the roof.
			K.block(st, -r * 0.4, z0, r * 1.4, r * 1.5, 3.2, white, K.WALL, K.STUCCO, sd, 0.0, -1.0, green)
			K.block(st, r * 0.5, z0 + 0.4, r * 1.2, r * 1.2, 5.6, white.darkened(0.03), K.WALL, K.STUCCO, sd, 0.0)
			K.block(st, r * 0.5, z0 + 0.4 + r * 0.6 + 0.05, r * 0.9, 0.08, 4.4, glass, K.GLASS, K.OFFICE, sd, 0.6)
			K.block(st, -r * 0.4, z0 + r * 0.75 + 0.05, r * 1.2, 0.1, 0.2, glow, K.SIGN, K.OFFICE, sd, 2.6)
			K.block(st, -r * 0.4, z0, r * 1.2, r * 1.3, 0.4, green, K.LAWN, K.STUCCO, sd, 3.2)
		2:
			# A mushroom: a slender stalk under a wide disc that holds the rooms.
			O.add_oct_prism(st, Vector3(0.0, 0.0, z0), r * 0.35, 4.0, 10, white, K.STONE, K.STUCCO, sd, K.STONE)
			O.add_oct_prism(st, Vector3(0.0, 4.0, z0), r * 1.25, 2.4, 14, white, K.WALL, K.STUCCO, sd, K.LAWN)
			ring(st, 0.0, z0, 4.0, r * 1.28, 14, glow, sd, 0.25)
			K.dome(st, Vector3(0.0, 6.4, z0), r * 0.7, r * 0.6, glass, K.GLASS, sd, 4, 12)
		_:
			# A stepped leaf: each floor sits a little further forward and is topped with planting.
			for i: int in range(3):
				var w: float = r * (2.4 - 0.4 * float(i))
				K.block(st, 0.0, z0 - float(i) * 0.6, w, r * 1.7, 1.6, white if i != 1 else glass, K.WALL if i != 1 else K.GLASS, K.OFFICE, sd, 1.9 * float(i), -1.0, green.darkened(0.1))
				K.block(st, 0.0, z0 - float(i) * 0.6 + r * 0.9, w + 0.6, 0.8, 0.3, green, K.LAWN, K.STUCCO, sd, 1.9 * float(i) + 1.6)
			K.block(st, 0.0, z0 + r * 0.86, r * 2.4, 0.1, 0.2, glow, K.SIGN, K.OFFICE, sd, 1.4)
	K.pole(st, Vector3(lw * 0.4, 0.0, ld * 0.2), 4.5, Color(0.8, 0.85, 0.88), sd)
	ring(st, lw * 0.4, ld * 0.2, 4.5, 0.4, 8, glow, sd, 0.4)
	K.lod(sts, 0.0, z0, r * 2.2, r * 2.0, 4.0 if f != 2 else 7.0, white, K.WALL, K.STUCCO, sd, glass)


static func _terrace(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var floors: int = clampi(int(c["floors"]), 3, 6)
	var white: Color = ThemeLooks.col(c, "wall")
	var glass: Color = ThemeLooks.col(c, "glass")
	var glow: Color = ThemeLooks.col(c, "glow")
	var green: Color = ThemeLooks.col(c, "green")
	_ground(st, lw, ld, sd, green)
	var f: int = K.form(int(c["variant"]), 2)
	var r: float = clampf(minf(lw, ld) * 0.42, 4.0, 14.0)
	var z0: float = -ld * 0.5 + r + 0.8
	var fh: float = 3.3
	if f == 0:
		# Round sky-garden block: each floor a little narrower, with a planted ring and a glowing edge.
		for i: int in range(floors):
			var rr: float = r * (1.0 - 0.09 * float(i))
			O.add_oct_prism(st, Vector3(0.0, fh * float(i), z0), rr, fh - 0.1, 16, white if i % 2 == 0 else glass, K.WALL if i % 2 == 0 else K.GLASS, K.OFFICE, sd, K.LAWN)
			O.add_oct_prism(st, Vector3(0.0, fh * float(i) + fh - 0.3, z0), rr + 0.6, 0.35, 16, green, K.LAWN, K.STUCCO, sd, K.LAWN)
			ring(st, 0.0, z0, fh * float(i) + fh - 0.55, rr + 0.1, 16, glow, sd, 0.2)
			K.lod(sts, 0.0, z0, rr * 1.8, rr * 1.8, fh * float(i + 1), white, K.WALL, K.STUCCO, sd, glass)
	else:
		# A long curved-looking terrace: stacked slabs stepping back, glass fronts, planting along every edge.
		var w: float = clampf(lw * 0.88, 8.0, lw - 1.0)
		var d: float = clampf(ld * 0.68, 7.0, ld - 2.0)
		for i: int in range(floors):
			var dd: float = d * (1.0 - 0.13 * float(i))
			var zz: float = -ld * 0.5 + dd * 0.5 + 1.0
			K.block(st, 0.0, zz, w, dd, fh - 0.3, glass if i % 2 == 1 else white, K.GLASS if i % 2 == 1 else K.WALL, K.OFFICE, sd, fh * float(i), -1.0, green.darkened(0.1))
			K.block(st, 0.0, zz + dd * 0.5 + 0.6, w + 0.4, 1.2, 0.5, green, K.LAWN, K.STUCCO, sd, fh * float(i) + fh - 0.5)
			K.block(st, 0.0, zz + dd * 0.5 + 0.05, w + 0.1, 0.12, 0.18, glow, K.SIGN, K.OFFICE, sd, fh * float(i) + fh - 0.9)
			K.lod(sts, 0.0, zz, w, dd, fh * float(i + 1), white, K.WALL, K.STUCCO, sd, glass)
	K.tree(st, lw * 0.4, ld * 0.42, 3.4, green, sd)


static func _tower(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var floors: int = clampi(int(c["floors"]), 8, 28)
	var white: Color = ThemeLooks.col(c, "wall")
	var glass: Color = ThemeLooks.col(c, "glass")
	var glow: Color = ThemeLooks.col(c, "glow")
	var green: Color = ThemeLooks.col(c, "green")
	_ground(st, lw, ld, sd, green)
	var f: int = K.form(int(c["variant"]), 4)
	var h: float = 3.4 * float(floors)
	var r: float = clampf(minf(lw, ld) * 0.3, 4.0, 10.0)
	var z0: float = -ld * 0.5 + r + 2.0
	O.add_oct_prism(st, Vector3(0.0, 0.0, z0), r * 1.5, 3.0, 16, white, K.STONE, K.OFFICE, sd, K.LAWN)
	ring(st, 0.0, z0, 2.7, r * 1.52, 16, glow, sd, 0.25)
	K.lod(sts, 0.0, z0, r * 2.8, r * 2.8, 3.0, white, K.STONE, K.OFFICE, sd, glass)
	match f:
		0:
			# Spiral tower: round sections stacked one on another, each smaller than the one below, with a light ring at each joint.
			var n: int = 5
			var seg: float = (h - 3.0) / float(n)
			var y: float = 3.0
			for i: int in range(n):
				var rr: float = r * (1.0 - 0.13 * float(i))
				var ox: float = sin(float(i) * 1.1) * r * 0.18
				O.add_oct_prism(st, Vector3(ox, y, z0), rr, seg - 0.2, 14, glass if i % 2 == 0 else white, K.GLASS if i % 2 == 0 else K.WALL, K.OFFICE, sd, K.ROOF)
				ring(st, ox, z0, y + seg - 0.45, rr + 0.15, 14, glow, sd, 0.28)
				K.lod(sts, ox, z0, rr * 1.8, rr * 1.8, y + seg, glass, K.GLASS, K.OFFICE, sd, white)
				y += seg
			K.dome(st, Vector3(0.0, y, z0), r * 0.5, 7.0, white, K.WALL, sd, 6, 10, false)
		1:
			# Needle: a slim glass tower with a glowing spine and a wide observation disc near the top.
			O.add_oct_prism(st, Vector3(0.0, 3.0, z0), r * 0.62, h - 3.0, 12, glass, K.GLASS, K.OFFICE, sd, K.ROOF)
			for i: int in range(4):
				var a: float = float(i) * TAU / 4.0 + 0.4
				O.add_box(st, Vector3(cos(a) * r * 0.64, 3.0 + (h - 3.0) * 0.5, z0 + sin(a) * r * 0.64), Vector3(0.28, h - 3.0, 0.28), glow, K.SIGN, K.OFFICE, sd)
			O.add_oct_prism(st, Vector3(0.0, h * 0.72, z0), r * 1.5, 2.4, 16, white, K.WALL, K.OFFICE, sd, K.LAWN)
			ring(st, 0.0, z0, h * 0.72 + 0.1, r * 1.53, 16, glow, sd, 0.4)
			K.dome(st, Vector3(0.0, h, z0), r * 0.4, 12.0, white, K.WALL, sd, 6, 8, false)
			K.lod(sts, 0.0, z0, r * 1.2, r * 1.2, h, glass, K.GLASS, K.OFFICE, sd, white)
			K.lod(sts, 0.0, z0, r * 3.0, r * 3.0, h * 0.72 + 2.4, white, K.WALL, K.OFFICE, sd, white)
		2:
			# Twin spires with a glowing ring bridge halfway up.
			for sx: float in [-1.0, 1.0]:
				var hh: float = h * (1.0 if sx < 0.0 else 0.82)
				O.add_oct_prism(st, Vector3(sx * r * 0.95, 3.0, z0), r * 0.55, hh - 3.0, 12, glass, K.GLASS, K.OFFICE, sd, K.ROOF)
				ring(st, sx * r * 0.95, z0, 3.0, r * 0.58, 12, glow, sd, 0.4)
				K.dome(st, Vector3(sx * r * 0.95, hh, z0), r * 0.4, 8.0, white, K.WALL, sd, 5, 8, false)
				K.lod(sts, sx * r * 0.95, z0, r * 1.1, r * 1.1, hh, glass, K.GLASS, K.OFFICE, sd, white)
			K.block(st, 0.0, z0, r * 1.4, r * 0.6, 2.6, white, K.WALL, K.OFFICE, sd, h * 0.55, K.ROOF)
			K.block(st, 0.0, z0 + r * 0.3 + 0.05, r * 1.2, 0.1, 0.4, glow, K.SIGN, K.OFFICE, sd, h * 0.55 + 1.2)
		_:
			# Bio tower: a stack of round decks, each wider than the one below, covered in hanging gardens.
			var n2: int = 6
			var seg2: float = (h - 3.0) / float(n2)
			var y2: float = 3.0
			for i: int in range(n2):
				var rr2: float = r * (0.7 + 0.08 * float(i) * (1.0 if i < 4 else -1.0 if i == 5 else 0.5))
				O.add_oct_prism(st, Vector3(0.0, y2, z0), rr2, seg2 - 0.5, 14, glass, K.GLASS, K.OFFICE, sd, K.ROOF)
				O.add_oct_prism(st, Vector3(0.0, y2 + seg2 - 0.5, z0), rr2 + 0.9, 0.5, 14, green, K.LAWN, K.STUCCO, sd, K.LAWN)
				K.lod(sts, 0.0, z0, rr2 * 1.8, rr2 * 1.8, y2 + seg2, glass, K.GLASS, K.OFFICE, sd, green)
				y2 += seg2
			ring(st, 0.0, z0, y2 - 0.3, r * 0.9, 14, glow, sd, 0.3)
			O.add_box(st, Vector3(0.0, y2 + 4.0, z0), Vector3(0.2, 8.0, 0.2), glow, K.SIGN, K.OFFICE, sd)
	K.tree(st, lw * 0.4, ld * 0.43, 3.6, green, sd)


static func _market(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var white: Color = ThemeLooks.col(c, "wall")
	var glass: Color = ThemeLooks.col(c, "glass")
	var glow: Color = ThemeLooks.col(c, "glow")
	var green: Color = ThemeLooks.col(c, "green")
	var f: int = K.form(int(c["variant"]), 3)
	_ground(st, lw, ld, sd, green)
	var r: float = clampf(minf(lw, ld) * 0.38, 3.4, 11.0)
	var z0: float = -ld * 0.5 + r + 1.4
	var floors: int = clampi(int(c["floors"]), 1, 4)
	if f == 0:
		# Disc market: a wide round roof on pillars over a glass hall, with a glowing rim.
		O.add_oct_prism(st, Vector3(0.0, 0.0, z0), r * 0.8, 3.6, 14, glass, K.GLASS, K.OFFICE, sd, K.ROOF)
		O.add_oct_prism(st, Vector3(0.0, 3.6, z0), r * 1.3, 0.7, 16, white, K.WALL, K.OFFICE, sd, K.LAWN)
		ring(st, 0.0, z0, 3.7, r * 1.32, 16, glow, sd, 0.3)
		for i: int in range(6):
			var a: float = float(i) * TAU / 6.0
			O.add_box(st, Vector3(cos(a) * r * 1.15, 1.8, z0 + sin(a) * r * 1.15), Vector3(0.22, 3.6, 0.22), white, K.STONE, K.OFFICE, sd)
		K.lod(sts, 0.0, z0, r * 2.6, r * 2.6, 4.3, white, K.WALL, K.OFFICE, sd, glass)
	elif f == 1:
		# Hologram store: a glowing glass cube under a tall sign that floats above it.
		var w: float = r * 2.2
		K.block(st, 0.0, z0, w, r * 1.6, 4.4 + 3.2 * float(floors - 1), glass, K.GLASS, K.OFFICE, sd, 0.0, K.ROOF)
		K.block(st, 0.0, z0, w + 0.5, r * 1.6 + 0.5, 0.4, white, K.WALL, K.OFFICE, sd, 4.0 + 3.2 * float(floors - 1))
		K.sign(st, 0.0, 7.4 + 3.2 * float(floors - 1), z0 + r * 0.6, w * 0.8, 2.4, glow, sd)
		K.lod(sts, 0.0, z0, w, r * 1.6, 4.4 + 3.2 * float(floors - 1), glass, K.GLASS, K.OFFICE, sd, white)
	else:
		# Two round shops joined by a glowing walkway.
		for sx: float in [-1.0, 1.0]:
			O.add_oct_prism(st, Vector3(sx * r * 0.95, 0.0, z0), r * 0.75, 3.8 + 3.0 * float(floors - 1), 12, glass if sx < 0.0 else white, K.GLASS if sx < 0.0 else K.WALL, K.OFFICE, sd, K.LAWN)
			ring(st, sx * r * 0.95, z0, 3.6 + 3.0 * float(floors - 1), r * 0.78, 12, glow, sd, 0.3)
			K.lod(sts, sx * r * 0.95, z0, r * 1.5, r * 1.5, 3.8 + 3.0 * float(floors - 1), glass, K.GLASS, K.OFFICE, sd, white)
		K.block(st, 0.0, z0, r * 1.3, r * 0.6, 0.3, glow, K.SIGN, K.OFFICE, sd, 3.0)
	K.tree(st, lw * 0.4, ld * 0.43, 3.4, green, sd)


static func _kiosk(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var white: Color = ThemeLooks.col(c, "wall")
	var glass: Color = ThemeLooks.col(c, "glass")
	var glow: Color = ThemeLooks.col(c, "glow")
	var green: Color = ThemeLooks.col(c, "green")
	_ground(st, lw, ld, sd, green)
	var r: float = clampf(minf(lw, ld) * 0.22, 2.4, 5.0)
	var z0: float = -ld * 0.5 + r + 1.6
	O.add_oct_prism(st, Vector3(0.0, 0.0, z0), r, 3.0, 12, glass, K.GLASS, K.OFFICE, sd, K.ROOF)
	K.dome(st, Vector3(0.0, 3.0, z0), r * 1.1, r * 0.7, white, K.WALL, sd, 4, 12)
	ring(st, 0.0, z0, 2.7, r * 1.05, 12, glow, sd, 0.25)
	K.sign(st, 0.0, 5.6, z0 + r + 0.2, 2.6, 0.7, glow, sd)
	K.lod(sts, 0.0, z0, r * 2.2, r * 2.2, 4.0, glass, K.GLASS, K.OFFICE, sd, white)


static func _sky_office(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var floors: int = clampi(int(c["floors"]), 6, 26)
	var white: Color = ThemeLooks.col(c, "wall")
	var glass: Color = ThemeLooks.col(c, "glass")
	var glow: Color = ThemeLooks.col(c, "glow")
	var green: Color = ThemeLooks.col(c, "green")
	_ground(st, lw, ld, sd, green)
	var f: int = K.form(int(c["variant"]), 3)
	var h: float = 3.6 * float(floors)
	var r: float = clampf(minf(lw, ld) * 0.34, 4.5, 11.0)
	var z0: float = -ld * 0.5 + r + 1.6
	O.add_oct_prism(st, Vector3(0.0, 0.0, z0), r * 1.3, 3.4, 16, white, K.STONE, K.OFFICE, sd, K.STONE)
	K.lod(sts, 0.0, z0, r * 2.6, r * 2.6, 3.4, white, K.STONE, K.OFFICE, sd, glass)
	if f == 0:
		# Glass drum with a white ring every fourth floor and a glowing crown.
		O.add_oct_prism(st, Vector3(0.0, 3.4, z0), r, h - 3.4, 16, glass, K.GLASS, K.OFFICE, sd, K.ROOF)
		for i: int in range(4, floors, 4):
			O.add_oct_prism(st, Vector3(0.0, 3.6 * float(i), z0), r + 0.5, 0.5, 16, white, K.WALL, K.OFFICE, sd, K.ROOF)
		ring(st, 0.0, z0, h - 0.4, r + 0.3, 16, glow, sd, 0.5)
		K.dome(st, Vector3(0.0, h, z0), r * 0.8, 3.0, white, K.WALL, sd, 4, 12)
		K.lod(sts, 0.0, z0, r * 2.0, r * 2.0, h, glass, K.GLASS, K.OFFICE, sd, white)
	elif f == 1:
		# Two towers joined by a ring near the top.
		for sx: float in [-1.0, 1.0]:
			O.add_oct_prism(st, Vector3(sx * r * 0.9, 3.4, z0), r * 0.55, h - 3.4, 12, glass, K.GLASS, K.OFFICE, sd, K.ROOF)
			K.lod(sts, sx * r * 0.9, z0, r * 1.1, r * 1.1, h, glass, K.GLASS, K.OFFICE, sd, white)
		K.block(st, 0.0, z0, r * 1.6, r * 0.7, 3.0, white, K.WALL, K.OFFICE, sd, h * 0.78, K.ROOF)
		K.block(st, 0.0, z0 + r * 0.35 + 0.05, r * 1.5, 0.1, 0.4, glow, K.SIGN, K.OFFICE, sd, h * 0.78 + 1.4)
		O.add_box(st, Vector3(-r * 0.9, h + 4.0, z0), Vector3(0.2, 8.0, 0.2), glow, K.SIGN, K.OFFICE, sd)
	else:
		# Pyramid of floors: round decks that get smaller as they rise, with a beacon on top.
		var n: int = 6
		var seg: float = (h - 3.4) / float(n)
		var y: float = 3.4
		for i: int in range(n):
			var rr: float = r * (1.0 - 0.14 * float(i))
			O.add_oct_prism(st, Vector3(0.0, y, z0), rr, seg - 0.3, 16, glass if i % 2 == 0 else white, K.GLASS if i % 2 == 0 else K.WALL, K.OFFICE, sd, K.LAWN)
			ring(st, 0.0, z0, y + seg - 0.5, rr + 0.1, 16, glow, sd, 0.2)
			K.lod(sts, 0.0, z0, rr * 1.9, rr * 1.9, y + seg, glass, K.GLASS, K.OFFICE, sd, white)
			y += seg
		O.add_box(st, Vector3(0.0, y + 5.0, z0), Vector3(0.25, 10.0, 0.25), glow, K.SIGN, K.OFFICE, sd)
	K.tree(st, lw * 0.4, ld * 0.43, 3.6, green, sd)
