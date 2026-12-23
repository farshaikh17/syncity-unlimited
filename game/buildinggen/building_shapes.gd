class_name BuildingShapes
extends RefCounted
## Outlines, balconies and roof details for flats, offices and halls. +Z is the street front, units are meters.
## A building is a list of blocks. The near model dresses each block; the two far models draw the bare blocks, so the outline
## never changes when the camera moves away.

const O := preload("res://game/buildinggen/building_mesh_ops.gd")
const STONE_TRIM: Color = Color(0.76, 0.73, 0.67)
const RAILS: Array[Color] = [Color(0.24, 0.25, 0.27), Color(0.80, 0.79, 0.75), Color(0.47, 0.36, 0.26), Color(0.45, 0.55, 0.60)]


class Block:
	var at: Vector3
	var size: Vector3

	func _init(x: float, y: float, z: float, w: float, h: float, d: float) -> void:
		at = Vector3(x, y, z)
		size = Vector3(w, h, d)

	func top() -> Vector3:
		return at + Vector3(0.0, size.y, 0.0)


## What the walls of one building are made of.
class Finish:
	var wall: Color
	var mat: float
	var roof: Color
	var trim: Color = STONE_TRIM
	var use: float
	var seed_f: float


static func finish(wall: Color, mat: float, roof: Color, use: float, seed_f: float, trim: Color = STONE_TRIM) -> Finish:
	var s: Finish = Finish.new()
	s.wall = wall
	s.mat = mat
	s.roof = roof
	s.use = use
	s.seed_f = seed_f
	s.trim = trim
	return s


## The bare blocks in the two cheap models.
static func far_blocks(meshes: Array[SurfaceTool], blocks: Array[Block], s: Finish) -> void:
	for i: int in [1, 2]:
		for b: Block in blocks:
			O.add_box(meshes[i], b.at + Vector3(0.0, b.size.y * 0.5, 0.0), b.size, s.wall, s.mat, s.use, s.seed_f, O.MAT_ROOF)


static func wall_block(st: SurfaceTool, b: Block, s: Finish, parapet: float = 0.9) -> void:
	O.add_box(st, b.at + Vector3(0.0, b.size.y * 0.5, 0.0), b.size, s.wall, s.mat, s.use, s.seed_f, O.MAT_ROOF)
	O.add_parapet_roof(st, b.top(), b.size.x, b.size.z, s.roof, s.trim, parapet, s.use, s.seed_f)


## A ledge all round, just under the roof or between a base and the floors above.
static func ledge(st: SurfaceTool, b: Block, y: float, out: float, thick: float, col: Color, seed_f: float) -> void:
	O.add_box(st, Vector3(b.at.x, y, b.at.z), Vector3(b.size.x + out * 2.0, thick, b.size.z + out * 2.0), col, O.MAT_STONE, 1.0, seed_f)


## Flats of three to sixteen floors in four outlines.
static func flats(meshes: Array[SurfaceTool], hw: float, hd: float, floors: int, shape: int, s: Finish, rng: RandomNumberGenerator) -> void:
	var st: SurfaceTool = meshes[0]
	var ground: float = 4.5 if floors > 4 else 3.0
	var h: float = ground + float(floors - 1) * 3.0
	var blocks: Array[Block] = []
	var front: Block
	match shape:
		1 when hw >= 11.0 and hd >= 11.0:
			# Two wings round a front court.
			var wing_w: float = hw * 0.34
			var bar_d: float = hd * 0.56
			front = Block.new(0.0, 0.0, -hd * 0.5 + bar_d * 0.5, hw, h, bar_d)
			blocks.append(front)
			for side: float in [-1.0, 1.0]:
				blocks.append(Block.new(side * (hw - wing_w) * 0.5, 0.0, hd * 0.5 - (hd - bar_d) * 0.5, wing_w, h - (3.0 if floors > 3 else 0.0), hd - bar_d))
		2 when floors >= 4:
			# The top floors step back and leave a terrace.
			var up: float = 3.0 if floors < 8 else 6.0
			front = Block.new(0.0, 0.0, 0.0, hw, h - up, hd)
			blocks.append(front)
			blocks.append(Block.new(0.0, h - up, -hd * 0.08, hw * 0.74, up, hd * 0.68))
		3 when hw >= 8.0:
			# A taller stair tower on one corner.
			front = Block.new(0.0, 0.0, 0.0, hw, h, hd)
			blocks.append(front)
			var side: float = 1.0 if s.seed_f < 0.5 else -1.0
			blocks.append(Block.new(side * (hw * 0.5 - 2.2), 0.0, hd * 0.5 - 1.6, 4.6, h + 3.6, 4.4))
		_:
			front = Block.new(0.0, 0.0, 0.0, hw, h, hd)
			blocks.append(front)
	far_blocks(meshes, blocks, s)
	for b: Block in blocks:
		wall_block(st, b, s)
		ledge(st, b, b.at.y + b.size.y - 0.15, 0.22, 0.34, s.trim, s.seed_f)
	if shape == 2 and floors >= 4:
		_terrace(st, front, s)
	if floors > 4 and shape != 1:
		ledge(st, front, ground, 0.16, 0.30, s.trim, s.seed_f)
	if shape != 1:
		_balcony_columns(st, front, ground, 3.0, RAILS[rng.randi_range(0, 3)], rng.randi_range(0, 2), s)
	O.add_box(st, Vector3(0.0, 2.55, front.at.z + front.size.z * 0.5 + 0.7), Vector3(2.6, 0.18, 1.5), s.trim, O.MAT_TRIM, 1.0, s.seed_f)
	roof_things(st, blocks[blocks.size() - 1] if shape == 2 and floors >= 4 else front, floors, s, rng)


static func _terrace(st: SurfaceTool, b: Block, s: Finish) -> void:
	for side: float in [-1.0, 1.0]:
		O.add_box(st, b.top() + Vector3(side * b.size.x * 0.44, 0.55, b.size.z * 0.05), Vector3(0.8, 0.9, b.size.z * 0.6), Color(0.27, 0.42, 0.17), O.MAT_LAWN, 1.0, s.seed_f)
	O.add_box(st, b.top() + Vector3(0.0, 0.5, b.size.z * 0.44), Vector3(b.size.x * 0.5, 0.8, 0.8), Color(0.27, 0.42, 0.17), O.MAT_LAWN, 1.0, s.seed_f)


## Balconies stand in front of whole windows. plan 0 = the two outer columns, 1 = every second one, 2 = one wide middle strip.
static func _balcony_columns(st: SurfaceTool, b: Block, first_y: float, floor_h: float, rail: Color, plan: int, s: Finish) -> void:
	var cells: int = maxi(1, roundi(b.size.x / O.WINDOW_STEP_HOME))
	var step: float = b.size.x / float(cells)
	var levels: int = int((b.size.y - first_y + 0.1) / floor_h)
	var z: float = b.at.z + b.size.z * 0.5
	for c: int in range(cells):
		var here: bool = (c == 0 or c == cells - 1) if plan == 0 else c % 2 == 1
		if plan == 2:
			here = c == cells / 2
		if not here:
			continue
		var wide: float = step * (1.7 if plan == 2 and cells > 2 else 0.80)
		var x: float = b.at.x - b.size.x * 0.5 + (float(c) + 0.5) * step
		if plan == 2 and cells % 2 == 0:
			x -= step * 0.5
		for f: int in range(levels):
			balcony(st, Vector3(x, b.at.y + first_y + float(f) * floor_h, z), wide, 1.25, rail, s.seed_f)


## Solid cantilever with wall overlap, slim double-faced guards and a door.
## All detail remains in the existing full-detail surface; mid/far meshes stay bare.
static func balcony(st: SurfaceTool, at: Vector3, wide: float, deep: float, rail: Color, seed_f: float) -> void:
	var overlap: float = 0.08
	var x0: float = at.x - wide * 0.5
	var x1: float = at.x + wide * 0.5
	var y0: float = at.y + 0.075
	var y1: float = at.y + 1.05
	var z1: float = at.z + deep
	# The old one-sided floor disappeared from below; the 15 cm structural slab
	# now has a visible soffit, and its back edge passes into the masonry.
	O.add_box(st, at + Vector3(0.0, 0.0, (deep - overlap) * 0.5), Vector3(wide, 0.15, deep + overlap), Color(0.58, 0.55, 0.50), O.MAT_STONE, 1.0, seed_f, O.MAT_STONE, true)
	var guard_col: Color = Color(rail.lerp(Color(0.34, 0.40, 0.42), 0.60), O.MAT_TRIM)
	_guard(st, Vector3(x0, y0, z1 - 0.025), Vector3(x1, y0, z1 - 0.025), y1, Vector3.BACK, guard_col, seed_f)
	_guard(st, Vector3(x1 - 0.025, y0, z1), Vector3(x1 - 0.025, y0, at.z - overlap), y1, Vector3.RIGHT, guard_col, seed_f, false)
	_guard(st, Vector3(x0 + 0.025, y0, at.z - overlap), Vector3(x0 + 0.025, y0, z1), y1, Vector3.LEFT, guard_col, seed_f, false)
	# A glazed door sits against the masonry, not on the outer guard.
	var door_w: float = minf(1.0, wide * 0.70)
	var door_x0: float = at.x - door_w * 0.5
	var door_x1: float = at.x + door_w * 0.5
	var door_z: float = at.z + 0.012
	var door_y: float = y0 + 2.10
	O._quad(st, Vector3(door_x0, y0, door_z), Vector3(door_x0, door_y, door_z), Vector3(door_x1, door_y, door_z), Vector3(door_x1, y0, door_z), Vector2.ZERO, Vector2(0.0, 2.1), Vector2(door_w, 2.1), Vector2(door_w, 0.0), Color(0.17, 0.23, 0.27, O.MAT_TRIM), Vector2(1.0, seed_f), Vector3.BACK)


## A thin guard panel is visible from both sides. Its small metal
## handrail has a separate top face, without a new draw call or thick toy box.
static func _guard(st: SurfaceTool, a: Vector3, b: Vector3, top_y: float, normal: Vector3, col: Color, seed_f: float, front: bool = true) -> void:
	var c: Vector3 = Vector3(b.x, top_y, b.z)
	var d: Vector3 = Vector3(a.x, top_y, a.z)
	var w: float = a.distance_to(b)
	var h: float = top_y - a.y
	var uv2: Vector2 = Vector2(1.0, seed_f)
	O._quad(st, a, d, c, b, Vector2.ZERO, Vector2(0.0, h), Vector2(w, h), Vector2(w, 0.0), col, uv2, normal)
	O._quad(st, b, c, d, a, Vector2.ZERO, Vector2(0.0, h), Vector2(w, h), Vector2(w, 0.0), col.darkened(0.08), uv2, -normal)
	if not front:
		return
	var cap_normal: Vector3 = normal * 0.025
	O._quad(st, d - cap_normal, c - cap_normal, c + cap_normal, d + cap_normal, Vector2.ZERO, Vector2(w, 0.0), Vector2(w, 0.05), Vector2(0.0, 0.05), Color(0.26, 0.28, 0.29, O.MAT_TRIM), uv2, Vector3.UP)


## Stair house, then whatever this building keeps on its roof: water tower, solar panels, garden, skylights or cooling units.
static func roof_things(st: SurfaceTool, b: Block, floors: int, s: Finish, rng: RandomNumberGenerator) -> void:
	var t: Vector3 = b.top() + Vector3(0.0, 0.2, 0.0)
	var w: float = b.size.x
	var d: float = b.size.z
	if w < 5.0 or d < 5.0:
		return
	O.add_box(st, t + Vector3(-w * 0.24, 1.15, -d * 0.22), Vector3(minf(3.4, w * 0.3), 2.3, minf(3.0, d * 0.3)), Color(0.60, 0.57, 0.52), O.MAT_STONE, 1.0, s.seed_f, O.MAT_ROOF)
	match rng.randi_range(0, 4):
		0:
			if floors >= 5:
				O.add_water_tower(st, t + Vector3(w * 0.24, 0.0, -d * 0.20), 1.0, s.seed_f)
			else:
				O.add_hvac_unit(st, t + Vector3(w * 0.20, 0.0, d * 0.15), s.seed_f, 1.0)
		1:
			var rows: int = clampi(int(d * 0.5 / 2.4), 1, 4)
			for r: int in range(rows):
				O.add_box(st, t + Vector3(w * 0.17, 0.42, d * 0.30 - float(r) * 2.4), Vector3(w * 0.44, 0.12, 1.5), Color(0.10, 0.15, 0.27), O.MAT_TRIM, 1.0, s.seed_f)
		2:
			O.add_flat_slab(st, t + Vector3(w * 0.14, 0.08, d * 0.10), w * 0.50, d * 0.52, Color(0.30, 0.42, 0.18), O.MAT_LAWN, 1.0, s.seed_f)
			O.add_gem(st, t + Vector3(w * 0.24, 1.2, d * 0.22), 1.1, 1.3, Color(0.27, 0.42, 0.17), O.MAT_LAWN, s.seed_f)
			O.add_box(st, t + Vector3(w * 0.05, 0.45, 0.0), Vector3(1.8, 0.5, 0.7), Color(0.46, 0.34, 0.24), O.MAT_TRIM, 1.0, s.seed_f)
		3:
			for i: int in range(clampi(int(w / 5.0), 1, 4)):
				O.add_box(st, t + Vector3(w * 0.32 - float(i) * 3.4, 0.30, d * 0.18), Vector3(1.7, 0.6, 2.4), Color(0.48, 0.60, 0.68), O.MAT_TRIM, 1.0, s.seed_f)
		_:
			for i: int in range(clampi(int(w / 6.0), 1, 3)):
				O.add_hvac_unit(st, t + Vector3(w * 0.28 - float(i) * 3.2, 0.0, d * 0.16), s.seed_f, 1.0)


## Stone and brick offices: stepped tower, slab with a crown, or a base with two shoulders.
static func stone_office(meshes: Array[SurfaceTool], hw: float, hd: float, floors: int, shape: int, s: Finish, rng: RandomNumberGenerator) -> void:
	var st: SurfaceTool = meshes[0]
	var fh: float = 3.6
	var h: float = float(floors) * fh
	var low: float = roundf(float(floors) * 0.35) * fh
	var mid: float = roundf(float(floors) * 0.75) * fh
	var blocks: Array[Block] = []
	match shape:
		1:
			blocks.append(Block.new(0.0, 0.0, 0.0, hw, fh * 2.0, hd))
			blocks.append(Block.new(0.0, fh * 2.0, -hd * 0.06, hw * 0.90, h - fh * 2.0, hd * 0.62))
		2:
			blocks.append(Block.new(0.0, 0.0, 0.0, hw * 0.52, h, hd * 0.90))
			for side: float in [-1.0, 1.0]:
				blocks.append(Block.new(side * hw * 0.37, 0.0, 0.0, hw * 0.26, mid if side > 0.0 else low + fh, hd * 0.80))
		_:
			blocks.append(Block.new(0.0, 0.0, 0.0, hw, low, hd))
			blocks.append(Block.new(0.0, low, 0.0, hw * 0.80, mid - low, hd * 0.80))
			blocks.append(Block.new(0.0, mid, 0.0, hw * 0.58, h - mid, hd * 0.58))
	far_blocks(meshes, blocks, s)
	for b: Block in blocks:
		wall_block(st, b, s, 1.0)
		ledge(st, b, b.at.y + b.size.y - 0.1, 0.28, 0.5, s.trim, s.seed_f)
		# Piers run up the corners.
		for sx: float in [-0.5, 0.5]:
			for sz: float in [-0.5, 0.5]:
				O.add_box(st, b.at + Vector3(sx * b.size.x, b.size.y * 0.5 + 0.5, sz * b.size.z), Vector3(0.9, b.size.y + 1.0, 0.9), s.trim, O.MAT_STONE, 1.0, s.seed_f)
	var top: Block = blocks[0] if shape == 2 else blocks[blocks.size() - 1]
	if shape == 1:
		roof_things(st, top, floors, s, rng)
		return
	var tip: Vector3 = top.top()
	if s.seed_f < 0.5:
		O.add_box(st, tip + Vector3(0.0, 1.4, 0.0), Vector3(top.size.x * 0.55, 2.8, top.size.z * 0.55), s.trim, O.MAT_STONE, 1.0, s.seed_f, O.MAT_ROOF)
		O.add_box(st, tip + Vector3(0.0, 6.2, 0.0), Vector3(0.36, 7.0, 0.36), Color(0.56, 0.57, 0.59), O.MAT_TRIM, 1.0, s.seed_f)
	else:
		O.add_hip_roof(st, tip + Vector3(0.0, 0.9, 0.0), top.size.x * 0.86, top.size.z * 0.86, top.size.x * 0.42, Color(0.30, 0.46, 0.41), 1.0, s.seed_f, 0.0)


## Glass offices: tower on a base, two slabs of different height, three steps, or an eight-sided tower.
static func glass_office(meshes: Array[SurfaceTool], hw: float, hd: float, floors: int, shape: int, glass: Finish, stone: Color, rng: RandomNumberGenerator) -> void:
	var st: SurfaceTool = meshes[0]
	var fh: float = 3.6
	var h: float = float(floors) * fh
	var pod: float = fh * (2.0 if floors > 7 else 1.0)
	var base: Block = Block.new(0.0, 0.0, 0.0, hw, pod, hd)
	var base_skin: Finish = finish(stone, O.MAT_STONE, glass.roof, 0.85, glass.seed_f, stone.lightened(0.1))
	far_blocks(meshes, [base] as Array[Block], base_skin)
	wall_block(st, base, base_skin, 0.7)
	if shape == 3:
		var r: float = minf(hw, hd) * 0.44
		for m: SurfaceTool in meshes:
			O.add_oct_prism(m, Vector3(0.0, pod, 0.0), r, h - pod, 8, glass.wall, O.MAT_GLASS, 0.85, glass.seed_f, O.MAT_ROOF)
		for y: float in [pod, h]:
			O.add_oct_prism(st, Vector3(0.0, y - 0.1, 0.0), r + 0.25, 0.7, 8, glass.trim, O.MAT_TRIM, 1.0, glass.seed_f, O.MAT_ROOF)
		O.add_box(st, Vector3(0.0, h + 2.0, 0.0), Vector3(r * 0.9, 3.0, r * 0.9), glass.trim, O.MAT_TRIM, 1.0, glass.seed_f, O.MAT_ROOF)
		O.add_box(st, Vector3(0.0, h + 6.5, 0.0), Vector3(0.24, 6.0, 0.24), Color(0.66, 0.67, 0.69), O.MAT_TRIM, 1.0, glass.seed_f)
		return
	var blocks: Array[Block] = []
	match shape:
		1:
			blocks.append(Block.new(-hw * 0.17, pod, -hd * 0.08, hw * 0.44, h - pod, hd * 0.68))
			blocks.append(Block.new(hw * 0.21, pod, hd * 0.06, hw * 0.36, roundf((h - pod) * 0.72 / fh) * fh, hd * 0.62))
		2:
			var a: float = roundf((h - pod) * 0.45 / fh) * fh
			var b: float = roundf((h - pod) * 0.30 / fh) * fh
			blocks.append(Block.new(0.0, pod, 0.0, hw * 0.84, a, hd * 0.84))
			blocks.append(Block.new(-hw * 0.09, pod + a, -hd * 0.06, hw * 0.66, b, hd * 0.70))
			blocks.append(Block.new(-hw * 0.18, pod + a + b, -hd * 0.12, hw * 0.46, h - pod - a - b, hd * 0.52))
		_:
			blocks.append(Block.new(0.0, pod, 0.0, hw * 0.78, h - pod, hd * 0.78))
	far_blocks(meshes, blocks, glass)
	for b: Block in blocks:
		wall_block(st, b, glass, 1.15)
	var top: Block = blocks[0] if shape == 1 else blocks[blocks.size() - 1]
	O.add_box(st, top.top() + Vector3(0.0, 1.7, 0.0), Vector3(top.size.x * 0.50, 3.0, top.size.z * 0.46), glass.trim, O.MAT_TRIM, 1.0, glass.seed_f, O.MAT_ROOF)
	if shape == 0:
		# Thin upright fins catch the light on the plain tower.
		var fins: int = clampi(int(top.size.x / 4.4), 2, 6)
		for i: int in range(fins + 1):
			var x: float = lerpf(-0.5, 0.5, float(i) / float(fins)) * top.size.x
			for side: float in [-0.5, 0.5]:
				O.add_box(st, top.at + Vector3(x, top.size.y * 0.5 + 0.5, side * (top.size.z + 0.4)), Vector3(0.28, top.size.y + 1.0, 0.5), glass.trim.lightened(0.25), O.MAT_TRIM, 1.0, glass.seed_f)
	else:
		O.add_hvac_unit(st, blocks[blocks.size() - 1 if shape == 1 else 0].top() + Vector3(hw * 0.10, 0.2, hd * 0.12), glass.seed_f, 1.0)
	if rng.randf() < 0.5:
		O.add_box(st, top.top() + Vector3(top.size.x * 0.15, 6.0, 0.0), Vector3(0.22, 5.6, 0.22), Color(0.66, 0.67, 0.69), O.MAT_TRIM, 1.0, glass.seed_f)
