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
const SOIL: Color = Color("#6b5f4b")
const MAP_SIZE: int = 512


static func apply(view: BuildingView, tile_size: float, textured: bool) -> int:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load("res://tools/showcase_apartment.gdshader") as Shader
	if textured and not _set_surface_maps(material):
		return 0
	var center: Vector2 = (Vector2(ShowcaseBlock.ORIGIN + PLOT) + Vector2(1.5, 1.5)) * tile_size
	var changed: int = 0
	var detailed_mesh: ArrayMesh = build(true)
	var middle_mesh: ArrayMesh = build(false)
	for child: Node in view.get_children():
		var batch: MultiMeshInstance3D = child as MultiMeshInstance3D
		if batch == null or batch.multimesh.instance_count != 1:
			continue
		var position: Vector3 = batch.multimesh.get_instance_transform(0).origin
		if not Vector2(position.x, position.z).is_equal_approx(center):
			continue
		var casts_shadow: bool = batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		batch.multimesh.mesh = detailed_mesh if casts_shadow or str(batch.name).begins_with("Bld_") else middle_mesh
		if not casts_shadow:
			batch.material_override = material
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
			_box(st, Vector3(0, y, 0), Vector3(WIDTH + 0.26, 0.24, DEPTH + 0.26), CAP)
		# Door canopy and landing meet the middle bay on the street side.
		_box(st, Vector3(0, 3.70, DEPTH * 0.5 + 0.62), Vector3(3.1, 0.16, 1.44), FRAME)
		_box(st, Vector3(0, 0.06, DEPTH * 0.5 + 0.54), Vector3(3.1, 0.12, 1.62), CAP)
		_entry_forecourt(st)
	return st.commit()


static func _entry_forecourt(st: SurfaceTool) -> void:
	var wall_z: float = DEPTH * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 721
	# Six pavers connect the landing to the public footway. The narrow
	# joints stay visible in the close camera and share the building batch.
	for row: int in range(3):
		for side: float in [-1.0, 1.0]:
			_box(st, Vector3(side * 0.555, 0.022, wall_z + 1.51 + float(row) * 0.79),
				Vector3(1.095, 0.055, 0.775), BASE)
	for side: float in [-1.0, 1.0]:
		var x: float = side * 5.35
		var z: float = wall_z + 1.93
		_box(st, Vector3(x, 0.036, z), Vector3(7.4, 0.080, 2.32), SOIL)
		for edge: float in [-1.0, 1.0]:
			_box(st, Vector3(x, 0.058, z + edge * 1.16), Vector3(7.5, 0.14, 0.12), BASE)
			_box(st, Vector3(x + edge * 3.71, 0.058, z), Vector3(0.12, 0.14, 2.28), BASE)
		# Leave breaks between the planted groups so the ground remains visible.
		for offset: float in [-2.9, -2.2, -1.55, 0.15, 0.9, 2.25, 2.85]:
			var root := Vector3(x + offset, 0.069, z + rng.randf_range(-0.42, 0.27))
			_plant_tuft(st, root, rng.randf_range(0.39, 0.66), rng)


static func _plant_tuft(st: SurfaceTool, root: Vector3, height: float, rng: RandomNumberGenerator) -> void:
	for blade: int in range(17):
		var yaw: float = float(blade) * 2.40 + rng.randf_range(-0.3, 0.3)
		var outward := Vector3(cos(yaw), 0.0, sin(yaw))
		var edge: Vector3 = outward.cross(Vector3.UP) * rng.randf_range(0.017, 0.035)
		var base: Vector3 = root + outward * rng.randf_range(0.02, 0.17)
		var length: float = height * rng.randf_range(0.53, 1.0)
		var bend: Vector3 = base + Vector3.UP * length * 0.73 + outward * length * 0.26
		var tip: Vector3 = base + Vector3.UP * length * 0.87 + outward * length * rng.randf_range(0.48, 0.79)
		var tone: Color = Color("#4e5e38").lerp(Color("#85845a"), rng.randf())
		var taper: Vector3 = edge * 0.08
		# A bent, tapered ribbon casts a small shadow and reads from either side.
		for facing: float in [-1.0, 1.0]:
			var width: Vector3 = edge * facing
			_quad(st, Basis.IDENTITY, base - width * 0.59, bend - width,
				bend + width, base + width * 0.59, tone.darkened(0.12))
			_quad(st, Basis.IDENTITY, bend - width, tip - taper * facing,
				tip + taper * facing, bend + width, tone)


static func _facade(st: SurfaceTool, turn: Basis, width: float, face: float, front: bool) -> void:
	var bays: int = 5 if front or width > 18.0 else 4
	var step: float = width / float(bays)
	for floor_index: int in range(10):
		var base_y: float = 0.0 if floor_index == 0 else 4.2 + float(floor_index - 1) * 3.1
		var top_y: float = 4.2 if floor_index == 0 else base_y + 3.1
		for bay: int in range(bays):
			var left: float = -width * 0.5 + float(bay) * step
			var right: float = left + step
			var center: float = (left + right) * 0.5
			var stair: bool = front and bay == 2 and floor_index > 0
			var balcony: bool = front and bay == 1 and floor_index in [2, 3, 4, 5, 6, 7]
			var entry: bool = front and floor_index == 0 and bay == 2
			var half_opening: float = 1.16 if floor_index == 0 else (0.51 if stair else (0.92 if bay % 2 == 0 else 0.78))
			var sill: float = base_y + (0.10 if entry or balcony else (1.18 if stair else 0.83))
			var head: float = top_y - (1.05 if stair else 0.66)
			var opening_left: float = center - half_opening
			var opening_right: float = center + half_opening
			var wall: Color = BASE if floor_index == 0 else (CAP if stair else WALL)
			var outer: float = face - (0.23 if stair else 0.0)
			_rect(st, turn, left, right, base_y, sill, outer, wall)
			_rect(st, turn, left, right, head, top_y, outer, wall)
			_rect(st, turn, left, opening_left, sill, head, outer, wall)
			_rect(st, turn, opening_right, right, sill, head, outer, wall)
			if stair:
				_quad(st, turn, Vector3(left, base_y, face), Vector3(left, top_y, face),
					Vector3(left, top_y, outer), Vector3(left, base_y, outer), CAP)
				_quad(st, turn, Vector3(right, base_y, outer), Vector3(right, top_y, outer),
					Vector3(right, top_y, face), Vector3(right, base_y, face), CAP)
			var pane_seed: float = fposmod(sin(float(31 * bay + 17 * floor_index) + face) * 177.7, 1.0)
			_window(st, turn, opening_left, opening_right, sill, head, outer,
				entry or balcony, floor_index == 0, pane_seed)
			if balcony:
				_balcony(st, center, base_y, face)


static func _balcony(st: SurfaceTool, center: float, floor_y: float, face: float) -> void:
	var end: float = face + 1.13
	_box(st, Vector3(center, floor_y - 0.02, face + 0.53), Vector3(2.55, 0.16, 1.24), BASE)
	_box(st, Vector3(center, floor_y + 1.03, end), Vector3(2.48, 0.06, 0.06), FRAME)
	for edge: float in [-1.2, 1.2]:
		_box(st, Vector3(center + edge, floor_y + 1.03, face + 0.55), Vector3(0.06, 0.06, 1.20), FRAME)
		_box(st, Vector3(center + edge, floor_y + 0.55, face + 0.58), Vector3(0.06, 1.0, 0.06), FRAME)
	for i: int in range(13):
		var x: float = center - 1.2 + float(i) * 0.2
		_box(st, Vector3(x, floor_y + 0.55, end), Vector3(0.035, 0.99, 0.035), FRAME)


static func _window(st: SurfaceTool, turn: Basis, left: float, right: float, sill: float, head: float, face: float,
		door: bool, ground_floor: bool, pane_seed: float) -> void:
	var inset: float = face - 0.20
	var reveal: Color = CAP
	_quad(st, turn, Vector3(left, sill, face), Vector3(left, head, face), Vector3(left, head, inset), Vector3(left, sill, inset), reveal)
	_quad(st, turn, Vector3(right, sill, inset), Vector3(right, head, inset), Vector3(right, head, face), Vector3(right, sill, face), reveal)
	_quad(st, turn, Vector3(left, sill, inset), Vector3(right, sill, inset), Vector3(right, sill, face), Vector3(left, sill, face), CAP)
	_quad(st, turn, Vector3(left, head, face), Vector3(right, head, face), Vector3(right, head, inset), Vector3(left, head, inset), reveal)
	_rect(st, turn, left, right, sill, head, inset, FRAME)
	_rect(st, turn, left + 0.075, right - 0.075, sill + 0.075, head - 0.075, inset + 0.01, GLAZING, pane_seed)
	var mid: float = (left + right) * 0.5
	_rect(st, turn, mid - 0.035, mid + 0.035, sill, head, inset + 0.025, FRAME)
	if ground_floor:
		var transom: float = head - 0.68
		_rect(st, turn, left, right, transom - 0.025, transom + 0.025, inset + 0.03, FRAME)
		if door:
			_rect(st, turn, left, right, sill, sill + 0.24, inset + 0.03, FRAME)
	if not door:
		var ledge: float = sill - 0.025
		_rect(st, turn, left - 0.08, right + 0.08, ledge - 0.08, ledge, face + 0.07, CAP)
		_quad(st, turn, Vector3(left - 0.08, ledge, face), Vector3(right + 0.08, ledge, face),
			Vector3(right + 0.08, ledge, face + 0.07), Vector3(left - 0.08, ledge, face + 0.07), CAP)


static func _rect(st: SurfaceTool, turn: Basis, left: float, right: float, sill: float, head: float, z: float, color: Color, pane_seed: float = 0.0) -> void:
	_quad(st, turn, Vector3(left, sill, z), Vector3(left, head, z), Vector3(right, head, z), Vector3(right, sill, z), color, pane_seed)


static func _quad(st: SurfaceTool, turn: Basis, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, pane_seed: float = 0.0) -> void:
	var normal: Vector3 = turn * (c - a).cross(b - a).normalized()
	var points: Array[Vector3] = [a, b, c, a, c, d]
	var corners: Array[Vector2] = [Vector2.ZERO, Vector2.DOWN, Vector2.ONE,
		Vector2.ZERO, Vector2.ONE, Vector2.RIGHT]
	for i: int in range(points.size()):
		st.set_color(Color(color, _surface_kind(color)))
		st.set_uv(corners[i])
		st.set_uv2(Vector2(1.0, pane_seed))
		st.set_normal(normal)
		st.add_vertex(turn * points[i])


static func _box(st: SurfaceTool, center: Vector3, extent: Vector3, color: Color) -> void:
	BuildingMeshOps.add_box(st, center, extent, color, _surface_kind(color), 1.0, 0.0)


static func _surface_kind(color: Color) -> float:
	match color:
		WALL: return BuildingMeshOps.MAT_BRICK
		CAP: return BuildingMeshOps.MAT_WALL
		BASE: return BuildingMeshOps.MAT_STONE
		GLAZING: return BuildingMeshOps.MAT_GLASS
		SOIL: return BuildingMeshOps.MAT_LAWN
	return BuildingMeshOps.MAT_TRIM


static func _set_surface_maps(material: ShaderMaterial) -> bool:
	var colors: Array[Image] = []
	var data: Array[Image] = []
	for folder: String in ["brick_02", "plaster_02", "concrete_02", "gravel_01", "soil_01", "grass_01"]:
		var root: String = "res://assets/textures/".path_join(folder)
		var albedo: Image = _read_map(root.path_join("color.jpg"))
		var normal: Image = _read_map(root.path_join("normal.jpg"))
		var roughness: Image = _read_map(root.path_join("roughness.jpg"))
		if albedo == null or normal == null or roughness == null:
			return false
		albedo.generate_mipmaps()
		colors.append(albedo)
		var packed: PackedByteArray = normal.get_data()
		var rough: PackedByteArray = roughness.get_data()
		for i: int in range(0, packed.size(), 4):
			packed[i + 2] = rough[i]
		var detail: Image = Image.create_from_data(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RGBA8, packed)
		detail.generate_mipmaps()
		data.append(detail)
	var albedo_array: Texture2DArray = Texture2DArray.new()
	var detail_array: Texture2DArray = Texture2DArray.new()
	if albedo_array.create_from_images(colors) != OK or detail_array.create_from_images(data) != OK:
		return false
	material.set_shader_parameter("surface_color", albedo_array)
	material.set_shader_parameter("surface_detail", detail_array)
	material.set_shader_parameter("use_maps", true)
	return true


static func _read_map(path: String) -> Image:
	var texture: Texture2D = load(path) as Texture2D
	var map: Image = texture.get_image() if texture != null else null
	if map == null or map.is_empty() or (map.is_compressed() and map.decompress() != OK):
		push_error("Missing or unreadable apartment map: " + path)
		return null
	map.convert(Image.FORMAT_RGBA8)
	map.clear_mipmaps()
	map.resize(MAP_SIZE, MAP_SIZE, Image.INTERPOLATE_LANCZOS)
	return map
