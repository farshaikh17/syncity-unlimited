class_name TreeModels
extends RefCounted
## The shapes of all trees, bushes, rocks and grass, for the wild land and for the streets.
## Close trees use tapered forking trunks with real bark UVs and layered cupped leaf-spray cards
## mapped to the shared 512px CC0 foliage atlas (assets/textures/foliage_atlas_512.png).
## Vertex alpha tells the foliage shader what it draws: BROAD leaves, EVERGREEN needles or SOLID bark and stone.
## UV2.x = 1.0 marks an atlas leaf-spray card; UV2.y carries crown ambient occlusion (0.45 inner -> 1.0 outer).

const BROAD: float = 1.0
const EVERGREEN: float = 0.5
const SOLID: float = 0.0
const BARK: Color = Color(0.34, 0.27, 0.20, SOLID)
const BIRCH_BARK: Color = Color(0.78, 0.76, 0.71, SOLID)
const PINE_BARK: Color = Color(0.30, 0.22, 0.16, SOLID)

const ATLAS_PATH: String = "res://assets/textures/foliage_atlas_512.png"
const BARK_PATH: String = "res://assets/textures/tree_bark_ph_01/color.jpg"

## Quadrant origins inside the 2x2 shared 512px leaf-spray atlas.
const Q_MAPLE: Vector2 = Vector2(0.0, 0.0)
const Q_BIRCH: Vector2 = Vector2(0.5, 0.0)
const Q_PINE: Vector2 = Vector2(0.0, 0.5)
const Q_WILLOW: Vector2 = Vector2(0.5, 0.5)

## Colours as (red, green, blue) on screen. Kept darker than grass, so a tree stands out from its lawn.
const SPECIES_COLOR: Array[Color] = [
	Color(0.23, 0.34, 0.15, BROAD), Color(0.30, 0.40, 0.18, BROAD), Color(0.35, 0.43, 0.21, BROAD),
	Color(0.185, 0.26, 0.14, EVERGREEN), Color(0.21, 0.30, 0.15, EVERGREEN), Color(0.34, 0.43, 0.20, BROAD),
]


## Shared foliage ShaderMaterial with the 512px leaf-spray atlas and Poly Haven CC0 bark texture.
static func make_material() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderNoise.make_material("res://game/shaders/foliage.gdshader")
	var has_atlas: bool = ResourceLoader.exists(ATLAS_PATH)
	var has_bark: bool = ResourceLoader.exists(BARK_PATH)
	if has_atlas:
		mat.set_shader_parameter("leaf_atlas", load(ATLAS_PATH) as Texture2D)
	if has_bark:
		mat.set_shader_parameter("bark_tex", load(BARK_PATH) as Texture2D)
	mat.set_shader_parameter("has_textures", has_atlas and has_bark)
	return mat


static func species(index: int) -> ArrayMesh:
	var leaf: Color = SPECIES_COLOR[index]
	match index:
		0: return broadleaf(leaf, 6.8, 2.55, Q_MAPLE, 101)
		1: return broadleaf(leaf, 6.1, 2.35, Q_BIRCH, 207)
		2: return birch(leaf)
		3: return pine(leaf)
		4: return cypress(leaf)
	return willow(leaf)


static func broadleaf(leaf_col: Color, h: float, rad: float, atlas_q: Vector2 = Q_MAPLE, seed_val: int = 101) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	# Flared root collar -> main stem -> fork into crown.
	var p0: Vector3 = Vector3.ZERO
	var p1: Vector3 = Vector3(rng.randf_range(-0.04, 0.04), h * 0.10, rng.randf_range(-0.04, 0.04))
	var fork: Vector3 = Vector3(rng.randf_range(-0.08, 0.08), h * 0.36, rng.randf_range(-0.08, 0.08))
	_add_branch(st, p0, p1, 0.34, 0.24, 7, BARK)
	_add_branch(st, p1, fork, 0.24, 0.18, 7, BARK)

	var crown_center: Vector3 = Vector3(0.0, h * 0.64, 0.0)
	var bough_count: int = 5
	var sub_centers: Array[Vector3] = [Vector3(0.0, h * 0.72, 0.0)]
	for i: int in range(bough_count):
		var a: float = float(i) / float(bough_count) * TAU + rng.randf_range(-0.22, 0.22)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var b_len: float = rad * rng.randf_range(0.56, 0.74)
		var elbow: Vector3 = fork + dir * (b_len * 0.55) + Vector3.UP * (h * rng.randf_range(0.16, 0.24))
		var tip: Vector3 = fork + dir * b_len + Vector3.UP * (h * rng.randf_range(0.28, 0.38))
		_add_branch(st, fork, elbow, 0.135, 0.085, 5, BARK)
		_add_branch(st, elbow, tip, 0.085, 0.036, 4, BARK)
		sub_centers.append(tip + Vector3.UP * 0.18)

	# Upper central leader inside the crown so the silhouette peaks organically.
	var leader_top: Vector3 = fork + Vector3(rng.randf_range(-0.14, 0.14), h * 0.42, rng.randf_range(-0.14, 0.14))
	_add_branch(st, fork, leader_top, 0.125, 0.042, 5, BARK)
	sub_centers.append(leader_top + Vector3.UP * 0.15)

	# Inner dark foliage core: blocks see-through stick gaps from every angle.
	_add_cluster_shell(st, rng, crown_center, Vector3(rad * 0.62, h * 0.20, rad * 0.62), 20, rad * 0.72, rad * 0.90, leaf_col, atlas_q, 0.46, 0.64, crown_center, false)
	# Outer overlapping sub-crowns around every bough tip.
	for sc: Vector3 in sub_centers:
		_add_cluster_shell(st, rng, sc, Vector3(rad * 0.46, rad * 0.36, rad * 0.46), 11, rad * 0.60, rad * 0.80, leaf_col, atlas_q, 0.68, 1.02, crown_center, true)
	# Subtle dome cap cards for clean top-down aerial play-height views.
	_add_cluster_shell(st, rng, Vector3(0.0, h * 0.80, 0.0), Vector3(rad * 0.56, h * 0.10, rad * 0.56), 12, rad * 0.58, rad * 0.78, leaf_col, atlas_q, 0.84, 1.04, crown_center, true)
	return _finish_keep_normals(st)


static func birch(leaf_col: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 309
	var p0: Vector3 = Vector3.ZERO
	var p1: Vector3 = Vector3(0.08, 2.3, -0.05)
	var p2: Vector3 = Vector3(0.18, 4.5, 0.06)
	var p3: Vector3 = Vector3(0.06, 6.2, -0.04)
	_add_branch(st, p0, p1, 0.20, 0.145, 7, BIRCH_BARK)
	_add_branch(st, p1, p2, 0.145, 0.095, 6, BIRCH_BARK)
	_add_branch(st, p2, p3, 0.095, 0.036, 5, BIRCH_BARK)

	var fork2: Vector3 = p1 + Vector3(-0.78, 2.1, 0.45)
	_add_branch(st, p1, fork2, 0.105, 0.040, 5, BIRCH_BARK)

	var crown_center: Vector3 = Vector3(0.0, 4.9, 0.0)
	var hubs: Array[Vector3] = [
		Vector3(0.15, 4.3, 0.10),
		Vector3(-0.55, 4.4, 0.42),
		Vector3(0.58, 5.2, -0.35),
		Vector3(-0.32, 5.5, -0.22),
		Vector3(0.10, 6.3, 0.0),
	]
	for hub: Vector3 in hubs:
		_add_branch(st, p1 if hub.y < 4.6 else p2, hub, 0.06, 0.025, 4, BIRCH_BARK)
		_add_cluster_shell(st, rng, hub, Vector3(1.05, 0.85, 1.05), 14, 1.35, 1.75, leaf_col, Q_BIRCH, 0.56, 1.0, crown_center, true)
	# Core volume so birch never turns see-through.
	_add_cluster_shell(st, rng, Vector3(0.0, 4.9, 0.0), Vector3(0.95, 1.15, 0.95), 16, 1.30, 1.70, leaf_col, Q_BIRCH, 0.48, 0.72, crown_center, false)
	return _finish_keep_normals(st)


static func pine(leaf_col: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 411
	var h: float = 8.4
	# Tapered dark evergreen trunk with flared base.
	_add_branch(st, Vector3.ZERO, Vector3(0.0, 1.2, 0.0), 0.30, 0.22, 7, PINE_BARK)
	_add_branch(st, Vector3(0.0, 1.2, 0.0), Vector3(0.04, 4.6, -0.02), 0.22, 0.13, 6, PINE_BARK)
	_add_branch(st, Vector3(0.04, 4.6, -0.02), Vector3(0.0, h - 0.6, 0.0), 0.13, 0.03, 5, PINE_BARK)

	var crown_center: Vector3 = Vector3(0.0, 4.5, 0.0)
	var tiers: int = 7
	for t: int in range(tiers):
		var frac: float = float(t) / float(tiers - 1)
		var y: float = lerpf(1.75, h - 1.35, frac)
		var span: float = lerpf(2.85, 0.85, pow(frac, 0.92))
		var boughs: int = 7 if t < 3 else (6 if t < 5 else 5)
		var phase: float = float(t) * 1.15
		for b: int in range(boughs):
			var a: float = phase + (float(b) / float(boughs)) * TAU + rng.randf_range(-0.18, 0.18)
			var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
			var base: Vector3 = Vector3(0.0, y, 0.0)
			var droop: float = lerpf(-0.55, -0.18, frac)
			var b_len: float = span * rng.randf_range(0.86, 1.10)
			var tip: Vector3 = base + dir * b_len + Vector3.UP * droop
			var mid: Vector3 = base.lerp(tip, 0.56) + Vector3.UP * 0.14
			var normal: Vector3 = (dir * 0.65 + Vector3.UP * 0.76).normalized()
			var ao_in: float = lerpf(0.46, 0.72, frac)
			var ao_out: float = lerpf(0.76, 1.02, frac)
			var b_w: float = lerpf(1.75, 0.82, frac)
			_add_directional_frond(st, mid, (tip - base).normalized(), Vector3(0.0, 1.0, 0.0), b_len * 0.98, b_w, 0.22, leaf_col, Q_PINE, ao_in, ao_out, crown_center)
			# Vertical cross-tuft near outer tip so conifer whorls never flatten when viewed edge-on.
			var side_vec: Vector3 = Vector3(-dir.z, 0.0, dir.x)
			_add_directional_frond(st, mid + Vector3.UP * 0.18, (dir * 0.85 + Vector3.UP * 0.45).normalized(), side_vec, b_len * 0.82, b_w * 0.72, 0.16, leaf_col, Q_PINE, ao_in * 0.92, ao_out, crown_center)
			if normal.y < -10.0:
				continue

	# Upright leader plume at the very top.
	for i: int in range(3):
		var a: float = float(i) * (PI / 3.0)
		var side_v: Vector3 = Vector3(cos(a), 0.0, sin(a))
		_add_directional_frond(st, Vector3(0.0, h - 0.65, 0.0), Vector3.UP, side_v, 1.55, 1.05, 0.12, leaf_col, Q_PINE, 0.82, 1.02, crown_center)
	return _finish_keep_normals(st)


static func cypress(leaf_col: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 521
	var h: float = 9.0
	_add_branch(st, Vector3.ZERO, Vector3(0.0, 2.2, 0.0), 0.21, 0.12, 6, PINE_BARK)
	_add_branch(st, Vector3(0.0, 2.2, 0.0), Vector3(0.0, h - 0.8, 0.0), 0.12, 0.03, 5, PINE_BARK)

	var crown_center: Vector3 = Vector3(0.0, h * 0.50, 0.0)
	var tiers: int = 8
	for t: int in range(tiers):
		var frac: float = float(t) / float(tiers - 1)
		var y: float = lerpf(1.65, h - 1.15, frac)
		var radius: float = sin(clampf(frac * 0.92 + 0.14, 0.0, 1.0) * PI) * 1.12
		radius = maxf(0.32, radius)
		var plumes: int = 6 if t < 6 else 4
		var phase: float = float(t) * 0.95
		for p: int in range(plumes):
			var a: float = phase + (float(p) / float(plumes)) * TAU + rng.randf_range(-0.18, 0.18)
			var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
			var pos: Vector3 = dir * (radius * 0.42) + Vector3.UP * y
			var up_dir: Vector3 = (Vector3.UP * 0.90 + dir * 0.25).normalized()
			var ao: float = lerpf(0.56, 0.96, frac)
			_add_directional_frond(st, pos, up_dir, dir, lerpf(2.25, 1.35, frac), radius * 1.55, 0.22, leaf_col, Q_PINE, ao * 0.78, ao * 1.04, crown_center)
	_add_directional_frond(st, Vector3(0.0, h - 0.55, 0.0), Vector3.UP, Vector3.RIGHT, 1.45, 0.85, 0.10, leaf_col, Q_PINE, 0.86, 1.02, crown_center)
	_add_directional_frond(st, Vector3(0.0, h - 0.55, 0.0), Vector3.UP, Vector3.FORWARD, 1.45, 0.85, 0.10, leaf_col, Q_PINE, 0.86, 1.02, crown_center)
	return _finish_keep_normals(st)


static func willow(leaf_col: Color) -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 617
	var p0: Vector3 = Vector3.ZERO
	var fork: Vector3 = Vector3(0.05, 2.35, -0.04)
	_add_branch(st, p0, Vector3(0.02, 0.9, 0.02), 0.38, 0.28, 7, BARK)
	_add_branch(st, Vector3(0.02, 0.9, 0.02), fork, 0.28, 0.22, 6, BARK)

	var crown_center: Vector3 = Vector3(0.0, 3.8, 0.0)
	var limbs: int = 5
	for i: int in range(limbs):
		var a: float = float(i) / float(limbs) * TAU + rng.randf_range(-0.18, 0.18)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var elbow: Vector3 = fork + dir * 1.45 + Vector3.UP * 1.25
		var tip: Vector3 = fork + dir * 2.55 + Vector3.UP * 0.85
		_add_branch(st, fork, elbow, 0.14, 0.09, 5, BARK)
		_add_branch(st, elbow, tip, 0.09, 0.04, 4, BARK)
		# Upper broad dome foliage around each arching limb.
		_add_cluster_shell(st, rng, elbow + Vector3.UP * 0.45, Vector3(1.15, 0.85, 1.15), 8, 1.55, 2.05, leaf_col, Q_BIRCH, 0.62, 1.0, crown_center, true)
		# Cascading hanging willow curtains draping downward from each limb.
		for k: int in range(4):
			var da: float = a + rng.randf_range(-0.48, 0.48)
			var dr: float = rng.randf_range(2.05, 2.85)
			var top_pt: Vector3 = Vector3(cos(da) * dr, rng.randf_range(2.65, 3.65), sin(da) * dr)
			var out_n: Vector3 = Vector3(cos(da), 0.0, sin(da))
			_add_directional_frond(st, top_pt - Vector3.UP * 1.05, Vector3.DOWN, out_n, rng.randf_range(2.45, 3.25), rng.randf_range(1.65, 2.25), 0.28, leaf_col, Q_WILLOW, 0.62, 0.96, crown_center)

	# Full central dome cap so top-down play height reads as lush weeping willow.
	_add_cluster_shell(st, rng, Vector3(0.0, 4.35, 0.0), Vector3(1.85, 0.95, 1.85), 18, 1.65, 2.20, leaf_col, Q_BIRCH, 0.56, 1.02, crown_center, true)
	return _finish_keep_normals(st)


static func street_tree() -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 733
	var leaf: Color = SPECIES_COLOR[1]
	# Clear straight trunk (~2.6 m) so pedestrians and vehicles pass underneath cleanly.
	var p0: Vector3 = Vector3.ZERO
	var fork: Vector3 = Vector3(0.03, 2.55, -0.02)
	_add_branch(st, p0, Vector3(0.0, 0.6, 0.0), 0.21, 0.16, 7, BARK)
	_add_branch(st, Vector3(0.0, 0.6, 0.0), fork, 0.16, 0.125, 6, BARK)

	var crown_center: Vector3 = Vector3(0.0, 3.95, 0.0)
	var hubs: Array[Vector3] = [Vector3(0.0, 4.55, 0.0)]
	for i: int in range(4):
		var a: float = float(i) * (TAU * 0.25) + 0.35
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var tip: Vector3 = fork + dir * 1.05 + Vector3.UP * rng.randf_range(0.95, 1.25)
		_add_branch(st, fork, tip, 0.085, 0.032, 4, BARK)
		hubs.append(tip + Vector3.UP * 0.15)
	_add_branch(st, fork, Vector3(0.0, 4.35, 0.0), 0.095, 0.035, 4, BARK)

	# Dense inner core + rounded outer maple sprays.
	_add_cluster_shell(st, rng, crown_center, Vector3(0.95, 0.85, 0.95), 14, 1.25, 1.55, leaf, Q_MAPLE, 0.48, 0.68, crown_center, false)
	for hub: Vector3 in hubs:
		_add_cluster_shell(st, rng, hub, Vector3(0.75, 0.65, 0.75), 9, 1.15, 1.45, leaf, Q_MAPLE, 0.68, 1.02, crown_center, true)
	return _finish_keep_normals(st)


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


static func _add_cluster_shell(
	st: SurfaceTool,
	rng: RandomNumberGenerator,
	center: Vector3,
	radii: Vector3,
	count: int,
	min_size: float,
	max_size: float,
	col: Color,
	atlas_q: Vector2,
	ao_min: float,
	ao_max: float,
	crown_center: Vector3,
	vary_angle: bool
) -> void:
	var golden_angle: float = 2.39996323
	for i: int in range(count):
		var t: float = (float(i) + 0.5) / float(maxi(count, 1))
		var y_unit: float = lerpf(-0.78, 0.96, t)
		var ring_r: float = sqrt(maxf(0.0, 1.0 - y_unit * y_unit))
		var theta: float = float(i) * golden_angle + rng.randf_range(-0.35, 0.35)
		var dir: Vector3 = Vector3(cos(theta) * ring_r, y_unit, sin(theta) * ring_r)
		var r_mul: float = rng.randf_range(0.32, 0.84)
		var pos: Vector3 = center + Vector3(dir.x * radii.x, dir.y * radii.y, dir.z * radii.z) * r_mul
		var sz: float = rng.randf_range(min_size, max_size)
		var out_n: Vector3 = (pos - crown_center).normalized()
		if out_n.length_squared() < 0.01:
			out_n = Vector3.UP
		# Perturb card orientation away from a pure sphere tangent so cards read as branching leaf sprays, not floating shells.
		var tilt: Vector3 = Vector3(rng.randf_range(-0.68, 0.68), rng.randf_range(-0.42, 0.62), rng.randf_range(-0.68, 0.68))
		var card_n: Vector3 = (out_n + tilt).normalized()
		if card_n.length_squared() < 0.01:
			card_n = out_n
		var ref_up: Vector3 = Vector3.UP if absf(card_n.y) < 0.90 else Vector3.RIGHT
		var right: Vector3 = ref_up.cross(card_n).normalized()
		var up: Vector3 = card_n.cross(right).normalized()
		if vary_angle:
			var roll: float = rng.randf_range(0.0, TAU)
			var cr: float = cos(roll)
			var sr: float = sin(roll)
			var nr: Vector3 = right * cr + up * sr
			var nu: Vector3 = -right * sr + up * cr
			right = nr
			up = nu
		var ao: float = lerpf(ao_min, ao_max, clampf(y_unit * 0.5 + 0.5, 0.0, 1.0)) * rng.randf_range(0.90, 1.06)
		_add_cupped_card(st, pos, right, up, card_n, sz, sz * rng.randf_range(0.88, 1.12), sz * 0.14, col, atlas_q, ao, crown_center)


## Gently cupped 4-triangle leaf-spray card with smooth outward crown normals.
static func _add_cupped_card(
	st: SurfaceTool,
	center: Vector3,
	right: Vector3,
	up: Vector3,
	normal_hint: Vector3,
	w: float,
	h: float,
	cup: float,
	col: Color,
	atlas_q: Vector2,
	ao: float,
	crown_center: Vector3
) -> void:
	var hw: float = w * 0.5
	var hh: float = h * 0.5
	var p_c: Vector3 = center + normal_hint * cup
	var p_bl: Vector3 = center - right * hw - up * hh - normal_hint * (cup * 0.35)
	var p_br: Vector3 = center + right * hw - up * hh - normal_hint * (cup * 0.35)
	var p_tr: Vector3 = center + right * hw + up * hh - normal_hint * (cup * 0.35)
	var p_tl: Vector3 = center - right * hw + up * hh - normal_hint * (cup * 0.35)

	var pad: float = 0.008
	var u0: float = atlas_q.x + pad
	var u1: float = atlas_q.x + 0.5 - pad
	var v0: float = atlas_q.y + pad
	var v1: float = atlas_q.y + 0.5 - pad
	var uc: float = (u0 + u1) * 0.5
	var vc: float = (v0 + v1) * 0.5

	var uv_c: Vector2 = Vector2(uc, vc)
	var uv_bl: Vector2 = Vector2(u0, v1)
	var uv_br: Vector2 = Vector2(u1, v1)
	var uv_tr: Vector2 = Vector2(u1, v0)
	var uv_tl: Vector2 = Vector2(u0, v0)

	var ao_c: Vector2 = Vector2(1.0, clampf(ao * 1.08, 0.40, 1.05))
	var ao_e: Vector2 = Vector2(1.0, clampf(ao * 0.90, 0.38, 1.00))

	_emit_card_tri(st, p_bl, p_br, p_c, uv_bl, uv_br, uv_c, ao_e, ao_e, ao_c, col, crown_center)
	_emit_card_tri(st, p_br, p_tr, p_c, uv_br, uv_tr, uv_c, ao_e, ao_e, ao_c, col, crown_center)
	_emit_card_tri(st, p_tr, p_tl, p_c, uv_tr, uv_tl, uv_c, ao_e, ao_e, ao_c, col, crown_center)
	_emit_card_tri(st, p_tl, p_bl, p_c, uv_tl, uv_bl, uv_c, ao_e, ao_e, ao_c, col, crown_center)


## Directional cupped frond for conifer boughs, cypress plumes, and hanging willow curtains.
static func _add_directional_frond(
	st: SurfaceTool,
	center: Vector3,
	axis_up: Vector3,
	normal_hint: Vector3,
	length: float,
	width: float,
	cup: float,
	col: Color,
	atlas_q: Vector2,
	ao_base: float,
	ao_tip: float,
	crown_center: Vector3
) -> void:
	var up: Vector3 = axis_up.normalized()
	var n: Vector3 = (normal_hint - up * normal_hint.dot(up)).normalized()
	if n.length_squared() < 0.01:
		n = Vector3.RIGHT.cross(up).normalized()
	var right: Vector3 = up.cross(n).normalized()
	var hw: float = width * 0.5
	var hh: float = length * 0.5

	var p_c: Vector3 = center + n * cup
	var p_bl: Vector3 = center - right * hw - up * hh
	var p_br: Vector3 = center + right * hw - up * hh
	var p_tr: Vector3 = center + right * hw + up * hh - n * (cup * 0.45)
	var p_tl: Vector3 = center - right * hw + up * hh - n * (cup * 0.45)

	var pad: float = 0.008
	var u0: float = atlas_q.x + pad
	var u1: float = atlas_q.x + 0.5 - pad
	var v0: float = atlas_q.y + pad
	var v1: float = atlas_q.y + 0.5 - pad
	var uv_c: Vector2 = Vector2((u0 + u1) * 0.5, (v0 + v1) * 0.5)
	var uv_bl: Vector2 = Vector2(u0, v1)
	var uv_br: Vector2 = Vector2(u1, v1)
	var uv_tr: Vector2 = Vector2(u1, v0)
	var uv_tl: Vector2 = Vector2(u0, v0)

	var ao_b: Vector2 = Vector2(1.0, clampf(ao_base, 0.38, 1.05))
	var ao_t: Vector2 = Vector2(1.0, clampf(ao_tip, 0.38, 1.05))
	var ao_m: Vector2 = Vector2(1.0, clampf((ao_base + ao_tip) * 0.52, 0.38, 1.05))

	_emit_card_tri(st, p_bl, p_br, p_c, uv_bl, uv_br, uv_c, ao_b, ao_b, ao_m, col, crown_center)
	_emit_card_tri(st, p_br, p_tr, p_c, uv_br, uv_tr, uv_c, ao_b, ao_t, ao_m, col, crown_center)
	_emit_card_tri(st, p_tr, p_tl, p_c, uv_tr, uv_tl, uv_c, ao_t, ao_t, ao_m, col, crown_center)
	_emit_card_tri(st, p_tl, p_bl, p_c, uv_tl, uv_bl, uv_c, ao_t, ao_b, ao_m, col, crown_center)


static func _emit_card_tri(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	uv0: Vector2,
	uv1: Vector2,
	uv2: Vector2,
	uv2_0: Vector2,
	uv2_1: Vector2,
	uv2_2: Vector2,
	col: Color,
	crown_center: Vector3
) -> void:
	var pts: Array[Vector3] = [p0, p1, p2]
	var uvs: Array[Vector2] = [uv0, uv1, uv2]
	var uv2s: Array[Vector2] = [uv2_0, uv2_1, uv2_2]
	for k: int in range(3):
		var n: Vector3 = (pts[k] - crown_center).normalized()
		if n.length_squared() < 0.01:
			n = Vector3.UP
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(uvs[k])
		st.set_uv2(uv2s[k])
		st.add_vertex(pts[k])


## Tapered wooden trunk or limb segment with cylindrical bark UVs and outward radial normals.
static func _add_branch(st: SurfaceTool, from: Vector3, to: Vector3, r_bot: float, r_top: float, segs: int, col: Color) -> void:
	var span: Vector3 = to - from
	var length: float = span.length()
	if length < 0.001:
		return
	var axis: Vector3 = span / length
	var ref: Vector3 = Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT
	var right: Vector3 = axis.cross(ref).normalized()
	var forward: Vector3 = axis.cross(right).normalized()
	var v_bot: float = from.y * 0.65
	var v_top: float = to.y * 0.65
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
		var nms: Array[Vector3] = [n0, n1, n1, n0, n1, n0]
		var uvs: Array[Vector2] = [Vector2(u0, v_bot), Vector2(u1, v_bot), Vector2(u1, v_top), Vector2(u0, v_bot), Vector2(u1, v_top), Vector2(u0, v_top)]
		for k: int in range(6):
			st.set_color(col)
			st.set_normal(nms[k])
			st.set_uv(uvs[k])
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


## A crown: a ball with dents and bumps, so no two sides look alike.
static func _add_blob(st: SurfaceTool, center: Vector3, radii: Vector3, segs: int, col: Color, rings: int = 4) -> void:
	for r_i: int in range(rings):
		for s_i: int in range(segs):
			var v00: Vector3 = _blob_point(center, radii, r_i, s_i, rings, segs)
			var v10: Vector3 = _blob_point(center, radii, r_i, s_i + 1, rings, segs)
			var v01: Vector3 = _blob_point(center, radii, r_i + 1, s_i, rings, segs)
			var v11: Vector3 = _blob_point(center, radii, r_i + 1, s_i + 1, rings, segs)
			st.set_color(col)
			st.set_uv(Vector2.ZERO)
			st.set_uv2(Vector2.ZERO)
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
