class_name ZoneOverlay
extends Node3D
## Zoning guide shown only while a planning tool or the Zones view is active: light lot fill, clean outline, and an arrow toward the lot's road.

const LIFT: float = 0.22

var sim_world: SimWorld
var _chunk_nodes: Dictionary = {}
var _zone_material: StandardMaterial3D
var _unpowered_tiles: Dictionary = {} # Vector2i -> true
var _dirty_chunks: Dictionary = {}
var _marks_stale: bool = false # the no-power marks are only worked out again when somebody looks
var _tool_active: bool = false
var _view_active: bool = false


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	if _zone_material == null:
		_zone_material = StandardMaterial3D.new()
		_zone_material.vertex_color_use_as_albedo = true
		_zone_material.vertex_color_is_srgb = true
		_zone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_zone_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_zone_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for node_v: Variant in _chunk_nodes.values():
		(node_v as MeshInstance3D).queue_free()
	_chunk_nodes.clear()
	_unpowered_tiles.clear()
	sim_world.zones_changed.connect(_on_zones_changed)
	sim_world.utilities_changed.connect(_on_everything_changed)
	sim_world.road_tiles_changed.connect(func(_tiles: Array[Vector2i]) -> void: _on_everything_changed())
	_on_everything_changed()
	_apply_visibility()


## Tool modes that need to see zoning: roads, zones, bulldozing and utilities (to spot land without power).
func set_tool_mode(mode: ToolState.Mode) -> void:
	_tool_active = mode == ToolState.Mode.ROAD or mode == ToolState.Mode.ZONE or mode == ToolState.Mode.BULLDOZE or mode == ToolState.Mode.UTILITY
	_apply_visibility()


func set_view_active(active: bool) -> void:
	_view_active = active
	# The lots are the whole picture in the Zones view, so they are painted stronger than under a tool.
	if _zone_material != null:
		_zone_material.albedo_color.a = 2.4 if active else 1.0
	_apply_visibility()


func is_showing() -> bool:
	return _tool_active or _view_active


func is_tile_marked_no_power(tx: int, ty: int) -> bool:
	_update_marks()
	return _unpowered_tiles.has(Vector2i(tx, ty))


func _apply_visibility() -> void:
	visible = is_showing()
	if visible:
		_flush_dirty()


func _process(_delta: float) -> void:
	if visible and not _dirty_chunks.is_empty():
		_flush_dirty()


func _flush_dirty() -> void:
	if sim_world == null:
		return
	_update_marks()
	for cc_v: Variant in _dirty_chunks.keys():
		_rebuild_chunk(cc_v as Vector2i)
	_dirty_chunks.clear()


func _on_everything_changed() -> void:
	_marks_stale = true
	_mark_chunks(Rect2i(0, 0, sim_world.width, sim_world.height))


func _update_marks() -> void:
	if _marks_stale:
		_marks_stale = false
		_refresh_power_marks(Rect2i(0, 0, sim_world.width, sim_world.height))


func _on_zones_changed(rect: Rect2i) -> void:
	if not _marks_stale:
		_refresh_power_marks(rect)
	_mark_chunks(rect)


func _mark_chunks(rect: Rect2i) -> void:
	var cs: int = sim_world.terrain.chunk_size
	# Grow by the largest lot so lots starting in a neighbouring chunk are redrawn too.
	var area: Rect2i = rect.grow(4).intersection(Rect2i(0, 0, sim_world.width, sim_world.height))
	if not area.has_area():
		return
	for cy: int in range(area.position.y / cs, (area.end.y - 1) / cs + 1):
		for cx: int in range(area.position.x / cs, (area.end.x - 1) / cs + 1):
			_dirty_chunks[Vector2i(cx, cy)] = true


func _refresh_power_marks(rect: Rect2i) -> void:
	var zones: PackedByteArray = sim_world.zone_layer.raw_bytes()
	var w: int = sim_world.width
	for ty: int in range(rect.position.y, mini(rect.end.y, sim_world.height)):
		for tx: int in range(rect.position.x, mini(rect.end.x, w)):
			if zones[ty * w + tx] == Zones.Type.NONE:
				if not _unpowered_tiles.is_empty():
					_unpowered_tiles.erase(Vector2i(tx, ty))
			elif int(sim_world.utilities.power_layer.get_value(tx, ty)) == 0:
				_unpowered_tiles[Vector2i(tx, ty)] = true
			else:
				_unpowered_tiles.erase(Vector2i(tx, ty))


func _rebuild_chunk(chunk_coord: Vector2i) -> void:
	var cs: int = sim_world.terrain.chunk_size
	var w: int = sim_world.width
	var zones: PackedByteArray = sim_world.zone_layer.raw_bytes()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_any: bool = false
	for ty: int in range(chunk_coord.y * cs, mini(sim_world.height, (chunk_coord.y + 1) * cs)):
		for tx: int in range(chunk_coord.x * cs, mini(w, (chunk_coord.x + 1) * cs)):
			var z: int = zones[ty * w + tx]
			if z == Zones.Type.NONE:
				continue
			var lot_id: int = sim_world.lot_subdivider.tile_to_lot[ty * w + tx]
			var fill: Color = _zone_color(z)
			fill.a = 0.30 if lot_id >= 0 else (0.21 if sim_world.lot_subdivider.tile_to_yard[ty * w + tx] >= 0 else 0.13)
			if _unpowered_tiles.has(Vector2i(tx, ty)):
				fill = fill.lerp(Color(0.92, 0.22, 0.16, 0.42), 0.6)
			has_any = true
			_add_ground_quad(st, float(tx), float(ty), float(tx + 1), float(ty + 1), fill)
			if lot_id < 0:
				continue
			var lot: Dictionary = sim_world.lot_subdivider.lots[lot_id] as Dictionary
			if (lot["origin"] as Vector2i) == Vector2i(tx, ty):
				_add_lot_outline(st, lot, _zone_color(z))

	var mesh_inst: MeshInstance3D = _chunk_nodes.get(chunk_coord) as MeshInstance3D
	if not has_any:
		if mesh_inst != null:
			mesh_inst.queue_free()
			_chunk_nodes.erase(chunk_coord)
		return
	if mesh_inst == null:
		mesh_inst = MeshInstance3D.new()
		mesh_inst.name = "ZoneChunk_%d_%d" % [chunk_coord.x, chunk_coord.y]
		mesh_inst.material_override = _zone_material
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh_inst)
		_chunk_nodes[chunk_coord] = mesh_inst
	mesh_inst.mesh = st.commit()


func _add_lot_outline(st: SurfaceTool, lot: Dictionary, base: Color) -> void:
	var o: Vector2i = lot["origin"] as Vector2i
	var s: Vector2i = lot["size"] as Vector2i
	var line: Color = Color(base.r, base.g, base.b, 0.95).lightened(0.35)
	var x0: float = float(o.x) + 0.05
	var y0: float = float(o.y) + 0.05
	var x1: float = float(o.x + s.x) - 0.05
	var y1: float = float(o.y + s.y) - 0.05
	var t: float = 0.05
	# Edges are split per tile so the outline follows the terrain.
	for i: int in range(s.x):
		var a: float = maxf(x0, float(o.x + i))
		var b: float = minf(x1, float(o.x + i + 1))
		_add_ground_quad(st, a, y0, b, y0 + t, line)
		_add_ground_quad(st, a, y1 - t, b, y1, line)
	for i: int in range(s.y):
		var a: float = maxf(y0, float(o.y + i))
		var b: float = minf(y1, float(o.y + i + 1))
		_add_ground_quad(st, x0, a, x0 + t, b, line)
		_add_ground_quad(st, x1 - t, a, x1, b, line)
	if int(lot["building_id"]) >= 0:
		return
	var f: Vector2 = Vector2(lot["facing"] as Vector2i)
	var side: Vector2 = Vector2(-f.y, f.x)
	var centre: Vector2 = Vector2(o) + Vector2(s) * 0.5
	var tip: Vector2 = centre + f * (absf(f.x) * float(s.x) + absf(f.y) * float(s.y)) * 0.5 - f * 0.18
	st.set_color(line)
	for p: Vector2 in [tip, tip - f * 0.28 + side * 0.22, tip - f * 0.28 - side * 0.22]:
		st.add_vertex(_ground_point(p.x, p.y, 0.05))


func _add_ground_quad(st: SurfaceTool, x0: float, y0: float, x1: float, y1: float, col: Color) -> void:
	var lift: float = 0.04 if col.a > 0.9 else 0.0
	var a: Vector3 = _ground_point(x0, y0, lift)
	var b: Vector3 = _ground_point(x1, y0, lift)
	var c: Vector3 = _ground_point(x1, y1, lift)
	var d: Vector3 = _ground_point(x0, y1, lift)
	st.set_color(col)
	for p: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(p)


## Tile-space point projected onto the terrain surface.
func _ground_point(x: float, y: float, extra: float) -> Vector3:
	var t: TerrainMap = sim_world.terrain
	var cx: int = clampi(floori(x), 0, t.width - 1)
	var cy: int = clampi(floori(y), 0, t.height - 1)
	var fx: float = x - float(cx)
	var fy: float = y - float(cy)
	var top: float = lerpf(t.get_corner_height(cx, cy), t.get_corner_height(cx + 1, cy), fx)
	var bottom: float = lerpf(t.get_corner_height(cx, cy + 1), t.get_corner_height(cx + 1, cy + 1), fx)
	return Vector3(x * t.tile_size, maxf(lerpf(top, bottom, fy), t.sea_level) + LIFT + extra, y * t.tile_size)


func _zone_color(z: int) -> Color:
	var shade: float = 0.10 * float(Zones.density_of(z))
	match Zones.category_of(z):
		Zones.Category.RESIDENTIAL:
			return Color(0.36 - shade, 0.72 - shade, 0.34 - shade)
		Zones.Category.COMMERCIAL:
			return Color(0.32 - shade, 0.58 - shade, 0.88 - shade)
		Zones.Category.INDUSTRIAL:
			return Color(0.92 - shade, 0.76 - shade, 0.28 - shade * 0.5)
		_:
			return Color(1.0, 1.0, 1.0)
