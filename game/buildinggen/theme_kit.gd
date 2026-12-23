class_name ThemeKit
extends RefCounted
## Small building blocks shared by the city themes: everything is metres, +Z is the street side, the lot is centred on the origin.
## Each helper draws into the full-detail mesh only; lod() adds the plain shapes that far and mid views use.

const O := preload("res://game/buildinggen/building_mesh_ops.gd")
const WALL: float = O.MAT_WALL
const BRICK: float = O.MAT_BRICK
const STONE: float = O.MAT_STONE
const ROOF: float = O.MAT_ROOF
const GLASS: float = O.MAT_GLASS
const LAWN: float = O.MAT_LAWN
const TRIM: float = O.MAT_TRIM
const SIGN: float = O.MAT_SIGN

const STUCCO: float = 0.3 ## style_c for painted walls: windows, no plank lines
const SHOP: float = 0.45
const OFFICE: float = 0.85


## A box standing on the ground (or on y0) with its footprint centred at (x, z).
static func block(st: SurfaceTool, x: float, z: float, w: float, d: float, h: float, col: Color, mat: float, style_c: float, seed_f: float, y0: float = 0.0, top_mat: float = -1.0, cap: Color = Color(0.36, 0.37, 0.38)) -> void:
	O.add_box(st, Vector3(x, y0 + h * 0.5, z), Vector3(w, h, d), col, mat, style_c, seed_f, top_mat if top_mat >= 0.0 else ROOF)
	if h > 2.0 and w > 2.0 and d > 2.0 and top_mat < 0.0:
		# A roof surface of its own, so the top of a painted or brick box doesn't look like another wall.
		O.add_flat_slab(st, Vector3(x, y0 + h + 0.03, z), w - 0.5, d - 0.5, cap, ROOF if cap.g < cap.r + 0.2 else LAWN, style_c, seed_f)


static func slab(st: SurfaceTool, lw: float, ld: float, col: Color, mat: float, style_c: float, seed_f: float, y: float = 0.08) -> void:
	O.add_flat_slab(st, Vector3(0.0, y, 0.0), lw, ld, col, mat, style_c, seed_f)


static func patch(st: SurfaceTool, x: float, z: float, w: float, d: float, col: Color, mat: float, seed_f: float, y: float = 0.11) -> void:
	O.add_flat_slab(st, Vector3(x, y, z), w, d, col, mat, 0.3, seed_f)


## Plain shapes for the middle and far views so a themed block still reads from high up.
static func lod(sts: Array[SurfaceTool], x: float, z: float, w: float, d: float, h: float, wall: Color, mat: float, style_c: float, seed_f: float, roof: Color, ridge: float = 0.0) -> void:
	for i: int in [1, 2]:
		O.add_box(sts[i], Vector3(x, h * 0.5, z), Vector3(w, h, d), wall, mat, style_c, seed_f, ROOF)
		if ridge > 0.0:
			O.add_gable_roof(sts[i], Vector3(x, h, z), w, d, ridge, roof, wall, mat, style_c, seed_f, 0.15)
		else:
			O.add_box(sts[i], Vector3(x, h + 0.15, z), Vector3(w, 0.3, d), roof, ROOF, style_c, seed_f, ROOF)
			if h > 16.0 and w > 4.0 and d > 4.0:
				# A crown, so a tall block's top reads from high up: a pale cap and a dark service box on it.
				O.add_box(sts[i], Vector3(x, h + 0.6, z), Vector3(w * 1.04, 0.7, d * 1.04), roof.lightened(0.25), STONE, style_c, seed_f, STONE)
				O.add_box(sts[i], Vector3(x - w * 0.12, h + 2.0, z - d * 0.1), Vector3(w * 0.36, 2.2, d * 0.34), roof.darkened(0.35), TRIM, style_c, seed_f, ROOF)


## A wall of the same box on every side with a darker flat roof and a parapet.
static func flat_roofed(st: SurfaceTool, x: float, z: float, w: float, d: float, h: float, wall: Color, mat: float, style_c: float, seed_f: float, roof: Color, trim: Color, parapet: float = 0.7) -> void:
	block(st, x, z, w, d, h, wall, mat, style_c, seed_f)
	O.add_parapet_roof(st, Vector3(x, h, z), w, d, roof, trim, parapet, style_c, seed_f)


## A balcony slab with a rail, sticking out of the +Z face at height y.
static func balcony(st: SurfaceTool, x: float, z_face: float, w: float, depth: float, y: float, slab_col: Color, rail_col: Color, style_c: float, seed_f: float) -> void:
	O.add_box(st, Vector3(x, y, z_face + depth * 0.5), Vector3(w, 0.16, depth), slab_col, STONE, style_c, seed_f)
	O.add_box(st, Vector3(x, y + 0.5, z_face + depth - 0.05), Vector3(w, 0.9, 0.08), rail_col, TRIM, style_c, seed_f)
	O.add_box(st, Vector3(x - w * 0.5 + 0.05, y + 0.5, z_face + depth * 0.5), Vector3(0.08, 0.9, depth), rail_col, TRIM, style_c, seed_f)
	O.add_box(st, Vector3(x + w * 0.5 - 0.05, y + 0.5, z_face + depth * 0.5), Vector3(0.08, 0.9, depth), rail_col, TRIM, style_c, seed_f)


## A stack of shrinking prisms: a dome when round is true, a cone-like spire otherwise.
static func dome(st: SurfaceTool, base: Vector3, radius: float, height: float, col: Color, mat: float, seed_f: float, steps: int = 6, sides: int = 10, round_profile: bool = true) -> void:
	var h_step: float = height / float(steps)
	for i: int in range(steps):
		var t: float = float(i) / float(steps)
		var r: float = radius * (sqrt(maxf(0.04, 1.0 - t * t)) if round_profile else (1.0 - t * 0.92))
		O.add_oct_prism(st, base + Vector3(0.0, h_step * float(i), 0.0), r, h_step * 1.02, sides, col, mat, 0.3, seed_f, mat)


## Four posts and a dome: a rooftop pavilion.
static func chhatri(st: SurfaceTool, base: Vector3, size: float, col: Color, dome_col: Color, seed_f: float) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			O.add_box(st, base + Vector3(sx * size * 0.42, 0.9, sz * size * 0.42), Vector3(0.18, 1.8, 0.18), col, STONE, 0.3, seed_f)
	O.add_box(st, base + Vector3(0.0, 1.85, 0.0), Vector3(size, 0.16, size), col, STONE, 0.3, seed_f)
	dome(st, base + Vector3(0.0, 1.93, 0.0), size * 0.46, size * 0.55, dome_col, STONE, seed_f, 4, 8)


## A black plastic water tank on a short stand, the kind seen on flat roofs.
static func tank(st: SurfaceTool, base: Vector3, seed_f: float, col: Color = Color(0.12, 0.13, 0.15)) -> void:
	O.add_box(st, base + Vector3(0.0, 0.2, 0.0), Vector3(1.5, 0.4, 1.5), Color(0.55, 0.54, 0.52), STONE, 0.3, seed_f)
	O.add_oct_prism(st, base + Vector3(0.0, 0.4, 0.0), 0.72, 1.15, 10, col, TRIM, 0.3, seed_f, TRIM)
	O.add_oct_prism(st, base + Vector3(0.0, 1.55, 0.0), 0.3, 0.14, 8, col.lightened(0.15), TRIM, 0.3, seed_f)


## A low wall round the street and side edges of a lot, with gate pillars in the middle of the front.
static func compound_wall(st: SurfaceTool, lw: float, ld: float, h: float, col: Color, pillar: Color, seed_f: float, gate: float = 3.0) -> void:
	var fz: float = ld * 0.5 - 0.2
	var fx: float = lw * 0.5 - 0.2
	var half: float = (lw - gate) * 0.5
	for sx: float in [-1.0, 1.0]:
		O.add_box(st, Vector3(sx * (gate * 0.5 + half * 0.5), h * 0.5, fz), Vector3(half, h, 0.3), col, STONE, 0.3, seed_f, STONE)
		O.add_box(st, Vector3(sx * (gate * 0.5), h * 0.5 + 0.35, fz), Vector3(0.5, h + 0.7, 0.5), pillar, STONE, 0.3, seed_f, STONE)
		O.add_box(st, Vector3(sx * fx, h * 0.5, 0.0), Vector3(0.3, h, ld - 0.4), col, STONE, 0.3, seed_f, STONE)
	O.add_box(st, Vector3(0.0, h * 0.5, -fz), Vector3(lw - 0.4, h, 0.3), col, STONE, 0.3, seed_f, STONE)


## A fence of thin pickets or rails along the front of a lot.
static func picket_fence(st: SurfaceTool, lw: float, ld: float, col: Color, seed_f: float, gap_w: float = 2.4) -> void:
	var fz: float = ld * 0.5 - 0.25
	var half: float = (lw - gap_w) * 0.5
	for sx: float in [-1.0, 1.0]:
		O.add_box(st, Vector3(sx * (gap_w * 0.5 + half * 0.5), 0.45, fz), Vector3(half, 0.9, 0.08), col, TRIM, 0.0, seed_f)
		O.add_box(st, Vector3(sx * (gap_w * 0.5 + half * 0.5), 0.2, fz), Vector3(half, 0.12, 0.1), col, TRIM, 0.0, seed_f)


static func tree(st: SurfaceTool, x: float, z: float, h: float, col: Color, seed_f: float) -> void:
	O.add_mini_tree(st, Vector3(x, 0.04, z), h, col, seed_f)


## A flag or pennant pole.
static func pole(st: SurfaceTool, base: Vector3, h: float, col: Color, seed_f: float, flag: Color = Color(0, 0, 0, 0)) -> void:
	O.add_box(st, base + Vector3(0.0, h * 0.5, 0.0), Vector3(0.1, h, 0.1), col, TRIM, 0.3, seed_f)
	if flag.a > 0.0:
		O.add_box(st, base + Vector3(0.55, h - 0.45, 0.0), Vector3(1.0, 0.7, 0.05), flag, SIGN, 0.3, seed_f)


## Signboard lit at night.
static func sign(st: SurfaceTool, x: float, y: float, z: float, w: float, h: float, col: Color, seed_f: float) -> void:
	O.add_box(st, Vector3(x, y, z), Vector3(w, h, 0.14), col, SIGN, SHOP, seed_f)


## Rows of window-like balconies on the +Z face of a tall block: n rows by cols, pale slabs with a dark rail.
static func balcony_grid(st: SurfaceTool, w: float, z_face: float, floors: int, first_floor_h: float, floor_h: float, cols: int, slab_col: Color, rail_col: Color, style_c: float, seed_f: float, every: int = 1) -> void:
	for f: int in range(1, floors, every):
		var y: float = first_floor_h + float(f - 1) * floor_h
		for c: int in range(cols):
			var x: float = -w * 0.5 + (float(c) + 0.5) * (w / float(cols))
			balcony(st, x, z_face, w / float(cols) * 0.62, 1.1, y, slab_col, rail_col, style_c, seed_f)


static func parked_car(st: SurfaceTool, base: Vector3, col: Color, seed_f: float) -> void:
	O.add_mini_car(st, base, col, seed_f)


## Variant dependent choice that is stable for one building shape.
static func form(variant: int, count: int) -> int:
	return posmod(variant, count)


## What fills the front and back of a lot around a taller building or a shop: hedges either side of a path from the street,
## trees at the back, and cars out front for shops and offices. Drawn in the full-detail mesh only.
static func fill_plot(st: SurfaceTool, lw: float, ld: float, role: String, hedge: Color, sd: float, theme: String = "") -> void:
	if theme == "european" or theme == "american":
		lamp(st, (lw * 0.5 - 0.6) * (1.0 if sd < 0.5 else -1.0), ld * 0.5 - 0.35, theme, sd)
	var fz: float = ld * 0.5 - 0.5
	var gap: float = 3.2
	var half: float = (lw - gap) * 0.5 - 0.6
	if role == "mid" or role == "tall" or role == "office":
		for sx: float in [-1.0, 1.0]:
			O.add_box(st, Vector3(sx * (gap * 0.5 + half * 0.5 + 0.3), 0.3, fz), Vector3(half, 0.6, 0.7), hedge, LAWN, 0.3, sd)
		patch(st, 0.0, ld * 0.5 - 2.6, gap * 0.7, 5.0, Color(0.74, 0.72, 0.68), STONE, sd, 0.12)
		for sx: float in [-1.0, 1.0]:
			tree(st, sx * (lw * 0.5 - 1.4), -ld * 0.5 + 1.4, 4.6, hedge.darkened(0.1), sd + sx)
	elif role == "shop" or role == "kiosk":
		patch(st, lw * 0.28, ld * 0.5 - 2.4, lw * 0.36, 4.2, Color(0.34, 0.34, 0.35), STONE, sd, 0.12)
		for i: int in range(2 if role == "shop" else 1):
			var c: Color = Color.from_hsv(fmod(sd * 7.0 + 0.31 * float(i), 1.0), 0.55, 0.7)
			parked_car(st, Vector3(lw * 0.2 + float(i) * 2.6, 0.0, ld * 0.5 - 2.4), c, sd + float(i))
		O.add_box(st, Vector3(-lw * 0.5 + 1.0, 0.3, ld * 0.5 - 0.5), Vector3(1.4, 0.6, 0.6), hedge, LAWN, 0.3, sd)


## A street lamp at the front edge of a lot: a dark cast-iron post with a lantern for the European look, a tall post with a
## curved arm over the street for the American look. The lamp head is a lit sign material, so it glows at night.
static func lamp(st: SurfaceTool, x: float, z: float, theme: String, sd: float) -> void:
	var iron: Color = Color(0.12, 0.13, 0.14)
	var glow: Color = Color(1.0, 0.86, 0.55)
	if theme == "european":
		O.add_box(st, Vector3(x, 0.35, z), Vector3(0.36, 0.7, 0.36), iron, TRIM, 0.3, sd)
		O.add_box(st, Vector3(x, 1.9, z), Vector3(0.12, 2.4, 0.12), iron, TRIM, 0.3, sd)
		O.add_box(st, Vector3(x, 3.4, z), Vector3(0.34, 0.5, 0.34), glow, SIGN, 0.3, sd)
		O.add_box(st, Vector3(x, 3.78, z), Vector3(0.5, 0.12, 0.5), iron, TRIM, 0.3, sd)
	else:
		O.add_box(st, Vector3(x, 2.8, z), Vector3(0.16, 5.6, 0.16), Color(0.36, 0.38, 0.40), TRIM, 0.3, sd)
		O.add_box(st, Vector3(x, 5.5, z + 0.8), Vector3(0.14, 0.14, 1.8), Color(0.36, 0.38, 0.40), TRIM, 0.3, sd)
		O.add_box(st, Vector3(x, 5.36, z + 1.55), Vector3(0.34, 0.16, 0.6), glow, SIGN, 0.3, sd)
