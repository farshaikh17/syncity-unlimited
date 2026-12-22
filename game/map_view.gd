class_name MapView
extends Node3D
## Renders TerrainMap as 32x32-tile ArrayMesh chunks plus a sea-level water plane.

var terrain: TerrainMap
var _chunk_meshes: Dictionary = {}
var _terrain_material: ShaderMaterial
var _water_material: ShaderMaterial
var _water_plane: MeshInstance3D
var _horizon_skirt: MeshInstance3D


func get_terrain_material() -> ShaderMaterial:
	return _terrain_material


func get_water_material() -> ShaderMaterial:
	return _water_material


func build(p_terrain: TerrainMap) -> void:
	terrain = p_terrain
	_clear_children()
	if terrain == null:
		return

	var t_shader: Shader = load("res://game/shaders/terrain_ground.gdshader") as Shader
	_terrain_material = ShaderMaterial.new()
	_terrain_material.shader = t_shader
	_terrain_material.set_shader_parameter("sea_level", terrain.sea_level)

	var cx_count: int = terrain.get_chunk_count_x()
	var cy_count: int = terrain.get_chunk_count_y()
	for cy: int in range(cy_count):
		for cx: int in range(cx_count):
			var chunk_coord: Vector2i = Vector2i(cx, cy)
			var mesh_inst: MeshInstance3D = MeshInstance3D.new()
			mesh_inst.name = "Chunk_%d_%d" % [cx, cy]
			mesh_inst.material_override = _terrain_material
			mesh_inst.mesh = _build_chunk_mesh(cx, cy)
			add_child(mesh_inst)
			_chunk_meshes[chunk_coord] = mesh_inst

	_build_horizon_skirt()
	_build_water_plane()


func get_chunk_count() -> int:
	return _chunk_meshes.size()


func _clear_children() -> void:
	_chunk_meshes.clear()
	for child: Node in get_children():
		child.queue_free()


func _build_chunk_mesh(chunk_x: int, chunk_y: int) -> ArrayMesh:
	var start_x: int = chunk_x * terrain.chunk_size
	var start_y: int = chunk_y * terrain.chunk_size
	var end_x: int = mini(terrain.width, start_x + terrain.chunk_size)
	var end_y: int = mini(terrain.height, start_y + terrain.chunk_size)
	var cols: int = end_x - start_x
	var rows: int = end_y - start_y
	var verts_x: int = cols + 1
	var verts_y: int = rows + 1

	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()

	vertices.resize(verts_x * verts_y)
	normals.resize(verts_x * verts_y)
	colors.resize(verts_x * verts_y)
	indices.resize(cols * rows * 6)

	var ts: float = terrain.tile_size
	for vy: int in range(verts_y):
		var gy: int = start_y + vy
		for vx: int in range(verts_x):
			var gx: int = start_x + vx
			var h: float = terrain.get_corner_height(gx, gy)
			var idx: int = vy * verts_x + vx
			vertices[idx] = Vector3(float(gx) * ts, h, float(gy) * ts)
			normals[idx] = _estimate_normal(gx, gy)
			colors[idx] = _height_color(h)

	var i_ptr: int = 0
	for ty: int in range(rows):
		for tx: int in range(cols):
			var v00: int = ty * verts_x + tx
			var v10: int = v00 + 1
			var v01: int = v00 + verts_x
			var v11: int = v01 + 1
			indices[i_ptr] = v00
			indices[i_ptr + 1] = v10
			indices[i_ptr + 2] = v11
			indices[i_ptr + 3] = v00
			indices[i_ptr + 4] = v11
			indices[i_ptr + 5] = v01
			i_ptr += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _estimate_normal(gx: int, gy: int) -> Vector3:
	var h_l: float = terrain.get_corner_height(gx - 1, gy)
	var h_r: float = terrain.get_corner_height(gx + 1, gy)
	var h_u: float = terrain.get_corner_height(gx, gy - 1)
	var h_d: float = terrain.get_corner_height(gx, gy + 1)
	return Vector3(h_l - h_r, 2.0 * terrain.tile_size, h_u - h_d).normalized()


func _height_color(h: float) -> Color:
	var rel: float = h - terrain.sea_level
	if rel < -0.5:
		return Color(0.46, 0.42, 0.30)
	if rel < 0.8:
		return Color(0.55, 0.50, 0.36)
	if rel < 12.0:
		# Sweet-spot muted olive green calibrated under ACES noon sun.
		return Color(0.32, 0.36, 0.15)
	if rel < 22.0:
		return Color(0.28, 0.32, 0.14)
	return Color(0.42, 0.40, 0.36)


func _build_horizon_skirt() -> void:
	var total_w: float = float(terrain.width) * terrain.tile_size
	var total_h: float = float(terrain.height) * terrain.tile_size
	var pad: float = 7000.0
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 48
	var cx: float = total_w * 0.5
	var cz: float = total_h * 0.5
	var hw: float = total_w * 0.5
	var hh: float = total_h * 0.5
	var col_near: Color = Color(0.32, 0.36, 0.15)
	var col_far: Color = Color(0.28, 0.33, 0.17)
	var col_water: Color = Color(0.46, 0.42, 0.30)

	for s: int in range(steps):
		var t0: float = float(s) / float(steps)
		var t1: float = float(s + 1) / float(steps)
		for side: int in range(4):
			var p0_in: Vector3 = _border_point(side, t0, cx, cz, hw, hh)
			var p1_in: Vector3 = _border_point(side, t1, cx, cz, hw, hh)
			var dir0: Vector3 = (p0_in - Vector3(cx, 0.0, cz)).normalized()
			var dir1: Vector3 = (p1_in - Vector3(cx, 0.0, cz)).normalized()
			var p0_mid: Vector3 = p0_in + dir0 * 700.0
			var p1_mid: Vector3 = p1_in + dir1 * 700.0
			var p0_out: Vector3 = p0_in + dir0 * pad
			var p1_out: Vector3 = p1_in + dir1 * pad
			var gx0: int = clampi(roundi(p0_in.x / terrain.tile_size), 0, terrain.width)
			var gy0: int = clampi(roundi(p0_in.z / terrain.tile_size), 0, terrain.height)
			var gx1: int = clampi(roundi(p1_in.x / terrain.tile_size), 0, terrain.width)
			var gy1: int = clampi(roundi(p1_in.z / terrain.tile_size), 0, terrain.height)
			var h0: float = terrain.get_corner_height(gx0, gy0)
			var h1: float = terrain.get_corner_height(gx1, gy1)
			p0_in.y = h0
			p1_in.y = h1
			var is_w0: bool = h0 < terrain.sea_level
			var is_w1: bool = h1 < terrain.sea_level
			# Smooth continuous world-space height function (zero diagonal corner creases).
			var h0m: float = 4.5 + sin(p0_mid.x * 0.0028) * 10.0 + cos(p0_mid.z * 0.0031) * 9.0
			var h1m: float = 4.5 + sin(p1_mid.x * 0.0028) * 10.0 + cos(p1_mid.z * 0.0031) * 9.0
			var h0o: float = 16.0 + sin(p0_out.x * 0.0019) * 18.0 + cos(p0_out.z * 0.0021) * 16.0
			var h1o: float = 16.0 + sin(p1_out.x * 0.0019) * 18.0 + cos(p1_out.z * 0.0021) * 16.0
			p0_mid.y = terrain.sea_level - 2.5 if is_w0 else maxf(3.2, h0m)
			p1_mid.y = terrain.sea_level - 2.5 if is_w1 else maxf(3.2, h1m)
			p0_out.y = terrain.sea_level - 4.0 if is_w0 else maxf(6.0, h0o)
			p1_out.y = terrain.sea_level - 4.0 if is_w1 else maxf(6.0, h1o)
			var c0: Color = col_water if is_w0 else col_near
			var c1: Color = col_water if is_w1 else col_near
			var cf0: Color = col_water if is_w0 else col_far
			var cf1: Color = col_water if is_w1 else col_far
			# Outward-normal CW winding so top face is rendered (not back-face culled).
			_add_skirt_quad(st, p0_in, p0_mid, p1_mid, p1_in, c0, cf0, cf1, c1)
			_add_skirt_quad(st, p0_mid, p0_out, p1_out, p1_mid, cf0, cf0, cf1, cf1)
	st.generate_normals()
	_horizon_skirt = MeshInstance3D.new()
	_horizon_skirt.name = "HorizonSkirt"
	_horizon_skirt.mesh = st.commit()
	_horizon_skirt.material_override = _terrain_material
	_horizon_skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_horizon_skirt)


func _border_point(side: int, u: float, cx: float, cz: float, hw: float, hh: float) -> Vector3:
	match side:
		0:
			return Vector3(cx - hw + u * hw * 2.0, 0.0, cz - hh)
		1:
			return Vector3(cx + hw, 0.0, cz - hh + u * hh * 2.0)
		2:
			return Vector3(cx + hw - u * hw * 2.0, 0.0, cz + hh)
		_:
			return Vector3(cx - hw, 0.0, cz + hh - u * hh * 2.0)


func _add_skirt_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	st.set_color(ca); st.add_vertex(a)
	st.set_color(cb); st.add_vertex(b)
	st.set_color(cc); st.add_vertex(c)
	st.set_color(ca); st.add_vertex(a)
	st.set_color(cc); st.add_vertex(c)
	st.set_color(cd); st.add_vertex(d)


func _build_water_plane() -> void:
	var total_w: float = float(terrain.width) * terrain.tile_size
	var total_h: float = float(terrain.height) * terrain.tile_size
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(total_w + 14000.0, total_h + 14000.0)

	var w_shader: Shader = load("res://game/shaders/water.gdshader") as Shader
	_water_material = ShaderMaterial.new()
	_water_material.shader = w_shader
	_water_material.set_shader_parameter("sea_level", terrain.sea_level)
	_water_material.set_shader_parameter("map_world_size", Vector2(total_w, total_h))

	# Upload seabed heightmap texture so shoreline foam & depth transparency work cheaply on any GPU.
	var hw: int = terrain.width + 1
	var hh: int = terrain.height + 1
	var img: Image = Image.create_from_data(hw, hh, false, Image.FORMAT_RF, terrain.heights.to_byte_array())
	var h_tex: ImageTexture = ImageTexture.create_from_image(img)
	_water_material.set_shader_parameter("height_tex", h_tex)
	_water_material.set_shader_parameter("has_height_tex", 1.0)

	_water_plane = MeshInstance3D.new()
	_water_plane.name = "WaterPlane"
	_water_plane.mesh = plane
	_water_plane.material_override = _water_material
	_water_plane.position = Vector3(total_w * 0.5, terrain.sea_level, total_h * 0.5)
	_water_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water_plane)
