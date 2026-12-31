class_name BuildingMeshOps
extends RefCounted
## Low-level procedural geometry helpers emitting CW outward faces, exact flat normals, real-meter UVs, and material IDs in COLOR.a.

const MAT_WALL: float = 0.00
const MAT_BRICK: float = 0.18
const MAT_STONE: float = 0.35
const MAT_ROOF: float = 0.50
const MAT_GLASS: float = 0.65
## Curtain glass that takes its colour from the vertex tint (used by single-colour cities); the shader reads 0.69 as tinted glass.
const MAT_GLASS_TINTED: float = 0.69
## While on, round shapes get few sides and trees become one simple crown: used for the far-away copies of models.
static var rough: bool = false
## While set (only inside YardView's drawing), add_mini_tree adds no geometry: it notes [base, height, seed] here,
## and the caller stands a real tree model there instead.
static var tree_sink: Variant = null
static var glass_kind: float = 0.65
static var glass_tint: Color = Color(0, 0, 0, 0) ## alpha 0 = no override
const MAT_LAWN: float = 0.80
const MAT_TRIM: float = 0.92
const MAT_SIGN: float = 1.00


## Windows repeat every this many metres (kept in step with building_facade.gdshader).
const WINDOW_STEP_HOME: float = 3.2
const WINDOW_STEP_OFFICE: float = 2.6
## Told to the shader as the use of a wall that has no windows.
const NO_WINDOWS: float = 1.0


## A wall too narrow or too low for a window gets none; any other wall is measured so that whole windows fit from corner to corner.
static func _wall_uv2(width: float, height: float, mat_id: float, uv2: Vector2) -> Vector2:
	if mat_id > MAT_STONE + 0.02 or (width >= 1.8 and height >= 2.6):
		return uv2
	return Vector2(NO_WINDOWS, uv2.y)


static func _wall_u(width: float, mat_id: float, style_c: float) -> float:
	if mat_id > MAT_STONE + 0.02 or width < 1.8:
		return width
	var step: float = WINDOW_STEP_OFFICE if style_c > 0.65 else WINDOW_STEP_HOME
	return maxf(1.0, roundf(width / step)) * step


static func add_box(st: SurfaceTool, center: Vector3, sz: Vector3, col: Color, mat_id: float, style_c: float, seed_f: float, top_mat_id: float = -1.0, bottom_face: bool = false) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	if is_equal_approx(mat_id, MAT_GLASS):
		mat_id = glass_kind
	var c: Color = Color(col.r, col.g, col.b, mat_id)
	var t_mat: float = top_mat_id if top_mat_id >= 0.0 else mat_id
	var c_top: Color = Color(col.r, col.g, col.b, t_mat)
	var uv2: Vector2 = Vector2(style_c, seed_f)
	var x0: float = center.x - hx
	var x1: float = center.x + hx
	var y0: float = center.y - hy
	var y1: float = center.y + hy
	var z0: float = center.z - hz
	var z1: float = center.z + hz

	# Godot 4 front faces are CLOCKWISE viewed from outside: cross(b - a, c - a) points inward.
	var ux: float = _wall_u(sz.x, mat_id, style_c)
	var uz: float = _wall_u(sz.z, mat_id, style_c)
	var uv2_x: Vector2 = _wall_uv2(sz.x, sz.y, mat_id, uv2)
	var uv2_z: Vector2 = _wall_uv2(sz.z, sz.y, mat_id, uv2)
	# Front (+Z)
	_quad(st, Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1),
		Vector2(0.0, y0), Vector2(0.0, y1), Vector2(ux, y1), Vector2(ux, y0), c, uv2_x, Vector3(0.0, 0.0, 1.0))
	# Back (-Z)
	_quad(st, Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0),
		Vector2(0.0, y0), Vector2(0.0, y1), Vector2(ux, y1), Vector2(ux, y0), c.darkened(0.03), uv2_x, Vector3(0.0, 0.0, -1.0))
	# Right (+X)
	_quad(st, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0),
		Vector2(0.0, y0), Vector2(0.0, y1), Vector2(uz, y1), Vector2(uz, y0), c.darkened(0.05), uv2_z, Vector3(1.0, 0.0, 0.0))
	# Left (-X)
	_quad(st, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1),
		Vector2(0.0, y0), Vector2(0.0, y1), Vector2(uz, y1), Vector2(uz, y0), c.darkened(0.05), uv2_z, Vector3(-1.0, 0.0, 0.0))
	# Top (+Y)
	_quad(st, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1),
		Vector2(0.0, 0.0), Vector2(sz.x, 0.0), Vector2(sz.x, sz.z), Vector2(0.0, sz.z), c_top, uv2, Vector3(0.0, 1.0, 0.0))
	if bottom_face:
		_quad(st, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x0, y0, z0),
			Vector2(0.0, 0.0), Vector2(sz.x, 0.0), Vector2(sz.x, sz.z), Vector2(0.0, sz.z), c.darkened(0.15), uv2, Vector3(0.0, -1.0, 0.0))


static func add_flat_slab(st: SurfaceTool, center: Vector3, wx: float, wz: float, col: Color, mat_id: float, style_c: float, seed_f: float) -> void:
	var hx: float = wx * 0.5
	var hz: float = wz * 0.5
	var y: float = center.y
	var c: Color = Color(col.r, col.g, col.b, mat_id)
	var uv2: Vector2 = Vector2(style_c, seed_f)
	_quad(st, Vector3(center.x - hx, y, center.z - hz), Vector3(center.x + hx, y, center.z - hz),
		Vector3(center.x + hx, y, center.z + hz), Vector3(center.x - hx, y, center.z + hz),
		Vector2(0.0, 0.0), Vector2(wx, 0.0), Vector2(wx, wz), Vector2(0.0, wz), c, uv2, Vector3(0.0, 1.0, 0.0))


static func add_gable_roof(st: SurfaceTool, center: Vector3, wx: float, wz: float, ridge_h: float, col: Color, gable_col: Color, mat_wall: float, style_c: float, seed_f: float, overhang: float = 0.4) -> void:
	var hx: float = wx * 0.5 + overhang
	var hz: float = wz * 0.5 + overhang
	var y0: float = center.y
	var y1: float = y0 + ridge_h
	var rc: Color = Color(col.r, col.g, col.b, MAT_ROOF)
	var gc: Color = Color(gable_col.r, gable_col.g, gable_col.b, mat_wall)
	var uv2: Vector2 = Vector2(style_c, seed_f)
	var x0: float = center.x - hx
	var x1: float = center.x + hx
	var z0: float = center.z - hz
	var z1: float = center.z + hz
	var zm: float = center.z
	var slope_len: float = sqrt(hz * hz + ridge_h * ridge_h)
	var n_front: Vector3 = Vector3(0.0, hz, ridge_h).normalized()
	var n_back: Vector3 = Vector3(0.0, hz, -ridge_h).normalized()
	# Front (+Z/+Y) and back (-Z/+Y) slopes, CW viewed from outside
	_quad(st, Vector3(x0, y0, z1), Vector3(x0, y1, zm), Vector3(x1, y1, zm), Vector3(x1, y0, z1),
		Vector2(0.0, 0.0), Vector2(0.0, slope_len), Vector2(wx + overhang * 2.0, slope_len), Vector2(wx + overhang * 2.0, 0.0), rc, uv2, n_front)
	_quad(st, Vector3(x1, y0, z0), Vector3(x1, y1, zm), Vector3(x0, y1, zm), Vector3(x0, y0, z0),
		Vector2(0.0, 0.0), Vector2(0.0, slope_len), Vector2(wx + overhang * 2.0, slope_len), Vector2(wx + overhang * 2.0, 0.0), rc.darkened(0.04), uv2, n_back)
	# Gable end triangles
	var gx0: float = center.x - wx * 0.5
	var gx1: float = center.x + wx * 0.5
	_tri(st, Vector3(gx1, y0, z1 - overhang), Vector3(gx1, y1, zm), Vector3(gx1, y0, z0 + overhang), gc, uv2, Vector3(1.0, 0.0, 0.0))
	_tri(st, Vector3(gx0, y0, z0 + overhang), Vector3(gx0, y1, zm), Vector3(gx0, y0, z1 - overhang), gc, uv2, Vector3(-1.0, 0.0, 0.0))
	# Ridge cap bar for crisp silhouette
	add_box(st, Vector3(center.x, y1 + 0.06, zm), Vector3(wx + overhang * 2.0, 0.14, 0.24), col.darkened(0.14), MAT_TRIM, style_c, seed_f)


static func add_hip_roof(st: SurfaceTool, center: Vector3, wx: float, wz: float, ridge_h: float, col: Color, style_c: float, seed_f: float, overhang: float = 0.4) -> void:
	var hx: float = wx * 0.5 + overhang
	var hz: float = wz * 0.5 + overhang
	var rx: float = maxf(0.15, (wx - wz * 0.65) * 0.5)
	var y0: float = center.y
	var y1: float = y0 + ridge_h
	var rc: Color = Color(col.r, col.g, col.b, MAT_ROOF)
	var uv2: Vector2 = Vector2(style_c, seed_f)
	var p0: Vector3 = Vector3(center.x - hx, y0, center.z - hz)
	var p1: Vector3 = Vector3(center.x + hx, y0, center.z - hz)
	var p2: Vector3 = Vector3(center.x + hx, y0, center.z + hz)
	var p3: Vector3 = Vector3(center.x - hx, y0, center.z + hz)
	var r0: Vector3 = Vector3(center.x - rx, y1, center.z)
	var r1: Vector3 = Vector3(center.x + rx, y1, center.z)
	var n_front: Vector3 = Vector3(0.0, hz, ridge_h).normalized()
	var n_back: Vector3 = Vector3(0.0, hz, -ridge_h).normalized()
	var end_dx: float = maxf(0.2, hx - rx)
	var n_right: Vector3 = Vector3(ridge_h, end_dx, 0.0).normalized()
	var n_left: Vector3 = Vector3(-ridge_h, end_dx, 0.0).normalized()
	var slope_len: float = sqrt(hz * hz + ridge_h * ridge_h)
	# CW outward faces
	_quad(st, p3, r0, r1, p2, Vector2(0.0, 0.0), Vector2(hx - rx, slope_len), Vector2(hx + rx, slope_len), Vector2(hx * 2.0, 0.0), rc, uv2, n_front)
	_quad(st, p1, r1, r0, p0, Vector2(0.0, 0.0), Vector2(hx - rx, slope_len), Vector2(hx + rx, slope_len), Vector2(hx * 2.0, 0.0), rc.darkened(0.04), uv2, n_back)
	_tri(st, p2, r1, p1, rc.darkened(0.06), uv2, n_right)
	_tri(st, p0, r0, p3, rc.darkened(0.06), uv2, n_left)


static func add_dormer(st: SurfaceTool, base: Vector3, dw: float, dh: float, dd: float, wall_col: Color, roof_col: Color, mat_wall: float, style_c: float, seed_f: float) -> void:
	add_box(st, base + Vector3(0.0, dh * 0.5, 0.0), Vector3(dw, dh, dd), wall_col, mat_wall, style_c, seed_f, MAT_ROOF)
	add_gable_roof(st, base + Vector3(0.0, dh, 0.0), dw + 0.08, dd + 0.08, dh * 0.46, roof_col, wall_col, mat_wall, style_c, seed_f, 0.14)
	# Framed recessed dormer window (white sill/frame + dark pane)
	add_box(st, base + Vector3(0.0, dh * 0.50, dd * 0.5 + 0.025), Vector3(dw * 0.52, dh * 0.56, 0.05), Color(0.76, 0.74, 0.70), MAT_TRIM, style_c, seed_f)
	add_box(st, base + Vector3(0.0, dh * 0.50, dd * 0.5 + 0.055), Vector3(dw * 0.40, dh * 0.44, 0.03), Color(0.14, 0.20, 0.26), MAT_TRIM, style_c, seed_f)


static func add_garage_door(st: SurfaceTool, center: Vector3, dw: float, dh: float, style_c: float, seed_f: float) -> void:
	add_box(st, center, Vector3(dw, dh, 0.12), Color(0.80, 0.78, 0.74), MAT_TRIM, style_c, seed_f)
	for r: int in range(1, 4):
		var sy: float = center.y - dh * 0.5 + (float(r) / 4.0) * dh
		add_box(st, Vector3(center.x, sy, center.z + 0.068), Vector3(dw * 0.94, 0.05, 0.02), Color(0.54, 0.53, 0.50), MAT_TRIM, style_c, seed_f)


static func add_parapet_roof(st: SurfaceTool, center: Vector3, wx: float, wz: float, roof_col: Color, trim_col: Color, parapet_h: float, style_c: float, seed_f: float) -> void:
	add_box(st, center + Vector3(0.0, 0.10, 0.0), Vector3(wx, 0.20, wz), roof_col, MAT_ROOF, style_c, seed_f, MAT_ROOF)
	var t: float = 0.34
	add_box(st, center + Vector3(0.0, parapet_h * 0.5, wz * 0.5 - t * 0.5), Vector3(wx + 0.16, parapet_h, t), trim_col, MAT_TRIM, style_c, seed_f, MAT_TRIM)
	add_box(st, center + Vector3(0.0, parapet_h * 0.5, -wz * 0.5 + t * 0.5), Vector3(wx + 0.16, parapet_h, t), trim_col, MAT_TRIM, style_c, seed_f, MAT_TRIM)
	add_box(st, center + Vector3(wx * 0.5 - t * 0.5, parapet_h * 0.5, 0.0), Vector3(t, parapet_h, wz), trim_col, MAT_TRIM, style_c, seed_f, MAT_TRIM)
	add_box(st, center + Vector3(-wx * 0.5 + t * 0.5, parapet_h * 0.5, 0.0), Vector3(t, parapet_h, wz), trim_col, MAT_TRIM, style_c, seed_f, MAT_TRIM)


static func add_oct_prism(st: SurfaceTool, base: Vector3, radius: float, height: float, sides: int, col: Color, mat_id: float, style_c: float, seed_f: float, top_mat_id: float = -1.0) -> void:
	var n_sides: int = 5 if rough else maxi(5, sides)
	if is_equal_approx(mat_id, MAT_GLASS):
		mat_id = glass_kind
	var c: Color = Color(col.r, col.g, col.b, mat_id)
	var c_top: Color = Color(col.r, col.g, col.b, top_mat_id if top_mat_id >= 0.0 else mat_id)
	var uv2: Vector2 = Vector2(style_c, seed_f)
	var y0: float = base.y
	var y1: float = base.y + height
	var top_center: Vector3 = Vector3(base.x, y1, base.z)
	for i: int in range(n_sides):
		var a0: float = (float(i) / float(n_sides)) * TAU
		var a1: float = (float(i + 1) / float(n_sides)) * TAU
		var p00: Vector3 = Vector3(base.x + cos(a0) * radius, y0, base.z + sin(a0) * radius)
		var p10: Vector3 = Vector3(base.x + cos(a1) * radius, y0, base.z + sin(a1) * radius)
		var p11: Vector3 = Vector3(p10.x, y1, p10.z)
		var p01: Vector3 = Vector3(p00.x, y1, p00.z)
		var am: float = (a0 + a1) * 0.5
		var n_out: Vector3 = Vector3(cos(am), 0.0, sin(am))
		var seg_w: float = radius * (a1 - a0)
		# As angle increases from a0->a1 in XZ plane (+X toward +Z), CW from outside goes p10 -> p11 -> p01 -> p00.
		_quad(st, p10, p11, p01, p00, Vector2(float(i + 1) * seg_w, 0.0), Vector2(float(i + 1) * seg_w, height), Vector2(float(i) * seg_w, height), Vector2(float(i) * seg_w, 0.0), c, uv2, n_out)
		# Top cap: top_center -> p01 -> p11 is CW viewed from +Y.
		_tri(st, top_center, p01, p11, c_top, uv2, Vector3(0.0, 1.0, 0.0))


static func add_water_tower(st: SurfaceTool, base: Vector3, style_c: float, seed_f: float) -> void:
	var leg_col: Color = Color(0.24, 0.24, 0.26)
	var wood_col: Color = Color(0.46, 0.34, 0.23)
	for sx: float in [-0.75, 0.75]:
		for sz: float in [-0.75, 0.75]:
			add_box(st, base + Vector3(sx, 1.15, sz), Vector3(0.18, 2.3, 0.18), leg_col, MAT_TRIM, style_c, seed_f)
	add_box(st, base + Vector3(0.0, 2.35, 0.0), Vector3(2.2, 0.16, 2.2), leg_col, MAT_TRIM, style_c, seed_f)
	add_oct_prism(st, base + Vector3(0.0, 2.42, 0.0), 1.05, 2.1, 8, wood_col, MAT_TRIM, style_c, seed_f, MAT_ROOF)
	# Conical-ish stepped cap
	add_oct_prism(st, base + Vector3(0.0, 4.52, 0.0), 1.12, 0.28, 8, Color(0.32, 0.33, 0.35), MAT_ROOF, style_c, seed_f, MAT_ROOF)
	add_oct_prism(st, base + Vector3(0.0, 4.80, 0.0), 0.62, 0.42, 8, Color(0.30, 0.31, 0.33), MAT_ROOF, style_c, seed_f, MAT_ROOF)


static func add_hvac_unit(st: SurfaceTool, base: Vector3, seed_f: float, style_c: float) -> void:
	add_box(st, base + Vector3(0.0, 0.48, 0.0), Vector3(1.8, 0.96, 1.3), Color(0.58, 0.59, 0.58), MAT_TRIM, style_c, seed_f, MAT_TRIM)
	add_oct_prism(st, base + Vector3(-0.35, 0.96, 0.0), 0.34, 0.10, 6, Color(0.24, 0.25, 0.27), MAT_TRIM, style_c, seed_f)


static func add_mini_car(st: SurfaceTool, base: Vector3, col: Color, seed_f: float) -> void:
	# Parked sedan facing +Z (4.1m long, 1.8m wide, 1.42m tall)
	add_box(st, base + Vector3(0.0, 0.48, 0.0), Vector3(1.78, 0.68, 4.05), col, MAT_TRIM, 0.0, seed_f, MAT_TRIM)
	add_box(st, base + Vector3(0.0, 1.05, -0.15), Vector3(1.52, 0.56, 2.05), col.darkened(0.08), MAT_GLASS, 0.85, seed_f, MAT_TRIM)
	for sx: float in [-0.84, 0.84]:
		for sz: float in [-1.25, 1.25]:
			add_box(st, base + Vector3(sx, 0.28, sz), Vector3(0.24, 0.52, 0.56), Color(0.12, 0.12, 0.13), MAT_TRIM, 0.0, seed_f)


static func add_mini_tree(st: SurfaceTool, base: Vector3, h: float, col: Color, seed_f: float) -> void:
	if tree_sink != null:
		(tree_sink as Array).append([base, h, seed_f])
		return
	if rough:
		add_gem(st, base + Vector3(0.0, h * 0.62, 0.0), h * 0.28, h * 0.27, col, MAT_LAWN, seed_f)
		return
	add_oct_prism(st, base, 0.16, h * 0.46, 6, Color(0.29, 0.22, 0.15), MAT_TRIM, 0.0, seed_f)
	add_oct_prism(st, base + Vector3(0.0, h * 0.40, 0.0), h * 0.28, h * 0.34, 7, col.darkened(0.06), MAT_LAWN, 0.0, seed_f)
	add_oct_prism(st, base + Vector3(h * 0.09, h * 0.56, h * 0.07), h * 0.22, h * 0.28, 6, col.lightened(0.05), MAT_LAWN, 0.0, seed_f)
	add_oct_prism(st, base + Vector3(-h * 0.08, h * 0.52, -h * 0.06), h * 0.18, h * 0.25, 6, col, MAT_LAWN, 0.0, seed_f)


## Two five-sided cones joined at their bases: the cheapest shape that still reads as a tree crown from every side.
static func add_gem(st: SurfaceTool, center: Vector3, radius: float, half_h: float, col: Color, mat_id: float, seed_f: float) -> void:
	var c: Color = Color(col.r, col.g, col.b, mat_id)
	var uv2: Vector2 = Vector2(1.0, seed_f)
	for i: int in range(5):
		var a0: float = float(i) / 5.0 * TAU
		var a1: float = float(i + 1) / 5.0 * TAU
		var p0: Vector3 = center + Vector3(cos(a0), -0.15, sin(a0)) * Vector3(radius, half_h, radius)
		var p1: Vector3 = center + Vector3(cos(a1), -0.15, sin(a1)) * Vector3(radius, half_h, radius)
		var out: Vector3 = Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5))
		_tri(st, center + Vector3(0.0, half_h, 0.0), p0, p1, c, uv2, (out + Vector3.UP * 0.9).normalized())
		_tri(st, center - Vector3(0.0, half_h, 0.0), p1, p0, c, uv2, (out - Vector3.UP * 0.4).normalized())


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, col: Color, uv2: Vector2, normal: Vector3) -> void:
	st.set_normal(normal); st.set_color(col); st.set_uv(ua); st.set_uv2(uv2); st.add_vertex(a)
	st.set_normal(normal); st.set_color(col); st.set_uv(ub); st.set_uv2(uv2); st.add_vertex(b)
	st.set_normal(normal); st.set_color(col); st.set_uv(uc); st.set_uv2(uv2); st.add_vertex(c)
	st.set_normal(normal); st.set_color(col); st.set_uv(ua); st.set_uv2(uv2); st.add_vertex(a)
	st.set_normal(normal); st.set_color(col); st.set_uv(uc); st.set_uv2(uv2); st.add_vertex(c)
	st.set_normal(normal); st.set_color(col); st.set_uv(ud); st.set_uv2(uv2); st.add_vertex(d)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, uv2: Vector2, normal: Vector3) -> void:
	st.set_normal(normal); st.set_color(col); st.set_uv(Vector2(0.0, 0.0)); st.set_uv2(uv2); st.add_vertex(a)
	st.set_normal(normal); st.set_color(col); st.set_uv(Vector2(1.0, 0.0)); st.set_uv2(uv2); st.add_vertex(b)
	st.set_normal(normal); st.set_color(col); st.set_uv(Vector2(0.5, 1.0)); st.set_uv2(uv2); st.add_vertex(c)
