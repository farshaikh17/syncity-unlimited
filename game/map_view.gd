class_name MapView
extends Node3D
## Renders TerrainMap as 32x32-tile ArrayMesh chunks plus a sea-level water plane.

## Grid spacing, in tiles, of the land drawn around the map.
const APRON_STEP: int = 4
const FAR_LAND_M: float = 7000.0
const GRASS_LUSH: Color = Color(0.31, 0.39, 0.20)
const GRASS_FRESH: Color = Color(0.45, 0.53, 0.29)
const WATER_SHALLOW: Color = Color(0.24, 0.35, 0.37)
const WATER_DEEP: Color = Color(0.14, 0.22, 0.25)

var terrain: TerrainMap
var _chunk_meshes: Dictionary = {}
var _terrain_material: ShaderMaterial
var _water_material: ShaderMaterial
var _water_plane: MeshInstance3D
var _horizon_skirt: MeshInstance3D
var _shadows: bool = true
## The landscape the map was cut from (height(x, y) in tiles) and where the map sits in it: the land around the map is then the
## real land beyond the edge. A region, a LandGen map or Mumbai.
var _region_land: RefCounted
var _region_origin: Vector2i = Vector2i.ZERO
var _neighbour_skyline: Node3D


func get_terrain_material() -> ShaderMaterial:
	return _terrain_material


func get_water_material() -> ShaderMaterial:
	return _water_material


func build(p_terrain: TerrainMap) -> void:
	terrain = p_terrain
	_region_land = null
	_neighbour_skyline = null
	_clear_children()
	if terrain == null:
		return

	_terrain_material = ShaderNoise.make_material("res://game/shaders/terrain_ground.gdshader")
	_terrain_material.set_shader_parameter("sea_level", terrain.sea_level)
	_terrain_material.set_shader_parameter("col_grass_lush", GRASS_LUSH)
	_terrain_material.set_shader_parameter("col_grass_fresh", GRASS_FRESH)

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

	set_shadows(_shadows)
	_build_horizon_skirt()
	_build_water_plane()


## Shows the land of the plots next door beyond the map edge (null goes back to the mirrored land).
func set_region_land(land: RefCounted, origin: Vector2i) -> void:
	_region_land = land
	_region_origin = origin
	_update_apron_texture()
	if _water_plane != null and terrain != null and land != null:
		# The far land is shaped now, so the water has to reach as far as it does.
		(_water_plane.mesh as PlaneMesh).size = Vector2(terrain.width, terrain.height) * terrain.tile_size * 3.0 + Vector2(14000.0, 14000.0)
	if terrain != null and _horizon_skirt != null:
		_horizon_skirt.queue_free()
		_build_horizon_skirt()


## A compact skyline impression, based only on the recorded tallest building per column.
## These are not the actual buildings of the neighbouring city. Keep the proxy cheap and stable.
func set_neighbour_skylines(blocks: Array) -> void:
	if _neighbour_skyline != null:
		remove_child(_neighbour_skyline)
		_neighbour_skyline.queue_free()
		_neighbour_skyline = null
	if terrain == null or blocks.is_empty():
		return
	var ts: float = terrain.tile_size
	var groups: Array = [[], []] # roofed houses, stepped taller buildings
	var streets: SurfaceTool = SurfaceTool.new()
	streets.begin(Mesh.PRIMITIVE_TRIANGLES)
	var street_faces: int = 0
	var palette: Array[Color] = [
		Color(0.64, 0.58, 0.49), Color(0.48, 0.33, 0.27), Color(0.70, 0.68, 0.63),
		Color(0.53, 0.54, 0.52), Color(0.66, 0.60, 0.50), Color(0.42, 0.47, 0.49),
	]
	for b_v: Variant in blocks:
		var b: Dictionary = b_v as Dictionary
		var off: Vector2i = b["offset"] as Vector2i
		var size: Vector2i = b["size"] as Vector2i
		var sky: PackedFloat32Array = b["skyline"] as PackedFloat32Array
		var bins: int = sky.size()
		if bins == 0:
			continue
		# Between building rows, simple ground-following streets and roadside trees.
		var cell: float = float(size.x) / float(bins)
		for i: int in range(bins):
			if sky[i] < 0.03:
				continue
			for row: int in range(4):
				var x: float = float(off.x) + float(i) * cell
				var z: float = float(off.y) + float(size.y) * (0.32 + 0.12 * float(row))
				street_faces += _town_road(streets, Vector2(x, z), Vector2(x + cell, z))
				if i % 3 == 0:
					street_faces += _town_tree(streets, Vector2(x + cell * 0.55, z + 0.7))
		# Only extend recorded road ports that actually face this city. Never invent a connection.
		for port: Vector2i in b.get("road_ports", []):
			var start: Vector2 = Vector2(port) + Vector2(0.5, 0.5)
			var edge: Vector2 = start.clamp(Vector2.ZERO, Vector2(terrain.width, terrain.height))
			var inner: Vector2 = Vector2(clampf(start.x, off.x + cell * 0.5, off.x + size.x - cell * 0.5), float(off.y) + float(size.y) * 0.56)
			street_faces += _town_road(streets, edge, start)
			street_faces += _town_road(streets, start, Vector2(inner.x, start.y))
			street_faces += _town_road(streets, Vector2(inner.x, start.y), inner)
		for i: int in range(bins):
			if sky[i] < 0.03:
				continue
			var tall: float = maxf(6.0, sky[i] * RegionMap.MAX_SKYLINE_M)
			for row: int in range(5):
				var h1: int = (i * 73856093 + row * 19349663 + off.x * 83492791 + off.y * 2654435) & 0x7fffffff
				var jx: float = float(h1 % 100) / 100.0 - 0.5
				var jz: float = float((h1 / 100) % 100) / 100.0
				# Ordered streets with a little variation, not random oversized blocks scattered over the landscape.
				var tx: float = float(off.x) + (float(i) + 0.5 + jx * 0.5) * float(size.x) / float(bins)
				var ty: float = float(off.y) + float(size.y) * (0.26 + 0.12 * float(row) + (jz - 0.5) * 0.045)
				var ground: float = terrain.sea_level + 3.0
				if _region_land != null:
					ground = float(_region_land.call("height", _region_origin.x + roundi(tx), _region_origin.y + roundi(ty)))
					if ground < terrain.sea_level + 0.6:
						continue
				var hgt: float = tall if row == 0 else maxf(6.0, tall * (0.14 + 0.58 * float((h1 / 10000) % 100) / 100.0))
				var lowrise: bool = hgt <= 15.0
				var wid: float = lerpf(8.0, 17.0, jz) if lowrise else lerpf(15.0, 31.0, jz)
				wid = minf(wid, float(size.x) / float(bins) * ts * 0.65)
				var dep: float = wid * (0.75 + float((h1 / 31) % 10) * 0.075)
				var basis: Basis = Basis.from_scale(Vector3(wid, hgt, dep))
				var xf: Transform3D = Transform3D(basis, Vector3(tx * ts, ground - 0.5, ty * ts))
				var colour: Color = palette[h1 % palette.size()]
				var seed_f: float = float((h1 / 17) % 101) / 101.0
				(groups[0 if lowrise else 1] as Array).append({"x": xf, "c": colour, "k": Color(wid, hgt, dep, seed_f)})
	if (groups[0] as Array).is_empty() and (groups[1] as Array).is_empty():
		return
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://game/shaders/neighbour_facade.gdshader") as Shader
	_neighbour_skyline = Node3D.new()
	_neighbour_skyline.name = "NeighbourSkyline"
	for kind: int in range(2):
		var figures: Array = groups[kind] as Array
		if figures.is_empty():
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _skyline_mesh(kind == 0)
		mm.instance_count = figures.size()
		for k: int in range(figures.size()):
			var figure: Dictionary = figures[k] as Dictionary
			mm.set_instance_transform(k, figure["x"])
			mm.set_instance_color(k, figure["c"])
			mm.set_instance_custom_data(k, figure["k"])
		var batch: MultiMeshInstance3D = MultiMeshInstance3D.new()
		batch.name = "RoofedHomes" if kind == 0 else "SteppedBlocks"
		batch.multimesh = mm
		batch.material_override = mat
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_neighbour_skyline.add_child(batch)
	if street_faces > 0:
		var ground_detail: MeshInstance3D = MeshInstance3D.new()
		ground_detail.name = "StreetsAndTrees"
		ground_detail.mesh = streets.commit()
		var ground_mat: StandardMaterial3D = StandardMaterial3D.new()
		ground_mat.vertex_color_use_as_albedo = true
		ground_mat.roughness = 1.0
		ground_detail.material_override = ground_mat
		ground_detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_neighbour_skyline.add_child(ground_detail)
	add_child(_neighbour_skyline)


func _town_ground(p: Vector2) -> Vector3:
	var h: float = terrain.sea_level + 3.0
	if _region_land != null:
		h = float(_region_land.call("height", _region_origin.x + roundi(p.x), _region_origin.y + roundi(p.y)))
	return Vector3(p.x * terrain.tile_size, h + 0.15, p.y * terrain.tile_size)


func _town_road(st: SurfaceTool, start: Vector2, finish: Vector2) -> int:
	var delta: Vector2 = finish - start
	if delta.length() < 0.01:
		return 0
	var width: Vector2 = delta.normalized().orthogonal() * (3.0 / terrain.tile_size)
	var segments: int = mini(256, maxi(1, ceili(delta.length() / 2.0)))
	var count: int = 0
	for i: int in range(segments):
		var a: Vector2 = start.lerp(finish, float(i) / float(segments))
		var b: Vector2 = start.lerp(finish, float(i + 1) / float(segments))
		var corners: Array[Vector3] = [_town_ground(a - width), _town_ground(a + width), _town_ground(b + width), _town_ground(b - width)]
		var dry: bool = true
		for v: Vector3 in corners:
			dry = dry and v.y > terrain.sea_level + 0.6
		if dry:
			_skyline_face(st, corners, Vector3.UP, false, Color(0.31, 0.30, 0.28))
			count += 2
	return count


func _town_tree(st: SurfaceTool, position: Vector2) -> int:
	var base: Vector3 = _town_ground(position)
	if base.y <= terrain.sea_level + 0.6:
		return 0
	var centre: Vector3 = base + Vector3.UP * 4.0
	var ring: Array[Vector3] = [centre + Vector3(2, 0, 0), centre + Vector3(0, 0, 2), centre + Vector3(-2, 0, 0), centre + Vector3(0, 0, -2)]
	for i: int in range(4):
		var j: int = (i + 1) % 4
		var outward: Vector3 = (ring[i] + ring[j] - 2.0 * centre).normalized()
		_skyline_face(st, [ring[i], ring[j], centre + Vector3.UP * 3.0], outward, false, Color(0.23, 0.34, 0.16))
		_skyline_face(st, [ring[j], ring[i], base + Vector3.UP], outward, false, Color(0.17, 0.25, 0.13))
	return 8


## Original closed low-poly proxies, each one surface (16/28 triangles). Base y=0, tallest point y=1.
static func _skyline_mesh(gabled: bool) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bottom: Array[Vector3] = _skyline_ring(0.5, 0.0)
	var wall_top: Array[Vector3] = _skyline_ring(0.5, 0.76 if gabled else 0.84)
	_skyline_face(st, bottom, Vector3.DOWN, false)
	for i: int in range(4):
		var j: int = (i + 1) % 4
		_skyline_face(st, [bottom[i], bottom[j], wall_top[j], wall_top[i]], (bottom[i] + bottom[j]).normalized(), false)
	if gabled:
		var front: Vector3 = Vector3(0, 1, -0.5)
		var back: Vector3 = Vector3(0, 1, 0.5)
		_skyline_face(st, [wall_top[0], wall_top[1], front], Vector3.FORWARD, false)
		_skyline_face(st, [wall_top[2], wall_top[3], back], Vector3.BACK, false)
		_skyline_face(st, [wall_top[0], front, back, wall_top[3]], Vector3.UP, true)
		_skyline_face(st, [front, wall_top[1], wall_top[2], back], Vector3.UP, true)
	else:
		var upper: Array[Vector3] = _skyline_ring(0.36, 0.84)
		var crown: Array[Vector3] = _skyline_ring(0.36, 1.0)
		for i: int in range(4):
			var j: int = (i + 1) % 4
			_skyline_face(st, [wall_top[i], wall_top[j], upper[j], upper[i]], Vector3.UP, true)
			_skyline_face(st, [upper[i], upper[j], crown[j], crown[i]], (bottom[i] + bottom[j]).normalized(), false)
		_skyline_face(st, crown, Vector3.UP, true)
	return st.commit()


static func _skyline_ring(r: float, y: float) -> Array[Vector3]:
	return [Vector3(-r, y, -r), Vector3(r, y, -r), Vector3(r, y, r), Vector3(-r, y, r)]


static func _skyline_face(st: SurfaceTool, points: Array, outward: Vector3, roof: bool, colour: Color = Color.WHITE) -> void:
	var normal: Vector3 = ((points[1] as Vector3) - (points[0] as Vector3)).cross((points[2] as Vector3) - (points[0] as Vector3)).normalized()
	var flip: bool = normal.dot(outward) > 0.0
	if not flip:
		normal = -normal
	for i: int in range(1, points.size() - 1):
		for k: int in ([0, i + 1, i] if flip else [0, i, i + 1]):
			st.set_normal(normal)
			st.set_color(colour)
			st.set_uv2(Vector2(1.0 if roof else 0.0, 0.0))
			st.add_vertex(points[k])


## The water finds the shores of the land around the map from a picture of it (the mirrored land needs none).
func _update_apron_texture() -> void:
	if _water_material == null or terrain == null:
		return
	if _region_land == null:
		_water_material.set_shader_parameter("has_apron_tex", 0.0)
		return
	var w: int = terrain.width
	var h: int = terrain.height
	var nx: int = w * 3 / 2 + 1
	var ny: int = h * 3 / 2 + 1
	var data: PackedFloat32Array = PackedFloat32Array()
	data.resize(nx * ny)
	for y: int in range(ny):
		for x: int in range(nx):
			data[y * nx + x] = _apron_height(x * 2 - w, y * 2 - h)
	var img: Image = Image.create_from_data(nx, ny, false, Image.FORMAT_RF, data.to_byte_array())
	_water_material.set_shader_parameter("apron_tex", ImageTexture.create_from_image(img))
	_water_material.set_shader_parameter("has_apron_tex", 1.0)


## After the land was reshaped: only the pieces of ground that changed are rebuilt, plus the water depth picture.
func refresh_region(rect: Rect2i) -> void:
	if terrain == null:
		return
	var cs: int = terrain.chunk_size
	var x0: int = clampi((rect.position.x - 1) / cs, 0, terrain.get_chunk_count_x() - 1)
	var x1: int = clampi(rect.end.x / cs, 0, terrain.get_chunk_count_x() - 1)
	var y0: int = clampi((rect.position.y - 1) / cs, 0, terrain.get_chunk_count_y() - 1)
	var y1: int = clampi(rect.end.y / cs, 0, terrain.get_chunk_count_y() - 1)
	for cy: int in range(y0, y1 + 1):
		for cx: int in range(x0, x1 + 1):
			var inst: MeshInstance3D = _chunk_meshes.get(Vector2i(cx, cy)) as MeshInstance3D
			if inst != null:
				inst.mesh = _build_chunk_mesh(cx, cy)
	if _water_material != null:
		var img: Image = Image.create_from_data(terrain.width + 1, terrain.height + 1, false, Image.FORMAT_RF, terrain.heights.to_byte_array())
		_water_material.set_shader_parameter("height_tex", ImageTexture.create_from_image(img))
	var at_edge: bool = rect.position.x <= 1 or rect.position.y <= 1 or rect.end.x >= terrain.width - 1 or rect.end.y >= terrain.height - 1
	if at_edge and _horizon_skirt != null:
		_horizon_skirt.queue_free()
		_build_horizon_skirt()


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

	# Level ground is drawn as large squares; only sloping ground needs every tile.
	var side: int = nearest_po2(maxi(cols, rows))
	_add_ground_block(indices, vertices, normals, Vector2i.ZERO, side, cols, rows)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Two triangles for a level square (same height and slope at every corner), otherwise its four quarters.
func _add_ground_block(indices: PackedInt32Array, vertices: PackedVector3Array, normals: PackedVector3Array, at: Vector2i, side: int, cols: int, rows: int) -> void:
	if at.x >= cols or at.y >= rows:
		return
	var stride: int = cols + 1
	var first: int = at.y * stride + at.x
	var level: bool = at.x + side <= cols and at.y + side <= rows
	if level and side > 1:
		for y: int in range(side + 1):
			for i: int in range(first + y * stride, first + y * stride + side + 1):
				if vertices[i].y != vertices[first].y or normals[i] != normals[first]:
					level = false
					break
			if not level:
				break
	if level:
		var down: int = first + side * stride
		indices.append_array([first, first + side, down + side, first, down + side, down])
		return
	var half: int = side / 2
	for q: Vector2i in [Vector2i.ZERO, Vector2i(half, 0), Vector2i(0, half), Vector2i(half, half)]:
		_add_ground_block(indices, vertices, normals, at + q, half, cols, rows)


## Hills throw shadows only at the higher graphics settings.
func set_shadows(on: bool) -> void:
	_shadows = on
	for inst_v: Variant in _chunk_meshes.values():
		(inst_v as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	if rel < 40.0:
		return Color(0.28, 0.32, 0.14)
	if rel < 62.0:
		return Color(0.25, 0.28, 0.14)
	return Color(0.42, 0.40, 0.36)


## Land around the map: the map mirrored at its edges, so rivers and hills carry on, turning into plain hills further out.
func _build_horizon_skirt() -> void:
	var w: int = terrain.width
	var h: int = terrain.height
	var ts: float = terrain.tile_size
	var cols: int = w * 3 / APRON_STEP + 1
	var rows: int = h * 3 / APRON_STEP + 1
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(cols * rows)
	for y: int in range(rows):
		for x: int in range(cols):
			heights[y * cols + x] = _apron_height(x * APRON_STEP - w, y * APRON_STEP - h)
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	vertices.resize(cols * rows)
	normals.resize(cols * rows)
	colors.resize(cols * rows)
	var span: float = float(APRON_STEP) * ts
	for y: int in range(rows):
		for x: int in range(cols):
			var i: int = y * cols + x
			var left: float = heights[y * cols + maxi(0, x - 1)]
			var right: float = heights[y * cols + mini(cols - 1, x + 1)]
			var up: float = heights[maxi(0, y - 1) * cols + x]
			var down: float = heights[mini(rows - 1, y + 1) * cols + x]
			vertices[i] = Vector3(float(x * APRON_STEP - w) * ts, heights[i], float(y * APRON_STEP - h) * ts)
			normals[i] = Vector3(left - right, 2.0 * span, up - down).normalized()
			colors[i] = _height_color(heights[i])
	var mesh: ArrayMesh = ArrayMesh.new()
	_add_far_land(mesh, vertices, cols, rows)
	_horizon_skirt = MeshInstance3D.new()
	_horizon_skirt.name = "HorizonSkirt"
	_horizon_skirt.mesh = mesh
	_horizon_skirt.material_override = _terrain_material
	# Eight pieces round the map, so the ones out of the picture cost nothing.
	var bw: int = w / APRON_STEP
	var bh: int = h / APRON_STEP
	for by: int in range(3):
		for bx: int in range(3):
			if bx == 1 and by == 1:
				continue
			var piece: MeshInstance3D = MeshInstance3D.new()
			piece.mesh = _apron_piece(vertices, normals, colors, cols, Rect2i(bx * bw, by * bh, bw, bh))
			piece.material_override = _terrain_material
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_horizon_skirt.add_child(piece)
	_horizon_skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_horizon_skirt)


func _apron_piece(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, stride: int, area: Rect2i) -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var c: PackedColorArray = PackedColorArray()
	for y: int in range(area.position.y, area.end.y + 1):
		var from: int = y * stride + area.position.x
		v.append_array(vertices.slice(from, from + area.size.x + 1))
		n.append_array(normals.slice(from, from + area.size.x + 1))
		c.append_array(colors.slice(from, from + area.size.x + 1))
	var indices: PackedInt32Array = PackedInt32Array()
	var side: int = nearest_po2(maxi(area.size.x, area.size.y))
	_add_ground_block(indices, v, n, Vector2i.ZERO, side, area.size.x, area.size.y)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Height at a corner outside the map (tile units, may be negative).
func _apron_height(gx: int, gy: int) -> float:
	if _region_land != null:
		var g: Vector2i = _region_origin + Vector2i(gx, gy)
		var inside: bool = gx >= 0 and gy >= 0 and gx <= terrain.width and gy <= terrain.height
		if not inside:
			return float(_region_land.call("height", g.x, g.y))
	var h: float = terrain.get_corner_height(_mirror(gx, terrain.width), _mirror(gy, terrain.height))
	var out_x: float = float(maxi(-gx, gx - terrain.width)) / float(terrain.width)
	var out_y: float = float(maxi(-gy, gy - terrain.height)) / float(terrain.height)
	var far: float = smoothstep(0.45, 0.95, maxf(out_x, out_y))
	if far <= 0.0:
		return h
	var hills: float = 12.0 + sin(float(gx) * 0.022) * 6.0 + cos(float(gy) * 0.025) * 5.0
	return lerpf(h, terrain.sea_level + hills, far)


static func _mirror(v: int, size: int) -> int:
	if v < 0:
		return -v
	return size * 2 - v if v > size else v


## Flat strips from the outer edge of the apron to the horizon, and a hidden wall under the map edge that closes small gaps.
func _add_far_land(mesh: ArrayMesh, vertices: PackedVector3Array, cols: int, rows: int) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ts: float = terrain.tile_size
	var middle: Vector3 = Vector3(float(terrain.width) * ts * 0.5, 0.0, float(terrain.height) * ts * 0.5)
	var ring: PackedVector3Array = PackedVector3Array()
	for x: int in range(cols - 1):
		ring.append(vertices[x])
	for y: int in range(rows - 1):
		ring.append(vertices[y * cols + cols - 1])
	for x: int in range(cols - 1, 0, -1):
		ring.append(vertices[(rows - 1) * cols + x])
	for y: int in range(rows - 1, 0, -1):
		ring.append(vertices[y * cols])
	var col: Color = Color(0.30, 0.345, 0.16)
	if _region_land != null:
		_add_far_hills(st, ring, middle)
		ring = PackedVector3Array()
	for i: int in range(ring.size()):
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % ring.size()]
		var a_out: Vector3 = a + (a - middle).normalized() * FAR_LAND_M
		var b_out: Vector3 = b + (b - middle).normalized() * FAR_LAND_M
		a_out.y = 20.0
		b_out.y = 20.0
		_add_skirt_quad(st, a, a_out, b_out, b, col, col, col, col)
	for i: int in range(terrain.width):
		_add_edge_wall(st, Vector2i(i, 0), Vector2i(i + 1, 0))
		_add_edge_wall(st, Vector2i(i, terrain.height), Vector2i(i + 1, terrain.height))
	for i: int in range(terrain.height):
		_add_edge_wall(st, Vector2i(0, i), Vector2i(0, i + 1))
		_add_edge_wall(st, Vector2i(terrain.width, i), Vector2i(terrain.width, i + 1))
	st.generate_normals()
	st.commit(mesh)


## The country beyond the near apron, out to the horizon, shaped by the same landscape, in rings that get coarser.
func _add_far_hills(st: SurfaceTool, ring: PackedVector3Array, middle: Vector3) -> void:
	var inner: PackedVector3Array = ring.duplicate()
	for reach: float in [350.0, 900.0, 1800.0, 3200.0, 5000.0, FAR_LAND_M]:
		var outer: PackedVector3Array = PackedVector3Array()
		for a: Vector3 in ring:
			var p: Vector3 = a + (a - middle).normalized() * reach
			var g: Vector2i = _region_origin + Vector2i(roundi(p.x / terrain.tile_size), roundi(p.z / terrain.tile_size))
			p.y = _far_height(g, reach >= 900.0)
			outer.append(p)
		for i: int in range(ring.size()):
			var j: int = (i + 1) % ring.size()
			_add_skirt_quad(st, inner[i], outer[i], outer[j], inner[j], _height_color(inner[i].y), _height_color(outer[i].y), _height_color(outer[j].y), _height_color(inner[j].y))
		inner = outer


## Height for the coarse far rings. Out there a river or a pond would smear into a long stripe, so only wide water stays.
func _far_height(g: Vector2i, broad_only: bool) -> float:
	var h: float = float(_region_land.call("height", g.x, g.y))
	if broad_only and h < terrain.sea_level:
		for side: Vector2i in [Vector2i(16, 0), Vector2i(-16, 0), Vector2i(0, 16), Vector2i(0, -16)]:
			if float(_region_land.call("height", g.x + side.x, g.y + side.y)) >= terrain.sea_level:
				return terrain.sea_level + 1.9
	return h


func _add_edge_wall(st: SurfaceTool, a: Vector2i, b: Vector2i) -> void:
	var ha: float = terrain.get_corner_height(a.x, a.y)
	var hb: float = terrain.get_corner_height(b.x, b.y)
	var pa: Vector3 = Vector3(float(a.x) * terrain.tile_size, ha, float(a.y) * terrain.tile_size)
	var pb: Vector3 = Vector3(float(b.x) * terrain.tile_size, hb, float(b.y) * terrain.tile_size)
	var drop: Vector3 = Vector3(0.0, -4.0, 0.0)
	var ca: Color = _height_color(ha)
	var cb: Color = _height_color(hb)
	_add_skirt_quad(st, pa, pa + drop, pb + drop, pb, ca, ca, cb, cb)
	_add_skirt_quad(st, pb, pb + drop, pa + drop, pa, cb, cb, ca, ca)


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

	_water_material = ShaderNoise.make_material("res://game/shaders/water.gdshader")
	_water_material.set_shader_parameter("sea_level", terrain.sea_level)
	_water_material.set_shader_parameter("shallow_col", WATER_SHALLOW)
	_water_material.set_shader_parameter("deep_col", WATER_DEEP)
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
