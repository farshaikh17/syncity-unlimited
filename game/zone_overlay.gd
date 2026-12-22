class_name ZoneOverlay
extends Node3D
## Renders per-chunk translucent colored overlays on zoned tiles and red No Power indicators.

var sim_world: SimWorld
var _chunk_nodes: Dictionary = {}
var _zone_material: StandardMaterial3D
var _unpowered_tiles: Dictionary = {} # Vector2i -> true


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_zone_material = StandardMaterial3D.new()
	_zone_material.vertex_color_use_as_albedo = true
	_zone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_zone_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sim_world.zones_changed.connect(_on_zones_changed)
	sim_world.utilities_changed.connect(_rebuild_all_chunks)
	_rebuild_all_chunks()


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
	var half: float = sim_world.terrain.tile_size * 0.46
	var inner_half: float = sim_world.terrain.tile_size * 0.28

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_any: bool = false
	var no_power_col: Color = Color(0.95, 0.14, 0.14, 0.68)

	for ty: int in range(start_y, end_y):
		for tx: int in range(start_x, end_x):
			var tile: Vector2i = Vector2i(tx, ty)
			var z: int = int(sim_world.zone_layer.get_value(tx, ty))
			if z == Zones.Type.NONE:
				_unpowered_tiles.erase(tile)
				continue
			has_any = true
			var col: Color = _zone_color(z)
			var c: Vector3 = sim_world.terrain.tile_to_world(tx, ty)
			c.y = maxf(c.y, sim_world.terrain.sea_level) + 0.05
			_add_quad(st, c, half, col)
			if int(sim_world.utilities.power_layer.get_value(tx, ty)) == 0:
				_unpowered_tiles[tile] = true
				_add_quad(st, Vector3(c.x, c.y + 0.03, c.z), inner_half, no_power_col)
			else:
				_unpowered_tiles.erase(tile)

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


func _zone_color(z: int) -> Color:
	var cat: Zones.Category = Zones.category_of(z)
	var den: Zones.Density = Zones.density_of(z)
	var shade: float = 0.45 + 0.2 * float(den)
	match cat:
		Zones.Category.RESIDENTIAL:
			return Color(0.15, shade, 0.2, 0.45)
		Zones.Category.COMMERCIAL:
			return Color(0.15, 0.35, shade, 0.45)
		Zones.Category.INDUSTRIAL:
			return Color(shade, shade * 0.85, 0.1, 0.45)
		_:
			return Color(1.0, 1.0, 1.0, 0.2)
