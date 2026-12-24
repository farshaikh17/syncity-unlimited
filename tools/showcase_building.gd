class_name ShowcaseBuilding
extends RefCounted
## One ten-storey apartment specimen in the fixed street. Uses the existing
## full, mid and shadow instances, so it adds no material surface or draw call.

const PLOT: Vector2i = Vector2i(6, 3)
const HEIGHT: float = 32.1
const WIDTH: float = 19.2
const DEPTH: float = 17.0
const WALL: Color = Color("#aaa195")
const BASE: Color = Color("#79756e")
const FRAME: Color = Color("#484743")
const CAP: Color = Color("#9a958c")
const GLAZING: Color = Color("#576168")


static func apply(view: BuildingView, tile_size: float) -> int:
	var center: Vector2 = (Vector2(ShowcaseBlock.ORIGIN + PLOT) + Vector2(1.5, 1.5)) * tile_size
	var changed: int = 0
	for child: Node in view.get_children():
		var batch: MultiMeshInstance3D = child as MultiMeshInstance3D
		if batch == null or batch.multimesh.instance_count != 1:
			continue
		var position: Vector3 = batch.multimesh.get_instance_transform(0).origin
		if not Vector2(position.x, position.z).is_equal_approx(center):
			continue
		batch.multimesh.mesh = build(str(batch.name).begins_with("Bld_"))
		changed += 1
	return changed


static func build(close: bool) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if close:
		for side: int in range(4):
			var turn: Basis = Basis(Vector3.UP, float(side) * PI * 0.5)
			var facade_width: float = WIDTH if side % 2 == 0 else DEPTH
			var face: float = (DEPTH if side % 2 == 0 else WIDTH) * 0.5
			_facade(st, turn, facade_width, face, side == 0)
	else:
		_box(st, Vector3(0, HEIGHT * 0.5, 0), Vector3(WIDTH, HEIGHT, DEPTH), WALL)
	# A capped parapet conceals the flat membrane at street level. Above it,
	# a set-back stair head and two low ventilation units break the roofline.
	BuildingMeshOps.add_parapet_roof(st, Vector3(0, HEIGHT - 0.08, 0), WIDTH, DEPTH,
		Color("#53534f"), CAP, 0.84, 1.0, 0.0)
	if close:
		_box(st, Vector3(-3.0, HEIGHT + 1.20, -2.7), Vector3(3.7, 2.4, 3.4), BASE)
		_box(st, Vector3(-3.0, HEIGHT + 2.44, -2.7), Vector3(3.9, 0.15, 3.6), FRAME)
		for x: float in [1.5, 4.2]:
			_box(st, Vector3(x, HEIGHT + 0.36, -2.3), Vector3(1.45, 0.72, 1.05), CAP)
		for y: float in [4.20, 31.78]:
			_box(st, Vector3(0, y, 0), Vector3(WIDTH + 0.18, 0.16, DEPTH + 0.18), CAP)
	return st.commit()


static func _facade(st: SurfaceTool, turn: Basis, width: float, face: float, front: bool) -> void:
	var bays: int = 5 if front or width > 18.0 else 4
	var step: float = width / float(bays)
	for floor_index: int in range(10):
		var base_y: float = 0.0 if floor_index == 0 else 4.2 + float(floor_index - 1) * 3.1
		var top_y: float = 4.2 if floor_index == 0 else base_y + 3.1
		for bay: int in range(bays):
			var left: float = -width * 0.5 + float(bay) * step
			var right: float = left + step
			var half_opening: float = 1.28 if floor_index == 0 else 0.83
			var center: float = (left + right) * 0.5
			var entry: bool = front and floor_index == 0 and bay == bays / 2
			var sill: float = base_y + (0.10 if entry else (0.60 if floor_index == 0 else 0.83))
			var head: float = top_y - (0.70 if floor_index == 0 else 0.62)
			var opening_left: float = center - half_opening
			var opening_right: float = center + half_opening
			var wall: Color = BASE if floor_index == 0 else WALL
			_rect(st, turn, left, right, base_y, sill, face, wall)
			_rect(st, turn, left, right, head, top_y, face, wall)
			_rect(st, turn, left, opening_left, sill, head, face, wall)
			_rect(st, turn, opening_right, right, sill, head, face, wall)
			_window(st, turn, opening_left, opening_right, sill, head, face, entry)


static func _window(st: SurfaceTool, turn: Basis, l: float, r: float, s: float, h: float, face: float, entry: bool) -> void:
	var inset: float = face - 0.20
	var reveal: Color = CAP.darkened(0.12)
	_quad(st, turn, Vector3(l,s,face), Vector3(l,h,face), Vector3(l,h,inset), Vector3(l,s,inset), reveal)
	_quad(st, turn, Vector3(r,s,inset), Vector3(r,h,inset), Vector3(r,h,face), Vector3(r,s,face), reveal)
	_quad(st, turn, Vector3(l,s,inset), Vector3(r,s,inset), Vector3(r,s,face), Vector3(l,s,face), CAP)
	_quad(st, turn, Vector3(l,h,face), Vector3(r,h,face), Vector3(r,h,inset), Vector3(l,h,inset), reveal)
	_rect(st, turn, l, r, s, h, inset, FRAME)
	_rect(st, turn, l + 0.075, r - 0.075, s + 0.075, h - 0.075, inset + 0.01, GLAZING)
	var mid: float = (l + r) * 0.5
	_rect(st, turn, mid - 0.035, mid + 0.035, s, h, inset + 0.025, FRAME)
	if not entry:
		var sill: float = s - 0.025
		_rect(st, turn, l - 0.08, r + 0.08, sill - 0.08, sill, face + 0.07, CAP)
		_quad(st, turn, Vector3(l-0.08,sill,face), Vector3(r+0.08,sill,face),
			Vector3(r+0.08,sill,face+0.07), Vector3(l-0.08,sill,face+0.07), CAP)


static func _rect(st: SurfaceTool, turn: Basis, l: float, r: float, s: float, h: float, z: float, color: Color) -> void:
	_quad(st, turn, Vector3(l,s,z), Vector3(l,h,z), Vector3(r,h,z), Vector3(r,s,z), color)


static func _quad(st: SurfaceTool, turn: Basis, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var normal: Vector3 = turn * (c - a).cross(b - a).normalized()
	for point: Vector3 in [a, b, c, a, c, d]:
		st.set_color(Color(color, BuildingMeshOps.MAT_WALL))
		st.set_uv(Vector2(point.x, point.y))
		st.set_uv2(Vector2(1.0, 0.0))
		st.set_normal(normal)
		st.add_vertex(turn * point)


static func _box(st: SurfaceTool, center: Vector3, extent: Vector3, color: Color) -> void:
	BuildingMeshOps.add_box(st, center, extent, color, BuildingMeshOps.MAT_WALL, 1.0, 0.0)
