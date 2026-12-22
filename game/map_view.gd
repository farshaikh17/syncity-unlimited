class_name MapView
extends Node3D
## Renders TerrainMap as 32x32-tile ArrayMesh chunks plus a sea-level water plane.

var terrain: TerrainMap
var _chunk_meshes: Dictionary = {}
var _terrain_material: StandardMaterial3D
var _water_plane: MeshInstance3D


func build(p_terrain: TerrainMap) -> void:
	terrain = p_terrain
	_clear_children()
	if terrain == null:
		return

	_terrain_material = StandardMaterial3D.new()
	_terrain_material.vertex_color_use_as_albedo = true
	_terrain_material.roughness = 0.92
	_terrain_material.metallic = 0.0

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
	if rel < 0.0:
		return Color(0.66, 0.62, 0.45)
	if rel < 1.2:
		return Color(0.56, 0.62, 0.36)
	if rel < 12.0:
		return Color(0.32, 0.56, 0.28)
	if rel < 22.0:
		return Color(0.40, 0.50, 0.30)
	return Color(0.55, 0.53, 0.50)


func _build_water_plane() -> void:
	var total_w: float = float(terrain.width) * terrain.tile_size
	var total_h: float = float(terrain.height) * terrain.tile_size
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(total_w, total_h)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.42, 0.66, 0.78)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.15
	mat.metallic = 0.1

	_water_plane = MeshInstance3D.new()
	_water_plane.name = "WaterPlane"
	_water_plane.mesh = plane
	_water_plane.material_override = mat
	_water_plane.position = Vector3(total_w * 0.5, terrain.sea_level, total_h * 0.5)
	add_child(_water_plane)
