class_name ThemeGlass
extends RefCounted
## Glass look: modern villas with cantilevers and pools, stacked glass boxes, terraced apartments with planting,
## curtain-wall towers with setbacks and sky bridges, and glass pavilions for shops.

const K := preload("res://game/buildinggen/theme_kit.gd")
const O := preload("res://game/buildinggen/building_mesh_ops.gd")
const FRAME: Color = Color(0.84, 0.86, 0.87)


static func build(sts: Array[SurfaceTool], c: Dictionary) -> bool:
	match str(c["role"]):
		"low":
			_villa(sts, c)
		"mid":
			_mid(sts, c)
		"tall":
			_tower(sts, c)
		"shop":
			_pavilion(sts, c)
		"kiosk":
			_cube(sts, c)
		"office":
			_office(sts, c)
		_:
			return false
	return true


## A glass-walled volume with a thin white roof slab on top.
static func gbox(st: SurfaceTool, x: float, z: float, w: float, d: float, h: float, y0: float, glass: Color, sd: float, slab_h: float = 0.4) -> void:
	O.add_box(st, Vector3(x, y0 + (h - slab_h) * 0.5, z), Vector3(w, h - slab_h, d), glass, K.GLASS, K.OFFICE, sd, K.GLASS)
	O.add_box(st, Vector3(x, y0 + h - slab_h * 0.5, z), Vector3(w + 0.5, slab_h, d + 0.5), FRAME, K.STONE, K.OFFICE, sd, K.STONE)


static func _paving(st: SurfaceTool, lw: float, ld: float, sd: float) -> void:
	K.slab(st, lw, ld, Color(0.74, 0.76, 0.77), K.STONE, K.OFFICE, sd)


static func _villa(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var rng: RandomNumberGenerator = c["rng"]
	var glass: Color = ThemeLooks.col(c, "glass")
	var wall: Color = ThemeLooks.col(c, "wall")
	K.slab(st, lw, ld, Color(0.34, 0.45, 0.2), K.LAWN, 0.0, sd)
	K.patch(st, 0.0, ld * 0.5 - 2.0, 2.0, 4.0, Color(0.76, 0.77, 0.78), K.STONE, sd)
	var f: int = K.form(int(c["variant"]), 4)
	var hw: float = clampf(lw * 0.7, 6.5, lw - 2.0)
	var hd: float = clampf(ld * 0.46, 5.6, ld - 5.0)
	var z0: float = -ld * 0.5 + hd * 0.5 + 2.6
	var top: float = 3.4
	match f:
		0:
			# A glass ground floor under a white upper box that juts out over the garden.
			gbox(st, 0.0, z0, hw * 0.82, hd * 0.9, 3.2, 0.0, glass, sd)
			O.add_box(st, Vector3(hw * 0.12, 4.6, z0 + 0.6), Vector3(hw * 0.8, 2.6, hd * 0.9 + 1.6), wall, K.WALL, K.STUCCO, sd, K.ROOF)
			O.add_box(st, Vector3(hw * 0.12, 4.6, z0 + hd * 0.45 + 1.42), Vector3(hw * 0.55, 1.4, 0.1), glass.darkened(0.1), K.GLASS, K.OFFICE, sd)
			top = 5.9
		1:
			# A pavilion: glass walls, a big flat roof held up by thin steel columns.
			gbox(st, 0.0, z0, hw * 0.7, hd * 0.8, 3.0, 0.0, glass, sd, 0.3)
			O.add_box(st, Vector3(0.0, 3.4, z0 + 0.4), Vector3(hw * 1.05, 0.35, hd * 1.15), FRAME, K.STONE, K.OFFICE, sd, K.STONE)
			for sx: float in [-1.0, 1.0]:
				O.add_box(st, Vector3(sx * hw * 0.5, 1.6, z0 + hd * 0.55), Vector3(0.14, 3.2, 0.14), Color(0.3, 0.32, 0.34), K.TRIM, K.OFFICE, sd)
			top = 3.6
		2:
			# L-shaped glass house round a swimming pool.
			gbox(st, -hw * 0.25, z0, hw * 0.5, hd * 0.9, 3.2, 0.0, glass, sd)
			gbox(st, hw * 0.1, z0 - hd * 0.3, hw * 0.8, hd * 0.4, 3.2, 0.0, glass, sd)
			K.patch(st, hw * 0.2, z0 + hd * 0.2, hw * 0.4, hd * 0.45, Color(0.2, 0.55, 0.68), K.GLASS, sd)
			K.patch(st, hw * 0.2, z0 + hd * 0.2, hw * 0.4 + 0.8, hd * 0.45 + 0.8, Color(0.82, 0.83, 0.84), K.STONE, sd, 0.1)
			top = 3.4
		_:
			# Two stepped boxes of glass and pale timber with a shallow slanted roof.
			gbox(st, -hw * 0.18, z0, hw * 0.6, hd * 0.9, 3.4, 0.0, glass, sd)
			gbox(st, hw * 0.24, z0 - 0.5, hw * 0.4, hd * 0.8, 5.8, 0.0, glass, sd)
			O.add_box(st, Vector3(hw * 0.24, 2.9, z0 + hd * 0.4 - 0.1), Vector3(hw * 0.38, 5.4, 0.12), Color(0.66, 0.5, 0.34), K.TRIM, K.OFFICE, sd)
			top = 5.8
	O.add_box(st, Vector3(-lw * 0.36, 0.5, ld * 0.5 - 0.4), Vector3(lw * 0.2, 1.0, 0.5), Color(0.3, 0.42, 0.2), K.LAWN, 0.0, sd)
	K.tree(st, lw * 0.38, -ld * 0.1, rng.randf_range(4.0, 5.6), Color(0.28, 0.42, 0.18), sd)
	K.lod(sts, 0.0, z0, hw * 0.8, hd * 0.9, top, glass, K.GLASS, K.OFFICE, sd, FRAME)


static func _mid(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var floors: int = clampi(int(c["floors"]), 3, 6)
	var glass: Color = ThemeLooks.col(c, "glass")
	var f: int = K.form(int(c["variant"]), 3)
	_paving(st, lw, ld, sd)
	var hd: float = clampf(ld * 0.72, 7.0, ld - 1.4)
	var z0: float = -ld * 0.5 + hd * 0.5 + 0.7
	var w: float = clampf(lw * 0.86, 7.0, lw - 1.0)
	var fh: float = 3.3
	if f == 0:
		# Boxes of glass stacked with every floor shifted sideways, so each one has a terrace.
		for i: int in range(floors):
			var off: float = (-1.0 if i % 2 == 0 else 1.0) * w * 0.1
			gbox(st, off, z0, w * 0.8, hd * 0.9, fh, fh * float(i), glass if i % 2 == 0 else glass.lightened(0.08), sd, 0.35)
			K.lod(sts, off, z0, w * 0.8, hd * 0.9, fh * float(i + 1), glass, K.GLASS, K.OFFICE, sd, FRAME)
	elif f == 1:
		# Terraced block: each floor steps back, and every terrace has a planter.
		var d: float = hd
		for i: int in range(floors):
			var zz: float = z0 - (hd - d) * 0.5
			gbox(st, 0.0, zz, w, d, fh, fh * float(i), glass, sd, 0.35)
			K.lod(sts, 0.0, zz, w, d, fh * float(i + 1), glass, K.GLASS, K.OFFICE, sd, FRAME)
			if i > 0:
				O.add_box(st, Vector3(0.0, fh * float(i) + 0.45, zz + d * 0.5 + 0.9), Vector3(w * 0.96, 0.7, 1.0), Color(0.28, 0.46, 0.2), K.LAWN, 0.0, sd)
			d *= 0.88
	else:
		# White frame grid with glass filling the squares, a green courtyard at street level.
		var h: float = fh * float(floors)
		O.add_box(st, Vector3(0.0, h * 0.5, z0), Vector3(w, h, hd), glass, K.GLASS, K.OFFICE, sd, K.GLASS)
		for i: int in range(maxi(3, int(w / 3.2)) + 1):
			K.block(st, -w * 0.5 + float(i) * w / float(maxi(3, int(w / 3.2))), z0 + hd * 0.5 + 0.15, 0.3, 0.3, h, FRAME, K.STONE, K.OFFICE, sd)
		for i: int in range(floors + 1):
			K.block(st, 0.0, z0 + hd * 0.5 + 0.15, w, 0.3, 0.3, FRAME, K.STONE, K.OFFICE, sd, fh * float(i) - 0.15)
		O.add_box(st, Vector3(0.0, h + 0.2, z0), Vector3(w + 0.4, 0.4, hd + 0.4), FRAME, K.STONE, K.OFFICE, sd, K.STONE)
		K.lod(sts, 0.0, z0, w, hd, h, glass, K.GLASS, K.OFFICE, sd, FRAME)
	K.tree(st, -lw * 0.4, ld * 0.42, 3.6, Color(0.28, 0.42, 0.18), sd)


static func _tower(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var floors: int = clampi(int(c["floors"]), 8, 26)
	var f: int = K.form(int(c["variant"]), 4)
	var glass: Color = ThemeLooks.col(c, "glass")
	_paving(st, lw, ld, sd)
	var tw: float = clampf(lw * 0.7, 10.0, lw - 2.0)
	var td: float = clampf(ld * 0.7, 10.0, ld - 2.0)
	var fh: float = 3.4
	var h: float = fh * float(floors)
	K.block(st, 0.0, 0.0, lw * 0.92, ld * 0.8, 4.2, Color(0.72, 0.74, 0.76), K.STONE, K.OFFICE, sd)
	K.block(st, 0.0, ld * 0.4 + 0.05, lw * 0.8, 0.1, 3.4, Color(0.2, 0.34, 0.42), K.GLASS, K.OFFICE, sd, 0.4, K.GLASS)
	K.lod(sts, 0.0, 0.0, lw * 0.92, ld * 0.8, 4.2, Color(0.72, 0.74, 0.76), K.STONE, K.OFFICE, sd, FRAME)
	match f:
		0:
			# Tapering tower: three blocks, each narrower than the last, with a glass pyramid on top.
			var y: float = 4.2
			var w: float = tw
			var d: float = td
			for i: int in range(3):
				var seg: float = (h - 4.2) / 3.0
				gbox(st, 0.0, 0.0, w, d, seg, y, glass, sd, 0.4)
				K.lod(sts, 0.0, 0.0, w, d, y + seg, glass, K.GLASS, K.OFFICE, sd, FRAME)
				y += seg
				w *= 0.8
				d *= 0.8
			K.dome(st, Vector3(0.0, y, 0.0), w * 0.5, 7.0, glass.lightened(0.15), K.GLASS, sd, 6, 4, false)
		1:
			# Twin towers joined by a sky bridge.
			var bw: float = tw * 0.4
			for sx: float in [-1.0, 1.0]:
				var hh: float = h * (1.0 if sx < 0.0 else 0.86)
				gbox(st, sx * tw * 0.3, 0.0, bw, td * 0.9, hh - 4.2, 4.2, glass, sd, 0.4)
				K.lod(sts, sx * tw * 0.3, 0.0, bw, td * 0.9, hh, glass, K.GLASS, K.OFFICE, sd, FRAME)
			gbox(st, 0.0, 0.0, tw * 0.3, td * 0.5, 3.4, h * 0.6, glass.lightened(0.1), sd, 0.4)
			O.add_box(st, Vector3(-tw * 0.3, h + 4.0, 0.0), Vector3(0.2, 8.0, 0.2), Color(0.6, 0.62, 0.65), K.TRIM, K.OFFICE, sd)
		2:
			# Twisting stack: every ten floors the whole block turns a little to one side.
			var y2: float = 4.2
			var n: int = 4
			var seg2: float = (h - 4.2) / float(n)
			for i: int in range(n):
				var off: float = (float(i) - 1.5) * 1.1
				gbox(st, off, off * 0.5, tw * (1.0 - 0.07 * float(i)), td * (1.0 - 0.07 * float(i)), seg2, y2, glass if i % 2 == 0 else glass.lightened(0.08), sd, 0.4)
				K.lod(sts, off, off * 0.5, tw * (1.0 - 0.07 * float(i)), td * (1.0 - 0.07 * float(i)), y2 + seg2, glass, K.GLASS, K.OFFICE, sd, FRAME)
				y2 += seg2
			O.add_box(st, Vector3(0.0, y2 + 4.0, 0.0), Vector3(0.2, 8.0, 0.2), Color(0.6, 0.62, 0.65), K.TRIM, K.OFFICE, sd)
		_:
			# A slender slab with a white lattice on the front and a flat crown.
			gbox(st, 0.0, 0.0, tw * 0.7, td, h - 4.2, 4.2, glass, sd, 0.5)
			for i: int in range(maxi(3, int(tw * 0.7 / 2.4)) + 1):
				K.block(st, -tw * 0.35 + float(i) * tw * 0.7 / float(maxi(3, int(tw * 0.7 / 2.4))), td * 0.5 + 0.3, 0.25, 0.6, h - 4.2, FRAME, K.STONE, K.OFFICE, sd, 4.2)
			K.block(st, 0.0, 0.0, tw * 0.4, td * 0.5, 3.0, Color(0.4, 0.43, 0.46), K.TRIM, K.OFFICE, sd, h)
			K.lod(sts, 0.0, 0.0, tw * 0.7, td, h, glass, K.GLASS, K.OFFICE, sd, FRAME)
	K.tree(st, -lw * 0.4, ld * 0.43, 3.8, Color(0.28, 0.42, 0.18), sd)


static func _pavilion(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var floors: int = clampi(int(c["floors"]), 1, 4)
	var glass: Color = ThemeLooks.col(c, "glass")
	var accent: Color = ThemeLooks.col(c, "accent")
	var f: int = K.form(int(c["variant"]), 3)
	_paving(st, lw, ld, sd)
	var hd: float = clampf(ld * 0.62, 6.0, ld - 3.0)
	var z0: float = -ld * 0.5 + hd * 0.5 + 0.6
	var w: float = lw * 0.9
	var h: float = 4.6 + 3.4 * float(floors - 1)
	if f == 0:
		gbox(st, 0.0, z0, w, hd, h, 0.0, glass, sd, 0.5)
		O.add_box(st, Vector3(0.0, 4.2, z0 + hd * 0.5 + 1.2), Vector3(w * 0.96, 0.25, 2.4), FRAME, K.STONE, K.OFFICE, sd, K.STONE)
		for sx: float in [-1.0, 1.0]:
			O.add_box(st, Vector3(sx * w * 0.46, 2.1, z0 + hd * 0.5 + 2.2), Vector3(0.16, 4.2, 0.16), Color(0.3, 0.32, 0.34), K.TRIM, K.OFFICE, sd)
	elif f == 1:
		# Glass shop under a solid upper box with a sign band.
		gbox(st, 0.0, z0, w, hd, 4.4, 0.0, glass, sd, 0.4)
		K.block(st, 0.0, z0, w * 0.96, hd, h - 4.0, FRAME, K.STONE, K.OFFICE, sd, 4.4)
	else:
		gbox(st, -w * 0.2, z0, w * 0.6, hd, h, 0.0, glass, sd, 0.5)
		gbox(st, w * 0.28, z0 + 0.8, w * 0.4, hd * 0.8, 4.4, 0.0, glass.lightened(0.08), sd, 0.4)
	K.sign(st, 0.0, 4.9 if f != 1 else h - 1.0, z0 + hd * 0.5 + 0.35, w * 0.4, 0.7, accent.lightened(0.1), sd)
	K.tree(st, w * 0.5 - 0.8, ld * 0.5 - 0.8, 3.4, Color(0.28, 0.42, 0.18), sd)
	K.lod(sts, 0.0, z0, w, hd, h, glass, K.GLASS, K.OFFICE, sd, FRAME)


static func _cube(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var glass: Color = ThemeLooks.col(c, "glass")
	_paving(st, lw, ld, sd)
	var w: float = clampf(lw * 0.6, 5.0, lw - 2.0)
	var d: float = clampf(ld * 0.4, 4.4, ld - 4.0)
	var z0: float = -ld * 0.5 + d * 0.5 + 1.2
	gbox(st, 0.0, z0, w, d, 3.6, 0.0, glass, sd, 0.4)
	O.add_box(st, Vector3(0.0, 3.5, z0 + d * 0.2), Vector3(w + 3.0, 0.25, d + 2.4), FRAME, K.STONE, K.OFFICE, sd, K.STONE)
	for sx: float in [-1.0, 1.0]:
		O.add_box(st, Vector3(sx * (w * 0.5 + 1.2), 1.7, z0 + d * 0.5 + 0.9), Vector3(0.14, 3.4, 0.14), Color(0.3, 0.32, 0.34), K.TRIM, K.OFFICE, sd)
	K.lod(sts, 0.0, z0, w, d, 3.8, glass, K.GLASS, K.OFFICE, sd, FRAME)


static func _office(sts: Array[SurfaceTool], c: Dictionary) -> void:
	var st: SurfaceTool = sts[0]
	var lw: float = c["lw"]
	var ld: float = c["ld"]
	var sd: float = c["seed"]
	var floors: int = clampi(int(c["floors"]), 5, 24)
	var glass: Color = ThemeLooks.col(c, "glass")
	var f: int = K.form(int(c["variant"]), 3)
	_paving(st, lw, ld, sd)
	var w: float = clampf(lw * 0.82, 10.0, lw - 1.4)
	var d: float = clampf(ld * 0.8, 10.0, ld - 1.4)
	var h: float = 3.6 * float(floors)
	if f == 0:
		gbox(st, 0.0, 0.0, w, d, h, 0.0, glass, sd, 0.6)
		K.block(st, 0.0, 0.0, w * 0.4, d * 0.4, 3.4, Color(0.4, 0.43, 0.46), K.TRIM, K.OFFICE, sd, h)
		K.lod(sts, 0.0, 0.0, w, d, h, glass, K.GLASS, K.OFFICE, sd, FRAME)
	elif f == 1:
		# One half taller than the other with a big diagonal-looking step between them.
		gbox(st, -w * 0.2, 0.0, w * 0.55, d, h, 0.0, glass, sd, 0.5)
		gbox(st, w * 0.28, 0.0, w * 0.45, d, h * 0.6, 0.0, glass.lightened(0.1), sd, 0.5)
		K.block(st, w * 0.28, 0.0, w * 0.4, d * 0.8, 0.5, Color(0.3, 0.46, 0.2), K.LAWN, 0.0, sd, h * 0.6 + 0.1)
		K.lod(sts, -w * 0.2, 0.0, w * 0.55, d, h, glass, K.GLASS, K.OFFICE, sd, FRAME)
		K.lod(sts, w * 0.28, 0.0, w * 0.45, d, h * 0.6, glass, K.GLASS, K.OFFICE, sd, FRAME)
	else:
		# A glass box with a horizontal white fin at every fifth floor and a sloping crown.
		gbox(st, 0.0, 0.0, w, d, h, 0.0, glass, sd, 0.5)
		for i: int in range(5, floors, 5):
			K.block(st, 0.0, 0.0, w + 1.6, d + 1.6, 0.4, FRAME, K.STONE, K.OFFICE, sd, 3.6 * float(i))
		K.dome(st, Vector3(0.0, h, 0.0), w * 0.46, 6.0, glass.lightened(0.12), K.GLASS, sd, 5, 4, false)
		K.lod(sts, 0.0, 0.0, w, d, h, glass, K.GLASS, K.OFFICE, sd, FRAME)
	for sx: float in [-1.0, 1.0]:
		K.tree(st, sx * lw * 0.4, ld * 0.43, 3.8, Color(0.28, 0.42, 0.18), sd)
