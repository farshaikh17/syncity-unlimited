class_name SlumModels
extends RefCounted
## Slum huts and the affordable homes that replace them (V3-124), one set for each city look. All shapes are original.
## A hut is about 2.3 m wide, three to a tile. An affordable home is about 3.6 m wide, two to a tile. +Z is the front.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const O := preload("res://game/buildinggen/building_mesh_ops.gd")
const HUTS: int = 4
const HOMES: int = 3
const TIN: Array[Color] = [Color(0.55, 0.58, 0.60), Color(0.56, 0.36, 0.24), Color(0.40, 0.50, 0.55), Color(0.46, 0.44, 0.40)]
const TARP: Color = Color(0.12, 0.36, 0.78)

static var _cache: Dictionary = {}


## The looks that have their own models; every other look uses the plain set.
static func style(theme: String) -> String:
	var base: String = CityThemes.base_of(theme)
	if base.begins_with("indian"):
		return "indian"
	return base if base == "american" or base == "european" else ""


static func mesh(look: String, improved: bool, variant: int) -> ArrayMesh:
	var key: String = "%s|%s|%d" % [look, improved, variant]
	if not _cache.has(key):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if improved:
			_home(st, look, variant)
		else:
			_hut(st, look, variant)
		_cache[key] = st.commit()
	return _cache[key] as ArrayMesh


static func _box(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, mat: float = O.MAT_TRIM, top: float = -1.0) -> void:
	O.add_box(st, at, size, col, mat, 0.2, 0.4, top)


## A sheet of roofing that slopes from the front down to the back.
static func _lean_roof(st: SurfaceTool, y: float, w: float, d: float, col: Color) -> void:
	for i: int in range(3):
		var t: float = float(i) - 1.0
		_box(st, Vector3(0.0, y - 0.14 * t * -1.0, t * d / 3.0), Vector3(w, 0.1, d / 3.0 + 0.1), col.darkened(0.05 * float(i)))


static func _hut(st: SurfaceTool, look: String, variant: int) -> void:
	var walls: Array[Color]
	match look:
		"american":
			walls = [Color(0.60, 0.46, 0.32), Color(0.62, 0.66, 0.66), Color(0.50, 0.36, 0.26), Color(0.72, 0.68, 0.54)]
		"european":
			walls = [Color(0.62, 0.34, 0.26), Color(0.58, 0.56, 0.52), Color(0.46, 0.36, 0.28), Color(0.70, 0.62, 0.50)]
		"indian":
			walls = [Color(0.66, 0.32, 0.22), Color(0.40, 0.62, 0.70), Color(0.78, 0.66, 0.46), Color(0.55, 0.53, 0.50)]
		_:
			walls = [Color(0.66, 0.45, 0.30), Color(0.55, 0.54, 0.49), Color(0.72, 0.62, 0.48), Color(0.43, 0.54, 0.57)]
	var wall: Color = walls[variant % walls.size()]
	var h: float = 1.9 + 0.2 * float(variant % 3)
	var w: float = 2.2 if variant != 2 else 1.9
	var d: float = 2.7
	_box(st, Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d), wall, O.MAT_BRICK if look == "indian" and variant == 0 else O.MAT_TRIM)
	_box(st, Vector3(-0.35, 0.75, d * 0.5 + 0.02), Vector3(0.6, 1.5, 0.05), Color(0.22, 0.20, 0.18))
	_box(st, Vector3(0.55, 1.2, d * 0.5 + 0.02), Vector3(0.5, 0.45, 0.05), Color(0.16, 0.20, 0.26))
	var tin: Color = TIN[(variant + (1 if look == "european" else 0)) % TIN.size()]
	if look == "american" and variant % 2 == 0:
		# A timber shack with a pitched roof and a porch post.
		O.add_gable_roof(st, Vector3(0.0, h, 0.0), w, d, 0.6, tin, wall, O.MAT_TRIM, 0.2, 0.4, 0.2)
		_box(st, Vector3(0.0, h * 0.82, d * 0.5 + 0.45), Vector3(w, 0.08, 0.9), tin.darkened(0.15))
		_box(st, Vector3(w * 0.45, h * 0.4, d * 0.5 + 0.8), Vector3(0.1, h * 0.8, 0.1), wall.darkened(0.3))
	else:
		_lean_roof(st, h + 0.08, w + 0.35, d + 0.4, tin)
		# Stones and an old tyre hold the roofing down.
		_box(st, Vector3(-0.5, h + 0.28, 0.4), Vector3(0.4, 0.22, 0.4), Color(0.55, 0.52, 0.48), O.MAT_STONE)
		LB.add_frustum(st, Vector3(0.5, h + 0.16, -0.5), 0.34, 0.34, 0.18, 8, Color(0.10, 0.10, 0.11), O.MAT_TRIM)
	if look == "indian":
		if variant % 2 == 1:
			# A blue tarpaulin over the leaking half.
			_box(st, Vector3(0.45, h + 0.22, 0.25), Vector3(w * 0.6, 0.08, d * 0.55), TARP)
		# A water drum, clay pots and washing on a line.
		LB.add_frustum(st, Vector3(w * 0.5 + 0.1, 0.0, d * 0.35), 0.3, 0.3, 0.85, 8, TARP, O.MAT_TRIM)
		LB.add_frustum(st, Vector3(-w * 0.45, 0.0, d * 0.5 + 0.3), 0.22, 0.12, 0.4, 8, Color(0.66, 0.34, 0.20), O.MAT_TRIM)
		if variant >= 2:
			var cloth: Array[Color] = [Color(0.86, 0.22, 0.40), Color(0.96, 0.70, 0.14), Color(0.20, 0.60, 0.50)]
			for i: int in range(3):
				_box(st, Vector3(-0.6 + 0.6 * float(i), h - 0.55, d * 0.5 + 0.55), Vector3(0.42, 0.6, 0.04), cloth[i])
	elif look == "american":
		if variant % 2 == 1:
			LB.add_frustum(st, Vector3(w * 0.5 + 0.15, 0.0, d * 0.3), 0.3, 0.3, 0.9, 8, Color(0.55, 0.28, 0.16), O.MAT_TRIM)
	elif look == "european":
		# A crooked stovepipe.
		_box(st, Vector3(-w * 0.3, h + 0.6, -d * 0.2), Vector3(0.18, 1.1, 0.18), Color(0.16, 0.16, 0.17))
	if variant == 3:
		# A lean-to shed of odds and ends.
		_box(st, Vector3(0.0, 0.55, -d * 0.5 - 0.35), Vector3(w * 0.7, 1.1, 0.7), walls[(variant + 1) % walls.size()])


static func _home(st: SurfaceTool, look: String, variant: int) -> void:
	var walls: Array[Color]
	var roof: Color = Color(0.66, 0.30, 0.20)
	match look:
		"american":
			walls = [Color(0.93, 0.90, 0.80), Color(0.62, 0.74, 0.84), Color(0.90, 0.78, 0.56)]
			roof = Color(0.30, 0.32, 0.36)
		"european":
			walls = [Color(0.66, 0.32, 0.24), Color(0.92, 0.86, 0.70), Color(0.74, 0.46, 0.32)]
		"indian":
			walls = [Color(0.96, 0.80, 0.52), Color(0.94, 0.62, 0.48), Color(0.62, 0.82, 0.80)]
		_:
			walls = [Color(0.91, 0.86, 0.75), Color(0.85, 0.70, 0.55), Color(0.74, 0.82, 0.77)]
	var wall: Color = walls[variant % walls.size()]
	var w: float = 3.6
	var d: float = 4.2
	var h: float = 5.6 if look != "american" else 4.6
	_box(st, Vector3(0.0, h * 0.5, 0.0), Vector3(w, h, d), wall, O.MAT_WALL, O.MAT_ROOF)
	_box(st, Vector3(0.0, 0.12, 0.0), Vector3(w + 0.2, 0.24, d + 0.2), Color(0.60, 0.58, 0.55), O.MAT_STONE)
	match look:
		"american":
			O.add_gable_roof(st, Vector3(0.0, h, 0.0), w, d, 1.3, roof, wall, O.MAT_WALL, 0.2, 0.4, 0.3)
			_box(st, Vector3(0.0, 2.5, d * 0.5 + 0.55), Vector3(w, 0.14, 1.1), roof)
			for sx: float in [-1.0, 1.0]:
				_box(st, Vector3(sx * (w * 0.5 - 0.15), 1.25, d * 0.5 + 0.95), Vector3(0.14, 2.5, 0.14), Color(0.96, 0.96, 0.94))
		"european":
			O.add_gable_roof(st, Vector3(0.0, h, 0.0), w, d, 1.9, roof, wall, O.MAT_WALL, 0.2, 0.4, 0.25)
			_box(st, Vector3(w * 0.25, h + 1.7, -0.6), Vector3(0.5, 1.2, 0.5), Color(0.55, 0.28, 0.22), O.MAT_BRICK)
			_box(st, Vector3(0.0, 1.15, d * 0.5 + 0.05), Vector3(1.0, 2.3, 0.1), Color(0.20, 0.34, 0.28))
		_:
			# A flat roof to sit out on, with a balcony along the upper floor.
			O.add_parapet_roof(st, Vector3(0.0, h, 0.0), w, d, Color(0.66, 0.62, 0.56), wall.darkened(0.15), 0.6, 0.2, 0.4)
			_box(st, Vector3(0.0, 2.9, d * 0.5 + 0.45), Vector3(w, 0.16, 0.9), wall.darkened(0.2), O.MAT_STONE)
			_box(st, Vector3(0.0, 3.45, d * 0.5 + 0.86), Vector3(w, 0.9, 0.08), Color(0.96, 0.96, 0.94) if look == "indian" else Color(0.34, 0.36, 0.40))
			if look == "indian":
				LB.add_frustum(st, Vector3(-w * 0.22, h + 0.5, -d * 0.22), 0.55, 0.55, 1.0, 10, Color(0.10, 0.10, 0.11), O.MAT_TRIM)
			else:
				_box(st, Vector3(0.0, h + 0.45, -0.4), Vector3(w * 0.7, 0.12, d * 0.4), Color(0.12, 0.20, 0.44), O.MAT_GLASS)
