class_name ShowcaseTree
extends RefCounted
## Original young street maple. Open crown with tapered, connected limbs.
## UVs belong to the leaf cards; UV2.x marks wood (0) or a card (1).

const BARK: Color = Color("#635445")
const LEAF: Color = Color("#647c46")
const LEAF_UVS: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]


static func build() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fork: Vector3 = Vector3(0.07, 2.1, -0.06)
	var stem: Vector3 = Vector3(-0.09, 3.9, 0.12)
	var foot: Vector3 = Vector3(-0.03, 0.4, 0.04)
	_wood(st, Vector3.ZERO, foot, 0.23, 0.145, 8)
	_wood(st, foot, fork, 0.151, 0.12, 7)
	_wood(st, fork, stem, 0.128, 0.074, 7)
	var leader: Vector3 = Vector3(-0.24, 5.07, 0.25)
	_wood(st, stem, leader, 0.081, 0.026, 6)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 721
	for limb: int in range(8):
		var fraction: float = float(limb) / 7.0
		var angle: float = float(limb) * 2.40
		var spread: float = lerpf(1.85, 0.78, fraction)
		var origin: Vector3 = fork.lerp(leader, fraction * 0.90)
		var direction: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var elbow: Vector3 = origin + direction * spread * 0.59 + Vector3.UP * 0.65
		var tip: Vector3 = origin + direction * spread + Vector3.UP * rng.randf_range(1.28, 1.85)
		var radius: float = lerpf(0.092, 0.046, fraction)
		_wood(st, origin, elbow, radius, radius * 0.57, 6)
		_wood(st, elbow, tip, radius * 0.60, 0.012, 5)
		for twig: int in range(4):
			var start: Vector3 = elbow.lerp(tip, 0.08 + float(twig) * 0.23)
			var splay: Vector3 = direction.rotated(Vector3.UP, -0.92 if twig % 2 == 0 else 0.92)
			var end: Vector3 = start + splay * rng.randf_range(0.32, 0.68) + Vector3.UP * rng.randf_range(0.28, 0.58)
			_wood(st, start, end, radius * 0.29, 0.006, 4)
			for leaves: int in range(17):
				var offset: Vector3 = Vector3(rng.randf_range(-0.27, 0.27), rng.randf_range(-0.22, 0.25), rng.randf_range(-0.27, 0.27))
				var point: Vector3 = start.lerp(end, rng.randf_range(0.33, 1.0)) + offset
				_leaf_pair(st, point, rng)
	return st.commit()


static func _wood(st: SurfaceTool, from: Vector3, to: Vector3, bottom: float, top: float, sides: int) -> void:
	var axis: Vector3 = (to - from).normalized()
	var right: Vector3 = axis.cross(Vector3.FORWARD).normalized()
	var forward: Vector3 = axis.cross(right)
	for i: int in range(sides):
		var a: float = TAU * float(i) / float(sides)
		var b: float = TAU * float(i + 1) / float(sides)
		var u: Vector3 = right * cos(a) + forward * sin(a)
		var v: Vector3 = right * cos(b) + forward * sin(b)
		var points: Array[Vector3] = [from + u * bottom, from + v * bottom, to + v * top, to + u * top]
		if from.is_zero_approx():
			points[0].y = 0.0
			points[1].y = 0.0
		var normals: Array[Vector3] = [u, v, v, u]
		for index: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(BARK)
			st.set_normal(normals[index])
			st.set_uv(Vector2(a / TAU, points[index].y))
			st.set_uv2(Vector2.ZERO)
			st.add_vertex(points[index])


static func _leaf_pair(st: SurfaceTool, point: Vector3, rng: RandomNumberGenerator) -> void:
	var size: float = rng.randf_range(0.16, 0.24)
	var turn: float = rng.randf() * TAU
	var tilt: float = rng.randf_range(-0.92, 0.92)
	var tone: Color = LEAF.lerp(Color("#789755"), rng.randf())
	var atlas_cell: Vector2 = Vector2(rng.randi_range(0, 1), rng.randi_range(0, 1))
	for crossed: int in range(2):
		var basis: Basis = Basis(Vector3.UP, turn + float(crossed) * PI * 0.5) * Basis(Vector3.RIGHT, tilt)
		for index: int in [0, 1, 2, 0, 2, 3]:
			var uv: Vector2 = LEAF_UVS[index]
			var p: Vector3 = Vector3((uv.x - 0.5) * 1.9, 0.5 - uv.y, 0.0) * size
			st.set_color(tone)
			st.set_normal(basis.z)
			st.set_uv((uv * 0.98 + Vector2(0.01, 0.01) + atlas_cell) * 0.5)
			st.set_uv2(Vector2(1.0, 0.0))
			st.add_vertex(point + basis * p)
