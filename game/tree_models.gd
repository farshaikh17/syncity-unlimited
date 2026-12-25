class_name TreeModels
extends RefCounted
## The shapes of all trees, bushes, rocks and grass, for the wild land and for the streets.
## Trees use stylized low-poly geometry in the clean Quaternius art style:
## volumetric puffy foliage lobes, tiered conifer skirts, slender birch trunks,
## flame-spindle cypresses, and neat clearance street trees.
## Vertex alpha tells the foliage shader what it draws: BROAD leaves (1.0), EVERGREEN needles (0.5), or SOLID bark and stone (0.0).

const BROAD: float = 1.0
const EVERGREEN: float = 0.5
const SOLID: float = 0.0
const BARK: Color = Color(0.34, 0.27, 0.20, SOLID)
const BIRCH_BARK: Color = Color(0.78, 0.76, 0.71, SOLID)
const PINE_BARK: Color = Color(0.30, 0.22, 0.16, SOLID)

const ATLAS_PATH: String = "res://assets/textures/foliage_atlas_512.png"
const BARK_PATH: String = "res://assets/textures/tree_bark_ph_01/color.jpg"

## Quadrant origins retained for backwards compatibility.
const Q_MAPLE: Vector2 = Vector2(0.0, 0.0)
const Q_BIRCH: Vector2 = Vector2(0.5, 0.0)
const Q_PINE: Vector2 = Vector2(0.0, 0.5)
const Q_WILLOW: Vector2 = Vector2(0.5, 0.5)

## Colours as (red, green, blue) on screen. Kept darker than grass, so a tree stands out from its lawn.
const SPECIES_COLOR: Array[Color] = [
	Color(0.23, 0.34, 0.15, BROAD), Color(0.30, 0.40, 0.18, BROAD), Color(0.35, 0.43, 0.21, BROAD),
	Color(0.185, 0.26, 0.14, EVERGREEN), Color(0.21, 0.30, 0.15, EVERGREEN), Color(0.34, 0.43, 0.20, BROAD),
]


## Foliage ShaderMaterial using clean vertex colours and stylized shading.
static func make_material() -> ShaderMaterial:
	return ShaderNoise.make_material("res://game/shaders/foliage.gdshader")


static func species(index: int) -> ArrayMesh:
	var leaf: Color = SPECIES_COLOR[index]
	match index:
		0: return broadleaf(leaf, 6.8, 2.55, Q_MAPLE, 101)
		1: return broadleaf(leaf, 6.1, 2.35, Q_BIRCH, 207)
		2: return birch(leaf)
		3: return pine(leaf)
		4: return cypress(leaf)
	return willow(leaf)


static func broadleaf(leaf_col: Color, h: float, rad: float, _atlas_q: Vector2 = Q_MAPLE, _seed_val: int = 101) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var fork: Vector3 = Vector3(0.04, h * 0.38, -0.02)
	_add_branch(st, Vector3.ZERO, Vector3(0.0, h * 0.15, 0.0), 0.32, 0.22, 6, BARK)
	_add_branch(st, Vector3(0.0, h * 0.15, 0.0), fork, 0.22, 0.18, 6, BARK)

	var limbs: Array[Vector3] = [
		fork + Vector3(rad * 0.45, h * 0.18, rad * 0.25),
		fork + Vector3(-rad * 0.40, h * 0.16, rad * 0.35),
		fork + Vector3(rad * 0.20, h * 0.20, -rad * 0.42),
		fork + Vector3(-rad * 0.35, h * 0.17, -rad * 0.28),
	]
	for tip: Vector3 in limbs:
		_add_branch(st, fork, tip, 0.12, 0.06, 5, BARK)

	# Low-poly volumetric puffy lobes
	# Central dome
	_add_blob(st, Vector3(0.0, h * 0.68, 0.0), Vector3(rad * 0.85, rad * 0.65, rad * 0.85), 6, leaf_col, 4)

	# Perimeter puffs around each limb tip + top
	var puffs: Array[Dictionary] = [
		{"pos": Vector3(rad * 0.60, h * 0.58, rad * 0.32), "sz": Vector3(rad * 0.55, rad * 0.48, rad * 0.55)},
		{"pos": Vector3(-rad * 0.55, h * 0.56, rad * 0.42), "sz": Vector3(rad * 0.52, rad * 0.46, rad * 0.52)},
		{"pos": Vector3(rad * 0.28, h * 0.62, -rad * 0.56), "sz": Vector3(rad * 0.54, rad * 0.48, rad * 0.54)},
		{"pos": Vector3(-rad * 0.48, h * 0.58, -rad * 0.38), "sz": Vector3(rad * 0.50, rad * 0.44, rad * 0.50)},
		{"pos": Vector3(0.0, h * 0.85, 0.0), "sz": Vector3(rad * 0.62, rad * 0.48, rad * 0.62)},
	]
	for puff: Dictionary in puffs:
		var p_col: Color = Color(minf(1.0, leaf_col.r * 1.05), minf(1.0, leaf_col.g * 1.03), minf(1.0, leaf_col.b * 0.98), leaf_col.a)
		_add_blob(st, puff["pos"] as Vector3, puff["sz"] as Vector3, 6, p_col, 3)
	return _finish(st)


static func birch(leaf_col: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var p0: Vector3 = Vector3.ZERO
	var p1: Vector3 = Vector3(0.08, 2.2, -0.06)
	var p2: Vector3 = Vector3(0.16, 4.2, 0.08)
	var p3: Vector3 = Vector3(0.06, 6.0, -0.04)
	_add_branch(st, p0, p1, 0.18, 0.13, 6, BIRCH_BARK)
	_add_branch(st, p1, p2, 0.13, 0.09, 5, BIRCH_BARK)
	_add_branch(st, p2, p3, 0.09, 0.04, 5, BIRCH_BARK)

	var b1: Vector3 = Vector3(0.75, 4.3, 0.45)
	var b2: Vector3 = Vector3(-0.65, 4.6, -0.40)
	_add_branch(st, p1, b1, 0.07, 0.03, 4, BIRCH_BARK)
	_add_branch(st, p2, b2, 0.06, 0.03, 4, BIRCH_BARK)

	var puffs: Array[Dictionary] = [
		{"pos": Vector3(0.10, 4.8, 0.05), "sz": Vector3(1.15, 0.95, 1.15)},
		{"pos": Vector3(0.85, 4.4, 0.50), "sz": Vector3(0.85, 0.75, 0.85)},
		{"pos": Vector3(-0.75, 4.7, -0.45), "sz": Vector3(0.85, 0.75, 0.85)},
		{"pos": Vector3(0.25, 5.8, -0.20), "sz": Vector3(0.95, 0.85, 0.95)},
		{"pos": Vector3(0.06, 6.4, 0.0), "sz": Vector3(0.75, 0.65, 0.75)},
	]
	for puff: Dictionary in puffs:
		_add_blob(st, puff["pos"] as Vector3, puff["sz"] as Vector3, 5, leaf_col, 3)
	return _finish(st)


static func pine(leaf_col: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var h: float = 8.2
	_add_branch(st, Vector3.ZERO, Vector3(0.0, 2.5, 0.0), 0.26, 0.18, 6, PINE_BARK)
	_add_branch(st, Vector3(0.0, 2.5, 0.0), Vector3(0.0, h - 0.5, 0.0), 0.18, 0.04, 5, PINE_BARK)

	var tiers: Array[Vector4] = [
		Vector4(1.6, 3.2, 2.75, 0.40),
		Vector4(3.0, 4.6, 2.25, 0.35),
		Vector4(4.4, 5.9, 1.75, 0.30),
		Vector4(5.7, 7.0, 1.25, 0.25),
		Vector4(6.8, 8.2, 0.75, 0.02),
	]
	for t: Vector4 in tiers:
		_add_conifer_tier(st, t.x, t.y, t.z, t.w, 6, leaf_col)
	return _finish(st)


static func cypress(leaf_col: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var h: float = 8.8
	_add_branch(st, Vector3.ZERO, Vector3(0.0, 1.8, 0.0), 0.20, 0.13, 6, PINE_BARK)
	_add_cypress_spindle(st, 1.6, h - 1.6, 1.10, 6, leaf_col)
	return _finish(st)


static func willow(leaf_col: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var fork: Vector3 = Vector3(0.04, 2.2, -0.03)
	_add_branch(st, Vector3.ZERO, Vector3(0.0, 1.0, 0.0), 0.36, 0.26, 6, BARK)
	_add_branch(st, Vector3(0.0, 1.0, 0.0), fork, 0.26, 0.20, 6, BARK)

	var limbs: Array[Vector3] = [
		Vector3(1.4, 3.2, 0.8),
		Vector3(-1.3, 3.1, 0.9),
		Vector3(0.7, 3.3, -1.3),
		Vector3(-1.0, 3.0, -1.1),
	]
	for tip: Vector3 in limbs:
		_add_branch(st, fork, tip, 0.13, 0.06, 5, BARK)

	# Broad dome
	_add_blob(st, Vector3(0.0, 3.8, 0.0), Vector3(2.2, 1.2, 2.2), 6, leaf_col, 4)

	# Cascading drooping lobes
	for tip: Vector3 in limbs:
		var droop_center: Vector3 = Vector3(tip.x * 1.15, 2.2, tip.z * 1.15)
		_add_blob(st, droop_center, Vector3(0.75, 1.45, 0.75), 5, leaf_col, 3)
	return _finish(st)


static func street_tree() -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var leaf: Color = SPECIES_COLOR[1]
	# Clean clearance trunk (2.8m) so pedestrians and vehicles pass cleanly underneath.
	var fork: Vector3 = Vector3(0.0, 2.7, 0.0)
	_add_branch(st, Vector3.ZERO, Vector3(0.0, 1.4, 0.0), 0.18, 0.14, 6, BARK)
	_add_branch(st, Vector3(0.0, 1.4, 0.0), fork, 0.14, 0.11, 6, BARK)

	var boughs: Array[Vector3] = [
		Vector3(0.65, 3.6, 0.35),
		Vector3(-0.60, 3.5, 0.40),
		Vector3(0.30, 3.7, -0.65),
		Vector3(-0.45, 3.5, -0.50),
	]
	for tip: Vector3 in boughs:
		_add_branch(st, fork, tip, 0.08, 0.04, 4, BARK)

	# Neat rounded crown
	_add_blob(st, Vector3(0.0, 4.1, 0.0), Vector3(1.45, 1.25, 1.45), 6, leaf, 4)
	for tip: Vector3 in boughs:
		_add_blob(st, tip, Vector3(0.70, 0.60, 0.70), 5, leaf, 3)
	return _finish(st)


## One crown on a thin trunk: the same height and width as the full street tree.
static func simple_street_tree() -> ArrayMesh:
	var st: SurfaceTool = _begin()
	_add_cylinder(st, Vector3.ZERO, 0.17, 0.12, 2.8, 3, BARK)
	_add_blob(st, Vector3(0.0, 3.55, 0.0), Vector3(1.70, 1.45, 1.70), 5, SPECIES_COLOR[1], 3)
	return _finish(st)


## White, because each tree brings its own colour. Its alpha reaches the shader the same way.
static func simple_crown(h: float, rad: float) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	_add_cylinder(st, Vector3.ZERO, 0.3, 0.2, h * 0.45, 3, Color(0.62, 0.48, 0.37, SOLID))
	_add_blob(st, Vector3(0.0, h * 0.65, 0.0), Vector3(rad, rad * 0.8, rad), 6, Color.WHITE, 3)
	return _finish(st)


static func simple_cone(h: float, rad: float) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	_add_cone(st, Vector3(0.0, 1.0, 0.0), rad, h - 1.0, 5, Color.WHITE)
	return _finish(st)


static func far_crown(h: float, w: float) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var hw: float = w * 0.5
	# A four-sided crown, a few dots high on screen: rounded a little by its light top.
	var top: Vector3 = Vector3(0.0, h, 0.0)
	for i: int in range(4):
		var a: float = float(i) * PI * 0.5
		var p0: Vector3 = Vector3(cos(a) * hw, h * 0.22, sin(a) * hw)
		var p1: Vector3 = Vector3(cos(a + PI * 0.5) * hw, h * 0.22, sin(a + PI * 0.5) * hw)
		_add_triangle(st, p0, p1, top, Color.WHITE.darkened(0.10), Color.WHITE)
	return _finish(st)


static func bush() -> ArrayMesh:
	var st: SurfaceTool = _begin()
	_add_blob(st, Vector3(0.0, 0.5, 0.0), Vector3(0.95, 0.65, 0.90), 5, Color(0.29, 0.42, 0.17, BROAD), 3)
	_add_blob(st, Vector3(0.45, 0.4, 0.25), Vector3(0.60, 0.48, 0.55), 4, Color(0.36, 0.48, 0.19, BROAD), 3)
	return _finish(st)


static func rock() -> ArrayMesh:
	var st: SurfaceTool = _begin()
	_add_blob(st, Vector3(0.0, 0.35, 0.0), Vector3(0.85, 0.55, 0.72), 5, Color(0.50, 0.48, 0.45, SOLID), 3)
	return _finish(st)


static func tuft() -> ArrayMesh:
	var st: SurfaceTool = _begin()
	for a: float in [0.0, 1.047, 2.094]:
		var b: Basis = Basis(Vector3.UP, a)
		_add_triangle(st, b * Vector3(-0.32, 0.0, 0.0), b * Vector3(0.32, 0.0, 0.0), b * Vector3(0.0, 0.68, 0.08), Color(0.36, 0.45, 0.19, SOLID), Color(0.54, 0.62, 0.30, SOLID))
	return _finish(st)


static func _begin() -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _finish(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()


static func _finish_keep_normals(st: SurfaceTool) -> ArrayMesh:
	return st.commit()


## Low-poly tiered conical bell with underhang skirt (Quaternius evergreen style).
static func _add_conifer_tier(st: SurfaceTool, y_base: float, y_top: float, r_bot: float, r_top: float, segs: int, col: Color) -> void:
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var b0: Vector3 = Vector3(cos(a0) * r_bot, y_base, sin(a0) * r_bot)
		var b1: Vector3 = Vector3(cos(a1) * r_bot, y_base, sin(a1) * r_bot)
		var t0: Vector3 = Vector3(cos(a0) * r_top, y_top, sin(a0) * r_top)
		var t1: Vector3 = Vector3(cos(a1) * r_top, y_top, sin(a1) * r_top)
		# Side of conical bell
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b0)
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b1)
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(t1)
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b0)
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(t1)
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(t0)
		# Underhang skirt
		var under_col: Color = Color(col.r * 0.72, col.g * 0.72, col.b * 0.72, col.a)
		var center_pt: Vector3 = Vector3(0.0, y_base + 0.15, 0.0)
		st.set_color(under_col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b0)
		st.set_color(under_col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(center_pt)
		st.set_color(under_col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b1)


## Slender multi-tiered spindle for Mediterranean cypress trees.
static func _add_cypress_spindle(st: SurfaceTool, base_y: float, h: float, r_max: float, segs: int, col: Color) -> void:
	var levels: Array[Vector2] = [
		Vector2(base_y, 0.25),
		Vector2(base_y + h * 0.22, r_max * 0.85),
		Vector2(base_y + h * 0.50, r_max),
		Vector2(base_y + h * 0.78, r_max * 0.68),
		Vector2(base_y + h, 0.04),
	]
	for lev: int in range(levels.size() - 1):
		var y0: float = levels[lev].x
		var r0: float = levels[lev].y
		var y1: float = levels[lev + 1].x
		var r1: float = levels[lev + 1].y
		for i: int in range(segs):
			var a0: float = (float(i) / float(segs)) * TAU + float(lev) * 0.25
			var a1: float = (float(i + 1) / float(segs)) * TAU + float(lev) * 0.25
			var b0: Vector3 = Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var b1: Vector3 = Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var t0: Vector3 = Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var t1: Vector3 = Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b0)
			st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b1)
			st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(t1)
			st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b0)
			st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(t1)
			st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(t0)


## Tapered wooden trunk or limb segment.
static func _add_branch(st: SurfaceTool, from: Vector3, to: Vector3, r_bot: float, r_top: float, segs: int, col: Color) -> void:
	var span: Vector3 = to - from
	var length: float = span.length()
	if length < 0.001:
		return
	var axis: Vector3 = span / length
	var ref: Vector3 = Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT
	var right: Vector3 = axis.cross(ref).normalized()
	var forward: Vector3 = axis.cross(right).normalized()
	for i: int in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var a0: float = u0 * TAU
		var a1: float = u1 * TAU
		var n0: Vector3 = (right * cos(a0) + forward * sin(a0)).normalized()
		var n1: Vector3 = (right * cos(a1) + forward * sin(a1)).normalized()
		var b0: Vector3 = from + n0 * r_bot
		var b1: Vector3 = from + n1 * r_bot
		var t0: Vector3 = to + n0 * r_top
		var t1: Vector3 = to + n1 * r_top
		var pts: Array[Vector3] = [b0, b1, t1, b0, t1, t0]
		for k: int in range(6):
			st.set_color(col)
			st.set_uv(Vector2.ZERO)
			st.set_uv2(Vector2.ZERO)
			st.add_vertex(pts[k])


static func _add_triangle(st: SurfaceTool, a: Vector3, b: Vector3, top: Vector3, low_col: Color, top_col: Color) -> void:
	st.set_color(low_col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(a)
	st.set_color(low_col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b)
	st.set_color(top_col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(top)


static func _add_cylinder(st: SurfaceTool, base: Vector3, r_bot: float, r_top: float, h: float, segs: int, col: Color) -> void:
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var b0: Vector3 = base + Vector3(cos(a0) * r_bot, 0.0, sin(a0) * r_bot)
		var b1: Vector3 = base + Vector3(cos(a1) * r_bot, 0.0, sin(a1) * r_bot)
		var t0: Vector3 = base + Vector3(cos(a0) * r_top, h, sin(a0) * r_top)
		var t1: Vector3 = base + Vector3(cos(a1) * r_top, h, sin(a1) * r_top)
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b0)
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b1)
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(t1)
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b0)
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(t1)
		st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(t0)


static func _add_cone(st: SurfaceTool, base: Vector3, rad: float, h: float, segs: int, col: Color) -> void:
	var apex: Vector3 = base + Vector3(0.0, h, 0.0)
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var b0: Vector3 = base + Vector3(cos(a0) * rad, 0.0, sin(a0) * rad)
		var b1: Vector3 = base + Vector3(cos(a1) * rad, 0.0, sin(a1) * rad)
		st.set_color(col.darkened(0.10)); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b0)
		st.set_color(col.darkened(0.10)); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(b1)
		st.set_color(col.lightened(0.06)); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(apex)


## A crown lobe: a volumetric low-poly sphere with organic radius variations.
static func _add_blob(st: SurfaceTool, center: Vector3, radii: Vector3, segs: int, col: Color, rings: int = 4) -> void:
	for r_i: int in range(rings):
		for s_i: int in range(segs):
			var v00: Vector3 = _blob_point(center, radii, r_i, s_i, rings, segs)
			var v10: Vector3 = _blob_point(center, radii, r_i, s_i + 1, rings, segs)
			var v01: Vector3 = _blob_point(center, radii, r_i + 1, s_i, rings, segs)
			var v11: Vector3 = _blob_point(center, radii, r_i + 1, s_i + 1, rings, segs)
			if r_i > 0:
				st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(v00)
				st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(v10)
				st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(v11)
			if r_i < rings - 1:
				st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(v00)
				st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(v11)
				st.set_color(col); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2.ZERO); st.add_vertex(v01)


static func _blob_point(center: Vector3, radii: Vector3, ring: int, seg: int, rings: int, segs: int) -> Vector3:
	if ring == 0:
		return center + Vector3(0.0, -radii.y, 0.0)
	if ring == rings:
		return center + Vector3(0.0, radii.y, 0.0)
	var up: float = float(ring) / float(rings) * PI - PI * 0.5
	var around: float = float(seg % segs) / float(segs) * TAU + float(ring) * 0.4
	var bump: float = 0.90 + 0.22 * fposmod(sin(float(ring * 17 + (seg % segs) * 31) + center.x * 7.0 + center.y * 3.0) * 437.58, 1.0)
	return center + Vector3(cos(up) * cos(around) * radii.x, sin(up) * radii.y, cos(up) * sin(around) * radii.z) * bump
