class_name TreeModels
extends RefCounted
## The shapes of all trees, bushes, rocks and grass, for the wild land and for the streets.
## Vertex alpha tells the foliage shader what it draws: BROAD leaves, EVERGREEN needles or SOLID bark and stone.

const BROAD: float = 1.0
const EVERGREEN: float = 0.5
const SOLID: float = 0.0
const BARK: Color = Color(0.36, 0.29, 0.21, SOLID)

## Colours as (red, green, blue) on screen. Kept darker than grass, so a tree stands out from its lawn.
const SPECIES_COLOR: Array[Color] = [
	Color(0.23, 0.34, 0.15, BROAD), Color(0.30, 0.40, 0.18, BROAD), Color(0.35, 0.43, 0.21, BROAD),
	Color(0.185, 0.26, 0.14, EVERGREEN), Color(0.21, 0.30, 0.15, EVERGREEN), Color(0.34, 0.43, 0.20, BROAD),
]


const MODEL_NAMES: Array[String] = ["oak", "maple", "birch", "pine", "cypress", "willow"]
const MODEL_ROOT: String = "res://assets/models/blender/trees/"
const LOT_SPECIES: Array[int] = [0, 1, 2, 5]

static var _lot_surfaces: Array[Array] = _load_lot_surfaces()


static func species(index: int, mid: bool = false) -> ArrayMesh:
	var suffix: String = "_mid" if mid else ""
	return BlenderApartment.load_mesh(MODEL_ROOT + MODEL_NAMES[index] + suffix + ".glb")


static func street_tree() -> ArrayMesh:
	return species(1)


static func add_lot_tree(st: SurfaceTool, base: Vector3, height: float, tint: Color, seed: float) -> void:
	var variation: float = fposmod(seed, 1.0)
	var choice: int = mini(int(variation * LOT_SPECIES.size()), LOT_SPECIES.size() - 1)
	var raw: Array = _lot_surfaces[choice]
	if raw.is_empty():
		return
	var positions: PackedVector3Array = raw[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = raw[Mesh.ARRAY_NORMAL]
	var tints: PackedColorArray = raw[Mesh.ARRAY_COLOR]
	var uvs: PackedVector2Array = raw[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = raw[Mesh.ARRAY_INDEX]
	var scale_factor: float = height / float(raw[Mesh.ARRAY_MAX])
	var yaw: Basis = Basis(Vector3.UP, variation * TAU)
	for triangle: int in range(0, indices.size(), 3):
		var foliage: bool = tints[indices[triangle]].a > 0.25
		# The facade shader culls back faces, so each leaf card has two sides in combined lot meshes.
		for corner: int in (6 if foliage else 3):
			var slot: int = corner if corner < 3 else 5 - corner
			var i: int = indices[triangle + slot]
			var color: Color = tints[i].lerp(tint, 0.26) if foliage else tints[i]
			color.a = 0.84 if foliage else 0.92
			st.set_color(color)
			st.set_normal(yaw * normals[i] * (-1.0 if corner >= 3 else 1.0))
			st.set_uv(uvs[i] if foliage else Vector2(positions[i].x, positions[i].y))
			st.set_uv2(Vector2(0.0, variation))
			st.add_vertex(base + yaw * positions[i] * scale_factor)


static func _load_lot_surfaces() -> Array[Array]:
	var surfaces: Array[Array] = []
	for index: int in LOT_SPECIES:
		var mesh: ArrayMesh = species(index, true)
		var raw: Array = mesh.surface_get_arrays(0) if mesh != null else []
		if not raw.is_empty():
			raw.append(mesh.get_aabb().size.y)
		surfaces.append(raw)
	return surfaces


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


static func _add_triangle(st: SurfaceTool, a: Vector3, b: Vector3, top: Vector3, low_col: Color, top_col: Color) -> void:
	st.set_color(low_col); st.add_vertex(a)
	st.set_color(low_col); st.add_vertex(b)
	st.set_color(top_col); st.add_vertex(top)


static func _add_cylinder(st: SurfaceTool, base: Vector3, r_bot: float, r_top: float, h: float, segs: int, col: Color) -> void:
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var b0: Vector3 = base + Vector3(cos(a0) * r_bot, 0.0, sin(a0) * r_bot)
		var b1: Vector3 = base + Vector3(cos(a1) * r_bot, 0.0, sin(a1) * r_bot)
		var t0: Vector3 = base + Vector3(cos(a0) * r_top, h, sin(a0) * r_top)
		var t1: Vector3 = base + Vector3(cos(a1) * r_top, h, sin(a1) * r_top)
		st.set_color(col); st.add_vertex(b0)
		st.set_color(col); st.add_vertex(b1)
		st.set_color(col); st.add_vertex(t1)
		st.set_color(col); st.add_vertex(b0)
		st.set_color(col); st.add_vertex(t1)
		st.set_color(col); st.add_vertex(t0)


static func _add_cone(st: SurfaceTool, base: Vector3, rad: float, h: float, segs: int, col: Color) -> void:
	var apex: Vector3 = base + Vector3(0.0, h, 0.0)
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var b0: Vector3 = base + Vector3(cos(a0) * rad, 0.0, sin(a0) * rad)
		var b1: Vector3 = base + Vector3(cos(a1) * rad, 0.0, sin(a1) * rad)
		st.set_color(col.darkened(0.10)); st.add_vertex(b0)
		st.set_color(col.darkened(0.10)); st.add_vertex(b1)
		st.set_color(col.lightened(0.06)); st.add_vertex(apex)


## A crown: a ball with dents and bumps, so no two sides look alike.
static func _add_blob(st: SurfaceTool, center: Vector3, radii: Vector3, segs: int, col: Color, rings: int = 4) -> void:
	for r_i: int in range(rings):
		for s_i: int in range(segs):
			var v00: Vector3 = _blob_point(center, radii, r_i, s_i, rings, segs)
			var v10: Vector3 = _blob_point(center, radii, r_i, s_i + 1, rings, segs)
			var v01: Vector3 = _blob_point(center, radii, r_i + 1, s_i, rings, segs)
			var v11: Vector3 = _blob_point(center, radii, r_i + 1, s_i + 1, rings, segs)
			st.set_color(col)
			# At the poles one of the two triangles would be a line, so it is left out.
			if r_i > 0:
				for v: Vector3 in [v00, v10, v11]:
					st.add_vertex(v)
			if r_i < rings - 1:
				for v: Vector3 in [v00, v11, v01]:
					st.add_vertex(v)


static func _blob_point(center: Vector3, radii: Vector3, ring: int, seg: int, rings: int, segs: int) -> Vector3:
	if ring == 0 or ring == rings:
		return center + Vector3(0.0, radii.y * (-1.0 if ring == 0 else 1.0), 0.0)
	var up: float = float(ring) / float(rings) * PI - PI * 0.5
	var around: float = float(seg % segs) / float(segs) * TAU + float(ring) * 0.4
	var bump: float = 0.90 + 0.22 * fposmod(sin(float(ring * 17 + (seg % segs) * 31) + center.x * 7.0 + center.y * 3.0) * 437.58, 1.0)
	return center + Vector3(cos(up) * cos(around) * radii.x, sin(up) * radii.y, cos(up) * sin(around) * radii.z) * bump
