class_name FutureLandmarks
extends RefCounted
## The futuristic expansion: a fusion power plant, a holographic plaza and the Skyspire, a giant tower that grows one section at
## a time. All shapes are original. White shells, tinted glass and thin lines of light that glow at night. +Z is the street front.

const LB := preload("res://game/buildinggen/landmark_builder.gd")
const OPS := preload("res://game/buildinggen/building_mesh_ops.gd")
const STONE: float = OPS.MAT_STONE
const TRIM: float = OPS.MAT_TRIM
const LAWN: float = OPS.MAT_LAWN
const GLASS: float = OPS.MAT_GLASS
const SIGN: float = OPS.MAT_SIGN
const WALL: float = OPS.MAT_WALL
const WHITE: Color = Color(0.90, 0.93, 0.95)
const SHELL: Color = Color(0.80, 0.85, 0.88)
const TINT: Color = Color(0.22, 0.46, 0.58)
const CYAN: Color = Color(0.35, 0.88, 1.0)
const MINT: Color = Color(0.45, 1.0, 0.82)
const GOLD: Color = Color(1.0, 0.84, 0.38)
const GREEN: Color = Color(0.30, 0.62, 0.36)

## Heights used by the Skyspire. A mega tower stands above everything else from the day it is built: the podium is its own
## great shaft, and the levels the player adds stack on top of it. See docs/MEGA-TOWER-SIZES.md.
const SECTION_H: float = 20.0
const PODIUM_H: float = 170.0
const LOBBY_H: float = 16.0
const SIDES: int = 20
## Order from the bottom up, and the most of each. The same ids are in data/extensions.json.
const SECTIONS: Array[String] = ["sky_homes", "sky_market", "sky_offices", "sky_garden", "sky_industry", "sky_tourism", "sky_services", "sky_transport"]
const CROWNS: Array[String] = ["sky_crown", "sky_needle", "sky_dome"]


static func build(st: SurfaceTool, def_id: String, w: float, d: float, variant: int = 0) -> bool:
	if MegaModels.build(st, def_id, w, d, variant):
		return true
	match def_id:
		"skyspire":
			_skyspire(st, w, d, variant)
		"fusion_plant":
			_fusion_plant(st, w, d)
		"holo_plaza":
			_holo_plaza(st, w, d)
		"sky_well":
			_sky_well(st, w, d)
		"zero_waste_tower":
			_zero_waste(st, w, d)
		"med_spire":
			_med_spire(st, w, d)
		"learning_spire":
			_learning_spire(st, w, d)
		_:
			return false
	return true


## A tower's levels in order (4 bits each) and its crown (0 none, then the place in CROWNS plus one), as one number so the
## picture can be cached.
static func pack_levels(levels: Array[int], crown: int) -> int:
	var v: int = 0
	for i: int in range(mini(levels.size(), Extensions.MAX_LEVELS)):
		v |= (levels[i] + 1) << (4 * i)
	return v | (crown << (4 * Extensions.MAX_LEVELS))


static func unpack_levels(variant: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(Extensions.MAX_LEVELS):
		var code: int = (variant >> (4 * i)) & 15
		if code > 0 and code <= SECTIONS.size():
			out.append(code - 1)
	return out


static func crown_of(variant: int) -> int:
	return (variant >> (4 * Extensions.MAX_LEVELS)) & 3


## Counts of homes, market, offices and garden levels, and whether there is a crown (for the pictures tools and tests).
static func pack_sections(counts: Array[int]) -> int:
	var levels: Array[int] = []
	for kind: int in range(4):
		for _i: int in range(counts[kind]):
			levels.append(kind)
	return pack_levels(levels, counts[4])


static func unpack_sections(variant: int) -> Array[int]:
	var out: Array[int] = [0, 0, 0, 0, mini(1, crown_of(variant))]
	for kind: int in unpack_levels(variant):
		if kind < 4:
			out[kind] += 1
	return out


static func _ring(st: SurfaceTool, c: Vector3, r: float, h: float, col: Color) -> void:
	LB.add_frustum(st, c, r, r, h, SIDES, col, SIGN, true)


static func _skyspire(st: SurfaceTool, w: float, d: float, variant: int) -> void:
	var levels: Array[int] = unpack_levels(variant)
	var crown: int = crown_of(variant)
	var r_base: float = minf(w, d) * 0.46
	LB._slab(st, w, d, Color(0.82, 0.86, 0.88), STONE)
	# A ring of light in the paving and four planters.
	_ring(st, Vector3(0.0, 0.1, 0.0), r_base * 0.98, 0.1, CYAN)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			OPS.add_box(st, Vector3(sx * w * 0.4, 0.45, sz * d * 0.4), Vector3(2.4, 0.7, 2.4), Color(0.62, 0.66, 0.68), STONE, 1.0, 0.2)
			OPS.add_mini_tree(st, Vector3(sx * w * 0.4, 0.8, sz * d * 0.4), 4.0, GREEN, 0.3)
	# Podium: a wide glass lobby, then the great shaft with a band of windows every few floors, and a deck for the levels.
	LB.add_frustum(st, Vector3(0.0, 0.1, 0.0), r_base * 0.95, r_base * 0.95, LOBBY_H, SIDES, TINT, GLASS, false)
	LB.add_frustum(st, Vector3(0.0, LOBBY_H, 0.0), r_base, r_base, 1.2, SIDES, WHITE, STONE, true)
	_ring(st, Vector3(0.0, LOBBY_H - 0.4, 0.0), r_base * 1.01, 0.5, CYAN)
	var foot: float = LOBBY_H + 1.2
	LB.add_frustum(st, Vector3(0.0, foot, 0.0), r_base * 0.82, r_base * 0.64, PODIUM_H - foot, SIDES, WHITE, WALL, false)
	var band: float = foot + 3.0
	while band < PODIUM_H - 10.0:
		var t: float = (band - foot) / (PODIUM_H - foot)
		LB.add_frustum(st, Vector3(0.0, band, 0.0), r_base * (0.825 - 0.18 * t), r_base * (0.815 - 0.18 * t), 7.0, SIDES, Color(0.20, 0.40, 0.52), GLASS, false)
		band += 11.0
	for i: int in range(4):
		var fin: float = float(i) * TAU / 4.0 + PI * 0.25
		OPS.add_box(st, Vector3(cos(fin) * r_base * 0.84, PODIUM_H * 0.21, sin(fin) * r_base * 0.84), Vector3(2.4, PODIUM_H * 0.42, 2.4), SHELL, STONE, 1.0, 0.2)
	LB.add_frustum(st, Vector3(0.0, PODIUM_H - 1.5, 0.0), r_base, r_base, 1.5, SIDES, WHITE, STONE, true)
	_ring(st, Vector3(0.0, PODIUM_H - 2.0, 0.0), r_base * 1.01, 0.6, CYAN)
	var y: float = PODIUM_H
	var built: int = levels.size()
	# Levels from the bottom up, in the order the player chose them. The crown is drawn after the loop.
	for kind: int in levels:
		_section(st, kind, y, r_base)
		y += SECTION_H
	# The core runs up through everything and a little beyond; a young tower is a slender needle with a disc.
	var core_top: float = y + (6.0 if built > 0 else 16.0)
	LB.add_frustum(st, Vector3(0.0, PODIUM_H, 0.0), r_base * 0.3, r_base * 0.26, core_top - PODIUM_H, 14, SHELL, WALL, true)
	for i: int in range(4):
		var a: float = float(i) * TAU / 4.0 + 0.4
		OPS.add_box(st, Vector3(cos(a) * r_base * 0.3, (PODIUM_H + core_top) * 0.5, sin(a) * r_base * 0.3), Vector3(0.3, core_top - PODIUM_H, 0.3), CYAN, SIGN, 1.0, 0.2)
	if built == 0:
		LB.add_frustum(st, Vector3(0.0, core_top - 2.0, 0.0), r_base * 0.62, r_base * 0.62, 1.2, SIDES, WHITE, STONE, true)
		_ring(st, Vector3(0.0, core_top - 2.3, 0.0), r_base * 0.64, 0.35, CYAN)
	_draw_crown(st, crown, y, r_base, core_top)


## Same crown geometry for the finished tower and its upgrade preview.
static func _draw_crown(st: SurfaceTool, crown: int, y: float, r_base: float, core_top: float) -> void:
	if crown == 1:
		# Crown: a lens of white and glass with a beacon needle.
		LB.add_frustum(st, Vector3(0.0, y, 0.0), r_base * 0.7, r_base * 0.3, 5.0, SIDES, WHITE, WALL, true)
		LB.add_frustum(st, Vector3(0.0, y + 5.0, 0.0), r_base * 0.3, 0.0, 9.0, 14, SHELL, WALL, true)
		_ring(st, Vector3(0.0, y + 2.0, 0.0), r_base * 0.62, 0.45, GOLD)
		OPS.add_box(st, Vector3(0.0, y + 20.0, 0.0), Vector3(0.3, 12.0, 0.3), GOLD, SIGN, 1.0, 0.2)
	elif crown == 2:
		# Needle spire: a long tapering point with rings on it.
		LB.add_frustum(st, Vector3(0.0, y, 0.0), r_base * 0.4, r_base * 0.12, 8.0, SIDES, WHITE, WALL, true)
		LB.add_frustum(st, Vector3(0.0, y + 8.0, 0.0), r_base * 0.12, 0.0, 34.0, 10, SHELL, WALL, true)
		_ring(st, Vector3(0.0, y + 8.0, 0.0), r_base * 0.24, 0.35, CYAN)
		_ring(st, Vector3(0.0, y + 18.0, 0.0), r_base * 0.16, 0.3, CYAN)
	elif crown == 3:
		# Glass dome garden: trees under a round glass roof.
		LB.add_frustum(st, Vector3(0.0, y, 0.0), r_base, r_base, 0.8, SIDES, GREEN, LAWN, true)
		for i: int in range(6):
			var a3: float = float(i) * TAU / 6.0
			OPS.add_mini_tree(st, Vector3(cos(a3) * r_base * 0.6, y + 0.8, sin(a3) * r_base * 0.6), 4.0, GREEN, 0.3)
		for i: int in range(5):
			var lo: float = float(i) / 5.0 * PI * 0.5
			var hi: float = float(i + 1) / 5.0 * PI * 0.5
			LB.add_frustum(st, Vector3(0.0, y + 0.8 + sin(lo) * 8.0, 0.0), cos(lo) * r_base * 0.92, cos(hi) * r_base * 0.92, (sin(hi) - sin(lo)) * 8.0, SIDES, Color(0.7, 0.9, 0.95), GLASS, i == 4)
	else:
		_ring(st, Vector3(0.0, core_top, 0.0), r_base * 0.34, 0.5, CYAN)
		OPS.add_box(st, Vector3(0.0, core_top + 4.0, 0.0), Vector3(0.25, 8.0, 0.25), CYAN, SIGN, 1.0, 0.2)


## Only the proposed section or crown, at its final height on the tower.
static func upgrade_mesh(id: String, size: Vector2i, ts: float, levels: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y: float = PODIUM_H + levels * SECTION_H
	var r: float = minf(size.x, size.y) * ts * 0.46
	if SECTIONS.has(id):
		_section(st, SECTIONS.find(id), y, r)
	elif CROWNS.has(id):
		_draw_crown(st, CROWNS.find(id) + 1, y, r, y + 6.0)
	return st.commit()


## kind: 0 homes, 1 market, 2 offices, 3 garden, 4 industry, 5 tourism, 6 services, 7 transport. Stand-ins until the
## models of V3-409 land.
static func _section(st: SurfaceTool, kind: int, y: float, r_base: float) -> void:
	var r: float = r_base * (0.92 if kind != 3 else 1.0)
	if kind >= 4:
		var body: Color = [Color(0.55, 0.58, 0.62), Color(0.85, 0.62, 0.45), Color(0.9, 0.92, 0.95), Color(0.35, 0.42, 0.5)][kind - 4]
		var glow: Color = [GOLD, MINT, CYAN, CYAN][kind - 4]
		var wide: float = [0.9, 0.82, 0.86, 1.05][kind - 4]
		var high: float = SECTION_H - 0.8 if kind != 7 else SECTION_H * 0.5
		LB.add_frustum(st, Vector3(0.0, y, 0.0), r * wide, r * wide, high, SIDES, body, WALL, false)
		LB.add_frustum(st, Vector3(0.0, y + 1.0, 0.0), r * wide * 1.01, r * wide * 1.01, high * 0.4, SIDES, TINT, GLASS, false)
		LB.add_frustum(st, Vector3(0.0, y + high, 0.0), r * (wide + 0.08), r * (wide + 0.08), 0.8, SIDES, WHITE, STONE, true)
		_ring(st, Vector3(0.0, y + 0.2, 0.0), r * (wide + 0.02), 0.3, glow)
		return
	match kind:
		0:
			# Homes: a white drum with a band of balconies, windows and a planted rim.
			LB.add_frustum(st, Vector3(0.0, y, 0.0), r * 0.86, r * 0.86, SECTION_H - 0.8, SIDES, WHITE, WALL, false)
			LB.add_frustum(st, Vector3(0.0, y + 0.8, 0.0), r * 0.88, r * 0.88, SECTION_H - 2.4, SIDES, Color(0.30, 0.48, 0.58), GLASS, false)
			LB.add_frustum(st, Vector3(0.0, y + SECTION_H - 0.9, 0.0), r, r, 0.9, SIDES, GREEN, LAWN, true)
			_ring(st, Vector3(0.0, y + 0.15, 0.0), r * 0.9, 0.3, MINT)
		1:
			# Market: glass drum under a wide disc awning with a glowing edge.
			LB.add_frustum(st, Vector3(0.0, y, 0.0), r * 0.9, r * 0.9, SECTION_H - 1.2, SIDES, TINT, GLASS, false)
			LB.add_frustum(st, Vector3(0.0, y + SECTION_H - 1.3, 0.0), r * 1.08, r * 1.08, 0.7, SIDES, WHITE, STONE, true)
			_ring(st, Vector3(0.0, y + SECTION_H - 1.0, 0.0), r * 1.1, 0.35, GOLD)
			_ring(st, Vector3(0.0, y + 2.6, 0.0), r * 0.92, 0.3, GOLD)
		2:
			# Offices: narrower drum of dark glass with white fins.
			LB.add_frustum(st, Vector3(0.0, y, 0.0), r * 0.78, r * 0.78, SECTION_H - 0.6, SIDES, Color(0.16, 0.34, 0.46), GLASS, false)
			for i: int in range(10):
				var a: float = float(i) * TAU / 10.0
				OPS.add_box(st, Vector3(cos(a) * r * 0.8, y + SECTION_H * 0.5, sin(a) * r * 0.8), Vector3(0.3, SECTION_H - 0.6, 0.3), WHITE, STONE, 1.0, 0.2)
			LB.add_frustum(st, Vector3(0.0, y + SECTION_H - 0.7, 0.0), r * 0.84, r * 0.84, 0.7, SIDES, WHITE, STONE, true)
			_ring(st, Vector3(0.0, y + 0.1, 0.0), r * 0.8, 0.28, CYAN)
		_:
			# Sky garden: a low glass dome over a wide planted disc with trees.
			LB.add_frustum(st, Vector3(0.0, y, 0.0), r, r, 1.4, SIDES, GREEN.darkened(0.2), LAWN, true)
			LB.add_frustum(st, Vector3(0.0, y + 1.4, 0.0), r * 0.9, r * 0.9, 0.2, SIDES, GREEN, LAWN, true)
			for i: int in range(7):
				var a: float = float(i) * TAU / 7.0
				OPS.add_mini_tree(st, Vector3(cos(a) * r * 0.62, y + 1.5, sin(a) * r * 0.62), 4.6, GREEN.lightened(0.05), 0.3)
			for i: int in range(5):
				var a2: float = float(i) / 5.0 * PI * 0.5
				LB.add_frustum(st, Vector3(0.0, y + 1.6 + sin(a2) * 5.2, 0.0), cos(a2) * r * 0.45, cos(float(i + 1) / 5.0 * PI * 0.5) * r * 0.45, 1.04, 16, Color(0.7, 0.9, 0.95), GLASS, i == 4)
			_ring(st, Vector3(0.0, y + 1.3, 0.0), r * 1.01, 0.28, MINT)


static func _fusion_plant(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.80, 0.84, 0.86), STONE)
	var c: Vector3 = Vector3(-w * 0.1, 0.0, -d * 0.08)
	var r: float = minf(w, d) * 0.3
	# Reactor hall: a white drum capped with a dome, with a ring of light round its waist.
	LB.add_frustum(st, c, r, r, 9.0, SIDES, WHITE, WALL, false)
	for i: int in range(6):
		var a0: float = float(i) / 6.0 * PI * 0.5
		var a1: float = float(i + 1) / 6.0 * PI * 0.5
		LB.add_frustum(st, c + Vector3(0.0, 9.0 + sin(a0) * r * 0.7, 0.0), cos(a0) * r, cos(a1) * r, (sin(a1) - sin(a0)) * r * 0.7, SIDES, SHELL, WALL, i == 5)
	_ring(st, c + Vector3(0.0, 5.0, 0.0), r * 1.02, 0.5, CYAN)
	_ring(st, c + Vector3(0.0, 2.0, 0.0), r * 1.02, 0.3, CYAN)
	# The ring itself: a loop of glowing blocks standing up around the dome, like a tokamak seen from outside.
	for i: int in range(16):
		var a: float = float(i) * TAU / 16.0
		OPS.add_box(st, c + Vector3(cos(a) * r * 1.38, 5.2, sin(a) * r * 1.38), Vector3(1.8, 3.2, 1.8), Color(0.62, 0.7, 0.76), TRIM, 1.0, 0.2)
		OPS.add_box(st, c + Vector3(cos(a) * r * 1.38, 7.0, sin(a) * r * 1.38), Vector3(1.0, 0.5, 1.0), CYAN, SIGN, 1.0, 0.2)
	# Turbine hall and coolant tanks beside it.
	OPS.add_box(st, Vector3(w * 0.3, 3.0, d * 0.14), Vector3(w * 0.3, 6.0, d * 0.5), SHELL, WALL, 1.0, 0.2)
	OPS.add_box(st, Vector3(w * 0.3, 6.1, d * 0.14), Vector3(w * 0.3 + 0.4, 0.3, d * 0.5 + 0.4), WHITE, STONE, 1.0, 0.2)
	OPS.add_box(st, Vector3(w * 0.3, 2.6, d * 0.14 + d * 0.25 + 0.05), Vector3(w * 0.24, 3.4, 0.1), TINT, GLASS, 1.0, 0.2)
	for sx: float in [-0.3, 0.0, 0.3]:
		LB.add_frustum(st, Vector3(w * 0.3 + sx * w * 0.2, 0.0, -d * 0.3), 1.8, 1.8, 6.0, 12, WHITE, WALL, true)
		LB.add_frustum(st, Vector3(w * 0.3 + sx * w * 0.2, 5.0, -d * 0.3), 1.85, 1.85, 0.3, 12, CYAN, SIGN, true)
	LB._transformers(st, Vector3(-w * 0.4, 0.1, d * 0.38))


static func _holo_plaza(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.82, 0.86, 0.88), STONE)
	var r: float = minf(w, d) * 0.4
	_ring(st, Vector3(0.0, 0.1, 0.0), r, 0.1, CYAN)
	_ring(st, Vector3(0.0, 0.1, 0.0), r * 0.62, 0.1, MINT)
	LB.add_frustum(st, Vector3(0.0, 0.1, 0.0), r * 0.18, r * 0.12, 4.2, 12, WHITE, WALL, true)
	# A floating sculpture: three rings of light, one above the other, turning slightly.
	for i: int in range(3):
		var rr: float = r * (0.5 - 0.1 * float(i))
		LB.add_frustum(st, Vector3(sin(float(i)) * 0.4, 4.6 + float(i) * 1.5, 0.0), rr, rr, 0.35, 16, [CYAN, MINT, GOLD][i] as Color, SIGN, true)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			OPS.add_box(st, Vector3(sx * w * 0.38, 0.45, sz * d * 0.38), Vector3(2.0, 0.7, 2.0), Color(0.62, 0.66, 0.68), STONE, 1.0, 0.2)
			OPS.add_mini_tree(st, Vector3(sx * w * 0.38, 0.8, sz * d * 0.38), 3.6, GREEN, 0.3)


## Three wide dishes that comb water out of the air, over a round reservoir.
static func _sky_well(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.80, 0.84, 0.86), STONE)
	var r: float = minf(w, d) * 0.44
	LB.add_frustum(st, Vector3(0.0, 0.1, 0.0), r, r, 0.8, SIDES, WHITE, STONE, false)
	LB.add_frustum(st, Vector3(0.0, 0.1, 0.0), r * 0.92, r * 0.92, 0.55, SIDES, Color(0.16, 0.44, 0.62), GLASS, true)
	LB.add_frustum(st, Vector3(0.0, 0.1, 0.0), r * 0.2, r * 0.1, 30.0, 12, WHITE, WALL, true)
	for i: int in range(3):
		var y: float = 10.0 + float(i) * 8.0
		var rr: float = r * (0.85 - 0.18 * float(i))
		LB.add_frustum(st, Vector3(0.0, y - 2.4, 0.0), rr * 0.18, rr, 2.4, SIDES, SHELL, WALL, false)
		LB.add_frustum(st, Vector3(0.0, y, 0.0), rr, rr, 0.35, SIDES, TINT, GLASS, true)
		_ring(st, Vector3(0.0, y + 0.3, 0.0), rr * 1.02, 0.35, CYAN)
	OPS.add_box(st, Vector3(0.0, 33.0, 0.0), Vector3(0.25, 6.0, 0.25), CYAN, SIGN, 1.0, 0.2)


## A sorting tower: a drum with planted floors and a chute hall for the lorries.
static func _zero_waste(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.78, 0.81, 0.82), STONE)
	var c: Vector3 = Vector3(-w * 0.12, 0.1, -d * 0.1)
	var r: float = minf(w, d) * 0.28
	for i: int in range(5):
		var y: float = float(i) * 5.0
		var rr: float = r * (1.0 - 0.07 * float(i))
		LB.add_frustum(st, c + Vector3(0.0, y, 0.0), rr, rr * 0.93, 4.2, SIDES, WHITE, WALL, false)
		LB.add_frustum(st, c + Vector3(0.0, y + 4.2, 0.0), rr * 1.1, rr * 1.1, 0.8, SIDES, GREEN, LAWN, true)
	_ring(st, c + Vector3(0.0, 26.0, 0.0), r * 0.55, 0.7, MINT)
	LB.add_frustum(st, c + Vector3(0.0, 25.0, 0.0), r * 0.4, r * 0.3, 3.0, 12, SHELL, WALL, true)
	# The hall the lorries drive into.
	OPS.add_box(st, Vector3(w * 0.16, 2.6, d * 0.26), Vector3(w * 0.6, 5.0, d * 0.32), SHELL, WALL, 1.0, 0.2)
	OPS.add_box(st, Vector3(w * 0.16, 5.3, d * 0.26), Vector3(w * 0.6 + 0.4, 0.4, d * 0.32 + 0.4), GREEN, LAWN, 1.0, 0.2)
	for i: int in range(3):
		OPS.add_box(st, Vector3(w * 0.16 + float(i - 1) * w * 0.18, 1.6, d * 0.42 + 0.05), Vector3(w * 0.12, 3.0, 0.1), TINT, GLASS, 1.0, 0.2)


## A white ward tower with a red cross on two faces, two low wings and a landing pad on top.
static func _med_spire(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.82, 0.86, 0.88), STONE)
	var side: float = minf(w, d) * 0.34
	for sx: float in [-1.0, 1.0]:
		OPS.add_box(st, Vector3(sx * w * 0.3, 3.1, d * 0.08), Vector3(w * 0.28, 6.0, d * 0.42), WHITE, WALL, 1.0, 0.2)
		OPS.add_box(st, Vector3(sx * w * 0.3, 6.3, d * 0.08), Vector3(w * 0.28, 0.4, d * 0.42), GREEN, LAWN, 1.0, 0.2)
	for i: int in range(6):
		var y: float = 0.1 + float(i) * 5.0
		OPS.add_box(st, Vector3(0.0, y + 2.1, -d * 0.06), Vector3(side, 4.2, side), WHITE, WALL, 1.0, 0.2)
		OPS.add_box(st, Vector3(0.0, y + 4.6, -d * 0.06), Vector3(side * 0.86, 0.8, side * 0.86), TINT, GLASS, 1.0, 0.2)
	var red: Color = Color(0.95, 0.16, 0.14)
	var front: float = -d * 0.06 + side * 0.5 + 0.1
	OPS.add_box(st, Vector3(0.0, 24.0, front), Vector3(1.6, 5.0, 0.2), red, SIGN, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 24.0, front), Vector3(5.0, 1.6, 0.2), red, SIGN, 1.0, 0.2)
	LB.add_frustum(st, Vector3(0.0, 30.1, -d * 0.06), side * 0.62, side * 0.62, 0.8, SIDES, SHELL, STONE, true)
	_ring(st, Vector3(0.0, 30.9, -d * 0.06), side * 0.5, 0.15, CYAN)
	OPS.add_box(st, Vector3(0.0, 31.15, -d * 0.06), Vector3(side * 0.5, 0.1, side * 0.14), red, SIGN, 1.0, 0.2)
	OPS.add_box(st, Vector3(0.0, 31.15, -d * 0.06), Vector3(side * 0.14, 0.1, side * 0.5), red, SIGN, 1.0, 0.2)


## Glass drums stacked a little off centre, like a pile of books, round a green court.
static func _learning_spire(st: SurfaceTool, w: float, d: float) -> void:
	LB._slab(st, w, d, Color(0.84, 0.82, 0.76), STONE)
	var r: float = minf(w, d) * 0.32
	LB.add_frustum(st, Vector3(0.0, 0.1, 0.0), r * 1.35, r * 1.35, 0.25, SIDES, GREEN, LAWN, true)
	var y: float = 0.35
	for i: int in range(6):
		var shift: Vector3 = Vector3(sin(float(i) * 1.9), 0.0, cos(float(i) * 1.9)) * r * 0.14
		var rr: float = r * (1.0 - 0.1 * float(i))
		LB.add_frustum(st, shift + Vector3(0.0, y, 0.0), rr, rr, 4.2, SIDES, TINT, GLASS, false)
		LB.add_frustum(st, shift + Vector3(0.0, y + 4.2, 0.0), rr * 1.14, rr * 1.14, 0.6, SIDES, WHITE, STONE, true)
		_ring(st, shift + Vector3(0.0, y + 4.0, 0.0), rr * 1.12, 0.2, GOLD)
		y += 4.8
	LB.add_frustum(st, Vector3(0.0, y, 0.0), r * 0.18, 0.0, 9.0, 12, GOLD, SIGN, true)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			OPS.add_mini_tree(st, Vector3(sx * w * 0.38, 0.3, sz * d * 0.38), 4.0, GREEN, 0.3)
