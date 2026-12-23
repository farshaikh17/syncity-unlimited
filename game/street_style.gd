class_name StreetStyle
extends RefCounted
## The small things on the pavement, drawn to fit the look of the city: benches, bins, signs, bus shelters and railings.
## Every look has one mesh of each kind, so changing the look never adds draw calls.

const LOOKS: Array[String] = ["default", "indian", "american", "european", "glass", "future", "mono"]
const RAIL_M: float = 3.2

## Colours: seat, metal, bin, shelter roof, back wall of the shelter, railing.
const COLOURS: Dictionary = {
	"default": [Color(0.42, 0.28, 0.17), Color(0.24, 0.27, 0.30), Color(0.22, 0.28, 0.24), Color(0.32, 0.35, 0.38), Color(0.55, 0.66, 0.72), Color(0.36, 0.38, 0.40)],
	"indian": [Color(0.72, 0.66, 0.56), Color(0.16, 0.36, 0.42), Color(0.13, 0.42, 0.27), Color(0.76, 0.36, 0.16), Color(0.86, 0.74, 0.46), Color(0.16, 0.40, 0.30)],
	"american": [Color(0.46, 0.27, 0.15), Color(0.13, 0.15, 0.17), Color(0.17, 0.24, 0.36), Color(0.17, 0.27, 0.22), Color(0.55, 0.66, 0.72), Color(0.12, 0.13, 0.14)],
	"european": [Color(0.40, 0.25, 0.14), Color(0.09, 0.20, 0.15), Color(0.10, 0.23, 0.17), Color(0.12, 0.26, 0.20), Color(0.62, 0.70, 0.70), Color(0.09, 0.19, 0.15)],
	"glass": [Color(0.70, 0.72, 0.73), Color(0.56, 0.59, 0.61), Color(0.42, 0.45, 0.47), Color(0.72, 0.75, 0.77), Color(0.42, 0.60, 0.68), Color(0.62, 0.65, 0.67)],
	"future": [Color(0.90, 0.93, 0.94), Color(0.80, 0.85, 0.87), Color(0.86, 0.90, 0.92), Color(0.92, 0.95, 0.96), Color(0.24, 0.68, 0.78), Color(0.88, 0.92, 0.94)],
	"mono": [Color(0.72, 0.70, 0.66), Color(0.50, 0.49, 0.47), Color(0.60, 0.58, 0.55), Color(0.76, 0.74, 0.70), Color(0.66, 0.66, 0.64), Color(0.56, 0.55, 0.53)],
}
const GLOW: Color = Color(0.35, 0.88, 1.0)
const SIGN_RED: Color = Color(0.76, 0.14, 0.12)
const SIGN_WHITE: Color = Color(0.92, 0.92, 0.90)


## The look of the street for a city theme such as "european" or "mono#e8e2d6". A mix, and looks from mods, get the classic one.
static func look_for(city_theme: String) -> String:
	var base: String = city_theme.get_slice("#", 0)
	return base if LOOKS.has(base) else "default"


static func _begin() -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _done(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()


static func _box(st: SurfaceTool, c: Vector3, sz: Vector3, col: Color) -> void:
	RoadFurniture._box(st, c, sz, col)


## A bench with a bin beside it, and one small thing that belongs to the look.
static func bench_and_bin(look: String) -> ArrayMesh:
	var c: Array = COLOURS[look] as Array
	var seat: Color = c[0] as Color
	var metal: Color = c[1] as Color
	var bin: Color = c[2] as Color
	var st: SurfaceTool = _begin()
	match look:
		"indian": # a stone slab on two blocks, a round-shouldered bin on a stand, a clay water pot
			_box(st, Vector3(0.0, 0.46, 0.0), Vector3(1.5, 0.12, 0.46), seat)
			for s: float in [-0.5, 0.5]:
				_box(st, Vector3(s, 0.20, 0.0), Vector3(0.22, 0.40, 0.40), seat.darkened(0.2))
			_box(st, Vector3(1.15, 0.58, 0.0), Vector3(0.40, 0.56, 0.40), bin)
			_box(st, Vector3(1.15, 0.88, 0.0), Vector3(0.44, 0.06, 0.44), Color(0.86, 0.68, 0.16))
			_box(st, Vector3(1.15, 0.15, 0.0), Vector3(0.08, 0.30, 0.30), metal)
			_box(st, Vector3(-1.1, 0.20, 0.0), Vector3(0.38, 0.36, 0.38), Color(0.66, 0.34, 0.20))
			_box(st, Vector3(-1.1, 0.42, 0.0), Vector3(0.24, 0.10, 0.24), Color(0.56, 0.28, 0.17))
		"glass": # a floating slab with no back, a slim steel bin, a bollard
			_box(st, Vector3(0.0, 0.44, 0.0), Vector3(1.8, 0.10, 0.50), seat)
			_box(st, Vector3(0.0, 0.20, 0.0), Vector3(1.0, 0.38, 0.30), metal.darkened(0.3))
			_box(st, Vector3(1.25, 0.48, 0.0), Vector3(0.28, 0.96, 0.28), bin)
			_box(st, Vector3(-1.25, 0.42, 0.0), Vector3(0.14, 0.84, 0.14), metal)
		"future": # a white pod seat with a lit edge, a lit bin
			_box(st, Vector3(0.0, 0.26, 0.0), Vector3(1.7, 0.36, 0.56), seat)
			_box(st, Vector3(0.0, 0.47, 0.0), Vector3(1.8, 0.06, 0.62), GLOW)
			_box(st, Vector3(0.0, 0.72, -0.26), Vector3(1.5, 0.40, 0.08), seat)
			_box(st, Vector3(1.2, 0.45, 0.0), Vector3(0.34, 0.90, 0.34), bin)
			_box(st, Vector3(1.2, 0.72, 0.0), Vector3(0.36, 0.07, 0.36), GLOW)
		_: # planks on metal legs, a bin with a lid, a hydrant or a bollard
			for z: float in [-0.14, 0.02, 0.18]:
				_box(st, Vector3(0.0, 0.46, z), Vector3(1.5, 0.06, 0.12), seat)
			for y: float in [0.66, 0.84]:
				_box(st, Vector3(0.0, y, -0.24), Vector3(1.5, 0.12, 0.05), seat)
			for s: float in [-0.62, 0.62]:
				_box(st, Vector3(s, 0.22, 0.02), Vector3(0.08, 0.44, 0.44), metal)
				_box(st, Vector3(s, 0.64, -0.21), Vector3(0.06, 0.50, 0.05), metal)
			_box(st, Vector3(1.1, 0.40, 0.0), Vector3(0.38, 0.80, 0.38), bin)
			_box(st, Vector3(1.1, 0.84, 0.0), Vector3(0.44, 0.08, 0.44), metal)
			if look == "european": # an iron bollard with a pale ring
				_box(st, Vector3(-1.1, 0.42, 0.0), Vector3(0.16, 0.84, 0.16), metal)
				_box(st, Vector3(-1.1, 0.70, 0.0), Vector3(0.18, 0.08, 0.18), SIGN_WHITE)
				_box(st, Vector3(-1.1, 0.88, 0.0), Vector3(0.22, 0.10, 0.22), metal)
			elif look != "mono": # a hydrant
				_box(st, Vector3(-1.1, 0.30, 0.0), Vector3(0.22, 0.60, 0.22), SIGN_RED)
				_box(st, Vector3(-1.1, 0.42, 0.0), Vector3(0.38, 0.12, 0.12), SIGN_RED)
				_box(st, Vector3(-1.1, 0.64, 0.0), Vector3(0.16, 0.10, 0.16), SIGN_WHITE)
	return _done(st)


## The stop sign: a red eight-sided plate with a white edge everywhere, on the pole of the look.
static func stop_sign(look: String) -> ArrayMesh:
	var metal: Color = (COLOURS[look] as Array)[1] as Color
	var st: SurfaceTool = _begin()
	match look:
		"indian": # red and white bands
			for i: int in range(5):
				_box(st, Vector3(0.0, 0.2 + float(i) * 0.4, 0.0), Vector3(0.10, 0.4, 0.10), SIGN_WHITE if i % 2 == 0 else SIGN_RED)
		"european":
			_box(st, Vector3(0.0, 1.0, 0.0), Vector3(0.09, 2.0, 0.09), metal)
			_box(st, Vector3(0.0, 0.15, 0.0), Vector3(0.22, 0.30, 0.22), metal)
		"future":
			_box(st, Vector3(0.0, 1.0, 0.0), Vector3(0.14, 2.0, 0.08), metal)
			_box(st, Vector3(0.0, 1.0, 0.045), Vector3(0.04, 1.8, 0.02), GLOW)
		_:
			_box(st, Vector3(0.0, 1.0, 0.0), Vector3(0.08, 2.0, 0.08), metal.lightened(0.2))
	_plate(st, Vector3(0.0, 2.25, 0.0), 0.36, 0.05, SIGN_WHITE)
	_plate(st, Vector3(0.0, 2.25, 0.0), 0.31, 0.07, SIGN_RED)
	return _done(st)


## An eight-sided plate seen from both sides.
static func _plate(st: SurfaceTool, c: Vector3, r: float, thick: float, col: Color) -> void:
	for face: float in [1.0, -1.0]:
		for i: int in range(8):
			var a: float = (float(i) + 0.5) * TAU / 8.0
			var b: float = (float(i) + 1.5) * TAU / 8.0
			var pa: Vector3 = c + Vector3(cos(a) * r, sin(a) * r, thick * 0.5 * face)
			var pb: Vector3 = c + Vector3(cos(b) * r, sin(b) * r, thick * 0.5 * face)
			var mid: Vector3 = c + Vector3(0.0, 0.0, thick * 0.5 * face)
			for p: Vector3 in ([mid, pb, pa] if face > 0.0 else [mid, pa, pb]):
				st.set_color(col)
				st.add_vertex(p)


static func bus_shelter(look: String) -> ArrayMesh:
	var c: Array = COLOURS[look] as Array
	var metal: Color = c[1] as Color
	var roof: Color = c[3] as Color
	var wall: Color = c[4] as Color
	var st: SurfaceTool = _begin()
	var post: float = 0.16 if look == "indian" or look == "future" else 0.10
	for s: float in [-1.35, 1.35]:
		_box(st, Vector3(s, 1.15, 0.0), Vector3(post, 2.3, post), metal)
	_box(st, Vector3(0.0, 1.2, -0.35), Vector3(2.6, 1.7, 0.06), wall)
	_box(st, Vector3(0.0, 0.45, 0.0), Vector3(2.1, 0.10, 0.40), c[0] as Color)
	_box(st, Vector3(0.0, 2.34, 0.15), Vector3(3.1, 0.12, 1.35), roof)
	match look:
		"indian": # a painted board along the roof
			_box(st, Vector3(0.0, 2.58, 0.80), Vector3(3.1, 0.40, 0.06), Color(0.92, 0.88, 0.76))
			_box(st, Vector3(0.0, 2.58, 0.84), Vector3(2.5, 0.16, 0.03), Color(0.70, 0.20, 0.14))
		"european", "american": # a small ridge on the roof
			_box(st, Vector3(0.0, 2.47, 0.15), Vector3(2.7, 0.16, 0.85), roof.lightened(0.06))
			_box(st, Vector3(0.0, 2.60, 0.15), Vector3(2.4, 0.12, 0.36), roof.lightened(0.12))
		"future":
			_box(st, Vector3(0.0, 2.30, 0.84), Vector3(3.1, 0.06, 0.05), GLOW)
			_box(st, Vector3(0.0, 0.38, 0.21), Vector3(2.1, 0.04, 0.03), GLOW)
	return _done(st)


## A short railing along the kerb of a bigger road.
static func railing(look: String) -> ArrayMesh:
	var col: Color = (COLOURS[look] as Array)[5] as Color
	var st: SurfaceTool = _begin()
	var half: float = RAIL_M * 0.5
	match look:
		"glass", "future":
			var pane: Color = (COLOURS[look] as Array)[4] as Color
			_box(st, Vector3(0.0, 0.50, 0.0), Vector3(RAIL_M - 0.2, 0.70, 0.03), pane)
			for s: float in [-half, 0.0, half]:
				_box(st, Vector3(s, 0.45, 0.0), Vector3(0.07, 0.90, 0.07), col)
			_box(st, Vector3(0.0, 0.92, 0.0), Vector3(RAIL_M + 0.07, 0.06, 0.09), GLOW if look == "future" else col)
		"indian": # iron bars between white posts
			for s: float in [-half, half]:
				_box(st, Vector3(s, 0.48, 0.0), Vector3(0.18, 0.96, 0.18), Color(0.88, 0.86, 0.78))
			_bars(st, half, 9, 0.80, col)
		"mono", "default": # two plain rails
			for s: float in [-half, 0.0, half]:
				_box(st, Vector3(s, 0.42, 0.0), Vector3(0.08, 0.84, 0.08), col)
			for y: float in [0.42, 0.82]:
				_box(st, Vector3(0.0, y, 0.0), Vector3(RAIL_M, 0.07, 0.06), col)
		_: # upright iron bars; the European posts end in a knob
			for s: float in [-half, half]:
				_box(st, Vector3(s, 0.46, 0.0), Vector3(0.10, 0.92, 0.10), col)
				if look == "european":
					_box(st, Vector3(s, 0.99, 0.0), Vector3(0.16, 0.14, 0.16), col.lightened(0.1))
			_bars(st, half, 13, 0.80, col)
	return _done(st)


static func _bars(st: SurfaceTool, half: float, count: int, h: float, col: Color) -> void:
	for y: float in [0.14, h]:
		_box(st, Vector3(0.0, y, 0.0), Vector3(half * 2.0, 0.05, 0.05), col)
	for i: int in range(1, count):
		_box(st, Vector3(lerpf(-half, half, float(i) / float(count)), h * 0.5 + 0.05, 0.0), Vector3(0.035, h - 0.1, 0.035), col)
