class_name RoadMeshBuilder
extends Node3D
## Builds terrain-following PBR road chunks with sidewalks, kerbs, medians, zebra crossings, markings, bridges, and street furniture.

var sim_world: SimWorld
var _chunk_nodes: Dictionary = {}
var _road_material: ShaderMaterial
var _furniture: RoadFurniture


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_road_material = ShaderMaterial.new()
	_road_material.shader = load("res://game/shaders/road_surface.gdshader") as Shader
	if _furniture == null:
		_furniture = RoadFurniture.new()
		_furniture.name = "RoadFurniture"
		add_child(_furniture)
	if not sim_world.road_tiles_changed.is_connected(_on_road_tiles_changed):
		sim_world.road_tiles_changed.connect(_on_road_tiles_changed)


func get_furniture() -> RoadFurniture:
	return _furniture


func rebuild_all() -> void:
	if sim_world == null:
		return
	var cx_count: int = sim_world.terrain.get_chunk_count_x()
	var cy_count: int = sim_world.terrain.get_chunk_count_y()
	for cy: int in range(cy_count):
		for cx: int in range(cx_count):
			_rebuild_chunk(Vector2i(cx, cy))
	if _furniture != null:
		_furniture.setup(sim_world)


func get_active_chunk_count() -> int:
	return _chunk_nodes.size()


func _on_road_tiles_changed(tiles: Array[Vector2i]) -> void:
	var dirty_chunks: Dictionary = {}
	var cs: int = sim_world.terrain.chunk_size
	for t: Vector2i in tiles:
		for d: Vector2i in [Vector2i.ZERO, Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			var nt: Vector2i = t + d
			if sim_world.terrain.in_tile_bounds(nt.x, nt.y):
				dirty_chunks[Vector2i(nt.x / cs, nt.y / cs)] = true
	for chunk_coord: Variant in dirty_chunks.keys():
		_rebuild_chunk(chunk_coord as Vector2i)
	if _furniture != null:
		_furniture.rebuild()


func _rebuild_chunk(chunk_coord: Vector2i) -> void:
	var cs: int = sim_world.terrain.chunk_size
	var start_x: int = chunk_coord.x * cs
	var start_y: int = chunk_coord.y * cs
	var end_x: int = mini(sim_world.width, start_x + cs)
	var end_y: int = mini(sim_world.height, start_y + cs)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_any: bool = false
	var ts: float = sim_world.terrain.tile_size

	for ty: int in range(start_y, end_y):
		for tx: int in range(start_x, end_x):
			var t: Vector2i = Vector2i(tx, ty)
			if not sim_world.road_graph.has_road(t):
				continue
			has_any = true
			_emit_road_tile(st, t, ts)

	if not has_any:
		if _chunk_nodes.has(chunk_coord):
			(_chunk_nodes[chunk_coord] as MeshInstance3D).queue_free()
			_chunk_nodes.erase(chunk_coord)
		return

	st.generate_normals()
	var mesh_inst: MeshInstance3D = _chunk_nodes.get(chunk_coord) as MeshInstance3D
	if mesh_inst == null:
		mesh_inst = MeshInstance3D.new()
		mesh_inst.name = "RoadChunk_%d_%d" % [chunk_coord.x, chunk_coord.y]
		mesh_inst.material_override = _road_material
		add_child(mesh_inst)
		_chunk_nodes[chunk_coord] = mesh_inst
	mesh_inst.mesh = st.commit()


func _emit_road_tile(st: SurfaceTool, t: Vector2i, ts: float) -> void:
	var r_type: String = sim_world.road_graph.get_road_type(t)
	var mask: int = sim_world.road_graph.get_neighbor_mask(t)
	var deg: int = (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1) + ((mask >> 3) & 1)
	var is_bridge: bool = sim_world.terrain.is_water_tile(t.x, t.y)
	var sea: float = sim_world.terrain.sea_level

	var asphalt_c: Color = Color(0.28, 0.27, 0.255, 0.0) if r_type != "street" else Color(0.31, 0.30, 0.285, 0.0)
	var walk_c: Color = Color(0.58, 0.56, 0.53, 0.35)
	var mark_c: Color = Color(0.86, 0.84, 0.78, 0.70)
	var yellow_c: Color = Color(0.82, 0.66, 0.22, 0.70)
	var median_c: Color = Color(0.29, 0.37, 0.16, 0.96)
	var bridge_c: Color = Color(0.52, 0.51, 0.48, 0.96)

	var x0: float = float(t.x) * ts
	var z0: float = float(t.y) * ts
	var cx: float = x0 + ts * 0.5
	var cz: float = z0 + ts * 0.5
	var half_road: float = ts * (0.40 if r_type == "avenue" else (0.34 if r_type == "road" else 0.30))
	var half_walk: float = ts * 0.50

	# Sidewalk/base slab conforms to terrain corner heights (or bridge deck).
	_add_sloped_rect(st, t, cx, cz, half_walk, half_walk, 0.14, is_bridge, walk_c)
	# Bridge railings & piers over water
	if is_bridge:
		_emit_bridge_structure(st, cx, cz, ts, sea, mask, bridge_c)

	# Asphalt hub + connected arms
	var asphalt_off: float = 0.20
	_add_sloped_rect(st, t, cx, cz, half_road, half_road, asphalt_off, is_bridge, asphalt_c)
	if (mask & 1) != 0: # N (-Z)
		_add_sloped_rect(st, t, cx, cz - (half_road + ts * 0.5) * 0.5, half_road, (ts * 0.5 - half_road) * 0.5 + 0.05, asphalt_off, is_bridge, asphalt_c)
	if (mask & 2) != 0: # E (+X)
		_add_sloped_rect(st, t, cx + (half_road + ts * 0.5) * 0.5, cz, (ts * 0.5 - half_road) * 0.5 + 0.05, half_road, asphalt_off, is_bridge, asphalt_c)
	if (mask & 4) != 0: # S (+Z)
		_add_sloped_rect(st, t, cx, cz + (half_road + ts * 0.5) * 0.5, half_road, (ts * 0.5 - half_road) * 0.5 + 0.05, asphalt_off, is_bridge, asphalt_c)
	if (mask & 8) != 0: # W (-X)
		_add_sloped_rect(st, t, cx - (half_road + ts * 0.5) * 0.5, cz, (ts * 0.5 - half_road) * 0.5 + 0.05, half_road, asphalt_off, is_bridge, asphalt_c)

	# Dead-end turning circle / cul-de-sac hub
	if deg == 1:
		_add_disc(st, cx, _sample_y(t, cx, cz, is_bridge) + asphalt_off + 0.01, cz, ts * 0.44, 12, asphalt_c)
		_add_disc(st, cx, _sample_y(t, cx, cz, is_bridge) + asphalt_off + 0.06, cz, ts * 0.14, 10, median_c)

	# Lane markings, planted avenue median, zebra crossings, and stop lines.
	var mark_off: float = 0.235
	var straight_ew: bool = (mask == 10)
	var straight_ns: bool = (mask == 5)
	if r_type == "road" and straight_ew:
		_add_sloped_rect(st, t, cx - 1.5, cz, 0.9, 0.09, mark_off, is_bridge, mark_c)
		_add_sloped_rect(st, t, cx + 1.5, cz, 0.9, 0.09, mark_off, is_bridge, mark_c)
	elif r_type == "road" and straight_ns:
		_add_sloped_rect(st, t, cx, cz - 1.5, 0.09, 0.9, mark_off, is_bridge, mark_c)
		_add_sloped_rect(st, t, cx, cz + 1.5, 0.09, 0.9, mark_off, is_bridge, mark_c)
	elif r_type == "avenue" and straight_ew:
		_add_sloped_rect(st, t, cx, cz, ts * 0.49, 0.42, 0.28, is_bridge, median_c)
		_add_sloped_rect(st, t, cx, cz - 1.75, 0.85, 0.07, mark_off, is_bridge, mark_c)
		_add_sloped_rect(st, t, cx, cz + 1.75, 0.85, 0.07, mark_off, is_bridge, mark_c)
	elif r_type == "avenue" and straight_ns:
		_add_sloped_rect(st, t, cx, cz, 0.42, ts * 0.49, 0.28, is_bridge, median_c)
		_add_sloped_rect(st, t, cx - 1.75, cz, 0.07, 0.85, mark_off, is_bridge, mark_c)
		_add_sloped_rect(st, t, cx + 1.75, cz, 0.07, 0.85, mark_off, is_bridge, mark_c)
	elif r_type == "avenue" and deg >= 3:
		_add_sloped_rect(st, t, cx, cz, half_road * 0.35, 0.08, mark_off, is_bridge, yellow_c)

	# Zebra crossings & stop lines on T and 4-way intersections
	if deg >= 3:
		for dir_bit: int in [1, 2, 4, 8]:
			if (mask & dir_bit) == 0:
				continue
			for s_i: int in range(-2, 3):
				var off_s: float = float(s_i) * 0.80
				if dir_bit == 1:
					_add_sloped_rect(st, t, cx + off_s, cz - half_road - 0.55, 0.20, 0.45, mark_off, is_bridge, mark_c)
				elif dir_bit == 4:
					_add_sloped_rect(st, t, cx + off_s, cz + half_road + 0.55, 0.20, 0.45, mark_off, is_bridge, mark_c)
				elif dir_bit == 2:
					_add_sloped_rect(st, t, cx + half_road + 0.55, cz + off_s, 0.45, 0.20, mark_off, is_bridge, mark_c)
				else:
					_add_sloped_rect(st, t, cx - half_road - 0.55, cz + off_s, 0.45, 0.20, mark_off, is_bridge, mark_c)
			# Crisp stop bar behind zebra crossing
			if dir_bit == 1:
				_add_sloped_rect(st, t, cx + half_road * 0.45, cz - half_road - 1.15, half_road * 0.45, 0.11, mark_off, is_bridge, mark_c)
			elif dir_bit == 4:
				_add_sloped_rect(st, t, cx - half_road * 0.45, cz + half_road + 1.15, half_road * 0.45, 0.11, mark_off, is_bridge, mark_c)
			elif dir_bit == 2:
				_add_sloped_rect(st, t, cx + half_road + 1.15, cz + half_road * 0.45, 0.11, half_road * 0.45, mark_off, is_bridge, mark_c)
			else:
				_add_sloped_rect(st, t, cx - half_road - 1.15, cz - half_road * 0.45, 0.11, half_road * 0.45, mark_off, is_bridge, mark_c)


func _emit_bridge_structure(st: SurfaceTool, cx: float, cz: float, ts: float, sea: float, mask: int, col: Color) -> void:
	var deck_y: float = sea + 2.8
	var bed_y: float = sea - 8.0
	var hw: float = ts * 0.5
	# Side parapets/railings along open edges
	if (mask & 1) == 0:
		_emit_box(st, Vector3(cx, deck_y + 0.65, cz - hw + 0.18), Vector3(ts, 1.1, 0.28), col)
	if (mask & 4) == 0:
		_emit_box(st, Vector3(cx, deck_y + 0.65, cz + hw - 0.18), Vector3(ts, 1.1, 0.28), col)
	if (mask & 2) == 0:
		_emit_box(st, Vector3(cx + hw - 0.18, deck_y + 0.65, cz), Vector3(0.28, 1.1, ts), col)
	if (mask & 8) == 0:
		_emit_box(st, Vector3(cx - hw + 0.18, deck_y + 0.65, cz), Vector3(0.28, 1.1, ts), col)
	# Under-deck thickness + twin concrete support piers into seabed
	_emit_box(st, Vector3(cx, deck_y - 0.35, cz), Vector3(ts, 0.9, ts), col.darkened(0.14))
	_emit_box(st, Vector3(cx - 2.2, (deck_y + bed_y) * 0.5, cz), Vector3(0.95, deck_y - bed_y, 0.95), col.darkened(0.22))
	_emit_box(st, Vector3(cx + 2.2, (deck_y + bed_y) * 0.5, cz), Vector3(0.95, deck_y - bed_y, 0.95), col.darkened(0.22))


func _sample_y(t: Vector2i, wx: float, wz: float, is_bridge: bool) -> float:
	if is_bridge:
		return sim_world.terrain.sea_level + 2.8
	var ts: float = sim_world.terrain.tile_size
	var u: float = clampf(wx / ts - float(t.x), 0.0, 1.0)
	var v: float = clampf(wz / ts - float(t.y), 0.0, 1.0)
	var h00: float = sim_world.terrain.get_corner_height(t.x, t.y)
	var h10: float = sim_world.terrain.get_corner_height(t.x + 1, t.y)
	var h01: float = sim_world.terrain.get_corner_height(t.x, t.y + 1)
	var h11: float = sim_world.terrain.get_corner_height(t.x + 1, t.y + 1)
	var hy: float = lerpf(lerpf(h00, h10, u), lerpf(h01, h11, u), v)
	return maxf(hy, sim_world.terrain.sea_level)


func _add_sloped_rect(st: SurfaceTool, t: Vector2i, cx: float, cz: float, hx: float, hz: float, y_off: float, is_bridge: bool, col: Color) -> void:
	var p0: Vector3 = Vector3(cx - hx, _sample_y(t, cx - hx, cz - hz, is_bridge) + y_off, cz - hz)
	var p1: Vector3 = Vector3(cx + hx, _sample_y(t, cx + hx, cz - hz, is_bridge) + y_off, cz - hz)
	var p2: Vector3 = Vector3(cx + hx, _sample_y(t, cx + hx, cz + hz, is_bridge) + y_off, cz + hz)
	var p3: Vector3 = Vector3(cx - hx, _sample_y(t, cx - hx, cz + hz, is_bridge) + y_off, cz + hz)
	st.set_color(col); st.add_vertex(p0)
	st.set_color(col); st.add_vertex(p1)
	st.set_color(col); st.add_vertex(p2)
	st.set_color(col); st.add_vertex(p0)
	st.set_color(col); st.add_vertex(p2)
	st.set_color(col); st.add_vertex(p3)


func _add_disc(st: SurfaceTool, cx: float, y: float, cz: float, rad: float, segs: int, col: Color) -> void:
	var center: Vector3 = Vector3(cx, y, cz)
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		st.set_color(col); st.add_vertex(center)
		st.set_color(col); st.add_vertex(Vector3(cx + cos(a0) * rad, y, cz + sin(a0) * rad))
		st.set_color(col); st.add_vertex(Vector3(cx + cos(a1) * rad, y, cz + sin(a1) * rad))


func _emit_box(st: SurfaceTool, center: Vector3, sz: Vector3, col: Color) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var p: Array[Vector3] = [
		center + Vector3(-hx, -hy, -hz), center + Vector3(hx, -hy, -hz),
		center + Vector3(hx, -hy, hz), center + Vector3(-hx, -hy, hz),
		center + Vector3(-hx, hy, -hz), center + Vector3(hx, hy, -hz),
		center + Vector3(hx, hy, hz), center + Vector3(-hx, hy, hz),
	]
	for face: Array in [[4, 5, 6, 7], [3, 2, 6, 7], [1, 0, 4, 5], [2, 1, 5, 6], [0, 3, 7, 4]]:
		st.set_color(col); st.add_vertex(p[face[0]])
		st.set_color(col); st.add_vertex(p[face[1]])
		st.set_color(col); st.add_vertex(p[face[2]])
		st.set_color(col); st.add_vertex(p[face[0]])
		st.set_color(col); st.add_vertex(p[face[2]])
		st.set_color(col); st.add_vertex(p[face[3]])
