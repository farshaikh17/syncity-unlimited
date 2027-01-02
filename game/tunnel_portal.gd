extends RefCounted
## The stone mouth of a tunnel, for a road or railway going into a mountain: a wall with a dark arched opening. It faces
## local -Z, the way the line comes from, and reaches back along +Z into the hill. The ground is at y = 0.

const STONE: Color = Color(0.44, 0.41, 0.36)
const TRIM: Color = Color(0.56, 0.52, 0.45)
const DARK: Color = Color(0.03, 0.03, 0.035)
const STEPS: int = 10


## `half` is half the width of the opening.
static func mesh(half: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spring: float = half * 0.7
	var wide: float = half * 1.7
	var tall: float = spring + half * 1.55
	var deep: float = half * 1.5
	for i: int in range(STEPS):
		var a: float = PI * float(i) / STEPS
		var b: float = PI * float(i + 1) / STEPS
		var in_a: Vector3 = Vector3(cos(a) * half, spring + sin(a) * half, 0.0)
		var in_b: Vector3 = Vector3(cos(b) * half, spring + sin(b) * half, 0.0)
		var rim_a: Vector3 = Vector3(cos(a) * half * 1.22, spring + sin(a) * half * 1.22, 0.0)
		var rim_b: Vector3 = Vector3(cos(b) * half * 1.22, spring + sin(b) * half * 1.22, 0.0)
		var out_a: Vector3 = Vector3(wide * (1.0 - 2.0 * float(i) / STEPS), tall, 0.0)
		var out_b: Vector3 = Vector3(wide * (1.0 - 2.0 * float(i + 1) / STEPS), tall, 0.0)
		_quad(st, in_a, in_b, rim_b, rim_a, TRIM)
		_quad(st, rim_a, rim_b, out_b, out_a, STONE)
		var back: Vector3 = Vector3(0.0, 0.0, 0.8)
		_quad(st, in_a, in_a + back, in_b + back, in_b, DARK.lerp(STONE, 0.25))
		_quad(st, Vector3(0.0, 0.0, 0.8), in_a + back, in_b + back, Vector3(0.0, 0.0, 0.8), DARK)
	for side: float in [-1.0, 1.0]:
		var x: float = side * half
		var rim: float = side * half * 1.22
		var edge: float = side * wide
		var back: Vector3 = Vector3(0.0, 0.0, 0.8)
		_quad(st, Vector3(x, 0, 0), Vector3(x, spring, 0), Vector3(rim, spring, 0), Vector3(rim, 0, 0), TRIM)
		_quad(st, Vector3(rim, 0, 0), Vector3(rim, spring, 0), Vector3(edge, tall, 0), Vector3(edge, 0, 0), STONE)
		_quad(st, Vector3(x, 0, 0), Vector3(x, 0, 0) + back, Vector3(x, spring, 0) + back, Vector3(x, spring, 0), DARK.lerp(STONE, 0.25))
		_quad(st, Vector3(0, 0, 0) + back, Vector3(x, 0, 0) + back, Vector3(x, spring, 0) + back, Vector3(0, spring, 0) + back, DARK)
		_quad(st, Vector3(edge, 0, 0), Vector3(edge, tall, 0), Vector3(edge, tall, deep), Vector3(edge, 0, deep), STONE.darkened(0.25))
	_quad(st, Vector3(-wide, tall, 0), Vector3(wide, tall, 0), Vector3(wide, tall, deep), Vector3(-wide, tall, deep), TRIM)
	st.generate_normals()
	return st.commit()


static func material() -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.95
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## A portal standing at `at`, with the hill lying towards `into`.
static func node(at: Vector3, into: Vector2, half: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh(half)
	mi.material_override = material()
	mi.transform = Transform3D(Basis(Vector3.UP, atan2(into.x, into.y)), at)
	return mi


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	st.set_color(colour)
	st.set_smooth_group(-1)
	for p: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(p)
