class_name ZoneOverlay
extends Node3D
## Draws clean lot outlines, light translucent fills, and facing arrows ONLY while zoning/road/bulldoze or Zones view is active.

var sim_world: SimWorld
var _chunk_nodes: Dictionary = {}
var _zone_material: StandardMaterial3D
var _unpowered_tiles: Dictionary = {} # Vector2i -> true
var _overlay_active: bool = false


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	if _zone_material == null:
		_zone_material = StandardMaterial3D.new()
		_zone_material.vertex_color_use_as_albedo = true
		_zone_material.vertex_color_is_srgb = true
		_zone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_zone_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_zone_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not sim_world.zones_changed.is_connected(_on_zones_changed):
		sim_world.zones_changed.connect(_on_zones_changed)
	if not sim_world.utilities_changed.is_connected(_rebuild_all_chunks):
		sim_world.utilities_changed.connect(_rebuild_all_chunks)
	visible = _overlay_active
	_rebuild_all_chunks()


func set_overlay_visible(flag: bool) -> void:
	_overlay_active = flag
	visible = flag


func is_tile_marked_no_power(tx: int, ty: int) -> bool:
	return _unpowered_tiles.has(Vector2i(tx, ty))


func _rebuild_all_chunks() -> void:
	if sim_world == null:
		return
	var cx_count: int = sim_world.terrain.get_chunk_count_x()
	var cy_count: int = sim_world.terrain.get_chunk_count_y()
	for cy: int in range(cy_count):
		for cx: int in range(cx_count):
			var cc: Vector2i = Vector2i(cx, cy)
			if _chunk_nodes.has(cc) or _chunk_has_zoned(cc):
				_rebuild_chunk(cc)


func _chunk_has_zoned(chunk_coord: Vector2i) -> bool:
	var cs: int = sim_world.terrain.chunk_size
	var start_x: int = chunk_coord.x * cs
	var start_y: int = chunk_coord.y * cs
	var end_x: int = mini(sim_world.width, start_x + cs)
	var end_y: int = mini(sim_world.height, start_y + cs)
	var z_bytes: PackedByteArray = sim_world.zone_layer.raw_bytes()
	for ty: int in range(start_y, end_y):
		var row_off: int = ty * sim_world.width
		for tx: int in range(start_x, end_x):
			if z_bytes[row_off + tx] != Zones.Type.NONE:
				return true
	return false


func _on_zones_changed(rect: Rect2i) -> void:
	var cs: int = sim_world.terrain.chunk_size
	var min_cx: int = maxi(0, rect.position.x / cs)
	var max_cx: int = mini(sim_world.terrain.get_chunk_count_x() - 1, maxi(0, rect.end.x - 1) / cs)
	var min_cy: int = maxi(0, rect.position.y / cs)
	var max_cy: int = mini(sim_world.terrain.get_chunk_count_y() - 1, maxi(0, rect.end.y - 1) / cs)
	for cy: int in range(min_cy, max_cy + 1):
		for cx: int in range(min_cx, max_cx + 1):
			_rebuild_chunk(Vector2i(cx, cy))


func _rebuild_chunk(chunk_coord: Vector2i) -> void:
	var cs: int = sim_world.terrain.chunk_size
	var start_x: int = chunk_coord.x * cs
	var start_y: int = chunk_coord.y * cs
	var end_x: int = mini(sim_world.width, start_x + cs)
	var end_y: int = mini(sim_world.height, start_y + cs)
	var ts: float = sim_world.terrain.tile_size
	var half: float = ts * 0.48

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_any: bool = false
	var no_power_border: Color = Color(0.95, 0.22, 0.18, 0.85)

	for ty: int in range(start_y, end_y):
		for tx: int in range(start_x, end_x):
			var tile: Vector2i = Vector2i(tx, ty)
			var z: int = int(sim_world.zone_layer.get_value(tx, ty))
			if z == Zones.Type.NONE:
				_unpowered_tiles.erase(tile)
				continue
			var unpowered: bool = int(sim_world.utilities.power_layer.get_value(tx, ty)) == 0
			if unpowered:
				_unpowered_tiles[tile] = true
			else:
				_unpowered_tiles.erase(tile)
			# Always draw soft fill + crisp outline on empty zoned lots; skip under built buildings.
			var built: bool = sim_world.tile_to_building[ty * sim_world.width + tx] >= 0
			if built:
				continue
			has_any = true
			var base_col: Color = _zone_color(z)
			var c: Vector3 = sim_world.terrain.tile_to_world(tx, ty)
			c.y = maxf(c.y, sim_world.terrain.sea_level) + 0.14
			_add_quad(st, c, half, Color(base_col.r, base_col.g, base_col.b, 0.24))
			var edge_col: Color = no_power_border if unpowered else Color(base_col.r, base_col.g, base_col.b, 0.82)
			_add_border(st, c + Vector3(0.0, 0.02, 0.0), half, 0.28, edge_col)
			# Small arrow pointing toward the adjacent lot's road frontage
			var lot: Dictionary = sim_world.lot_subdivider.get_lot_at(tx, ty)
			if not lot.is_empty():
				var fdir: Vector2i = lot.get("facing", Vector2i.ZERO) as Vector2i
				if fdir != Vector2i.ZERO:
					_add_arrow(st, c + Vector3(0.0, 0.03, 0.0), fdir, edge_col)

	if not has_any:
		if _chunk_nodes.has(chunk_coord):
			(_chunk_nodes[chunk_coord] as MeshInstance3D).queue_free()
			_chunk_nodes.erase(chunk_coord)
		return

	var mesh_inst: MeshInstance3D = _chunk_nodes.get(chunk_coord) as MeshInstance3D
	if mesh_inst == null:
		mesh_inst = MeshInstance3D.new()
		mesh_inst.name = "ZoneChunk_%d_%d" % [chunk_coord.x, chunk_coord.y]
		mesh_inst.material_override = _zone_material
		add_child(mesh_inst)
		_chunk_nodes[chunk_coord] = mesh_inst
	mesh_inst.mesh = st.commit()


func _add_quad(st: SurfaceTool, c: Vector3, half: float, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(Vector3(c.x - half, c.y, c.z - half))
	st.add_vertex(Vector3(c.x + half, c.y, c.z - half))
	st.add_vertex(Vector3(c.x + half, c.y, c.z + half))
	st.add_vertex(Vector3(c.x - half, c.y, c.z - half))
	st.add_vertex(Vector3(c.x + half, c.y, c.z + half))
	st.add_vertex(Vector3(c.x - half, c.y, c.z + half))


func _add_border(st: SurfaceTool, c: Vector3, half: float, thick: float, col: Color) -> void:
	var inn: float = half - thick
	_add_rect(st, c.x - half, c.x + half, c.z - half, c.z - inn, c.y, col)
	_add_rect(st, c.x - half, c.x + half, c.z + inn, c.z + half, c.y, col)
	_add_rect(st, c.x - half, c.x - inn, c.z - inn, c.z + inn, c.y, col)
	_add_rect(st, c.x + inn, c.x + half, c.z - inn, c.z + inn, c.y, col)


func _add_rect(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y: float, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(Vector3(x0, y, z0)); st.add_vertex(Vector3(x1, y, z0)); st.add_vertex(Vector3(x1, y, z1))
	st.add_vertex(Vector3(x0, y, z0)); st.add_vertex(Vector3(x1, y, z1)); st.add_vertex(Vector3(x0, y, z1))


func _add_arrow(st: SurfaceTool, c: Vector3, fdir: Vector2i, col: Color) -> void:
	var f: Vector3 = Vector3(float(fdir.x), 0.0, float(fdir.y)).normalized()
	var r: Vector3 = Vector3(-f.z, 0.0, f.x)
	st.set_color(col)
	st.add_vertex(c + f * 1.4)
	st.add_vertex(c - f * 0.6 + r * 0.9)
	st.add_vertex(c - f * 0.6 - r * 0.9)


func _zone_color(z: int) -> Color:
	var cat: Zones.Category = Zones.category_of(z)
	var den: Zones.Density = Zones.density_of(z)
	var shade: float = 0.50 + 0.16 * float(den)
	match cat:
		Zones.Category.RESIDENTIAL:
			return Color(0.18, shade, 0.24, 0.85)
		Zones.Category.COMMERCIAL:
			return Color(0.18, 0.42, shade, 0.85)
		Zones.Category.INDUSTRIAL:
			return Color(shade, shade * 0.82, 0.14, 0.85)
		_:
			return Color(0.9, 0.9, 0.9, 0.5)
