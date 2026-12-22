class_name RoadMeshBuilder
extends Node3D
## Builds and updates per-chunk 3D road meshes when road tiles change.

var sim_world: SimWorld
var _chunk_nodes: Dictionary = {}
var _road_material: StandardMaterial3D


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_road_material = StandardMaterial3D.new()
	_road_material.vertex_color_use_as_albedo = true
	_road_material.vertex_color_is_srgb = true
	_road_material.roughness = 0.88
	sim_world.road_tiles_changed.connect(_on_road_tiles_changed)


func rebuild_all() -> void:
	if sim_world == null:
		return
	var cx_count: int = sim_world.terrain.get_chunk_count_x()
	var cy_count: int = sim_world.terrain.get_chunk_count_y()
	for cy: int in range(cy_count):
		for cx: int in range(cx_count):
			_rebuild_chunk(Vector2i(cx, cy))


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
			var r_type: String = sim_world.road_graph.get_road_type(t)
			var def: Dictionary = sim_world.road_graph.get_road_def(r_type)
			var half_w: float = ts * float(def.get("width_ratio", 0.6)) * 0.5
			var col: Color = _road_color(r_type)
			var mask: int = sim_world.road_graph.get_neighbor_mask(t)
			var center: Vector3 = sim_world.terrain.tile_to_world(tx, ty)
			center.y = maxf(center.y, sim_world.terrain.sea_level) + 0.08
			_add_quad(st, center, half_w, half_w, col)
			if (mask & 1) != 0:
				_add_quad(st, center + Vector3(0.0, 0.0, -ts * 0.25 - half_w * 0.5), half_w, ts * 0.25, col)
			if (mask & 2) != 0:
				_add_quad(st, center + Vector3(ts * 0.25 + half_w * 0.5, 0.0, 0.0), ts * 0.25, half_w, col)
			if (mask & 4) != 0:
				_add_quad(st, center + Vector3(0.0, 0.0, ts * 0.25 + half_w * 0.5), half_w, ts * 0.25, col)
			if (mask & 8) != 0:
				_add_quad(st, center + Vector3(-ts * 0.25 - half_w * 0.5, 0.0, 0.0), ts * 0.25, half_w, col)

	if not has_any:
		if _chunk_nodes.has(chunk_coord):
			var old: MeshInstance3D = _chunk_nodes[chunk_coord] as MeshInstance3D
			old.queue_free()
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


func _add_quad(st: SurfaceTool, c: Vector3, hx: float, hz: float, col: Color) -> void:
	var p0: Vector3 = Vector3(c.x - hx, c.y, c.z - hz)
	var p1: Vector3 = Vector3(c.x + hx, c.y, c.z - hz)
	var p2: Vector3 = Vector3(c.x + hx, c.y, c.z + hz)
	var p3: Vector3 = Vector3(c.x - hx, c.y, c.z + hz)
	st.set_color(col)
	st.add_vertex(p0)
	st.add_vertex(p1)
	st.add_vertex(p2)
	st.add_vertex(p0)
	st.add_vertex(p2)
	st.add_vertex(p3)


func _road_color(road_type: String) -> Color:
	match road_type:
		"avenue":
			return Color(0.18, 0.20, 0.24)
		"road":
			return Color(0.24, 0.25, 0.28)
		_:
			return Color(0.32, 0.33, 0.35)
