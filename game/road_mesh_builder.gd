class_name RoadMeshBuilder
extends Node3D
## Builds terrain-following PBR road chunks with sidewalks, kerbs, medians, zebra crossings, markings, bridges, and street furniture.

var sim_world: SimWorld
var _chunk_nodes: Dictionary = {}
var _road_material: ShaderMaterial
var _furniture: RoadFurniture
var _broken: Dictionary = {}
## What the middle of a reshaped road looks like.
const MIDDLE_COLORS: Dictionary = {
	"park": Color(0.34, 0.48, 0.22, 1.0), "trees": Color(0.28, 0.41, 0.19, 1.0), "cycle": Color(0.20, 0.52, 0.46, 1.0),
	"pavement": Color(0.64, 0.605, 0.55, 0.35), "parking": Color(0.19, 0.20, 0.22, 0.0),
}
## Gravel bed of a railway down the middle of a road.
const BALLAST: Color = Color(0.36, 0.33, 0.30, 1.0)
const ASPHALT: Dictionary = {
	"street": Color(0.326, 0.332, 0.348, 0.0), "road": Color(0.292, 0.298, 0.313, 0.0),
	"avenue": Color(0.264, 0.270, 0.285, 0.0), "highway": Color(0.238, 0.242, 0.255, 0.0),
	"boulevard": Color(0.264, 0.270, 0.285, 0.0), "grand_boulevard": Color(0.264, 0.270, 0.285, 0.0), "expressway": Color(0.238, 0.242, 0.255, 0.0),
}
const PAVING: Color = Color(0.62, 0.585, 0.535, 0.35)
const KERB: Color = Color(0.65, 0.625, 0.585, 0.96)
const VERGE: Color = Color(0.35, 0.44, 0.21, 0.96)
const PAINT: Color = Color(0.90, 0.885, 0.84, 0.70)
const CONCRETE: Color = Color(0.64, 0.625, 0.59, 0.96)
const DRAIN_FRAME: Color = Color(0.24, 0.245, 0.25, 0.96)
const DRAIN_SLOT: Color = Color(0.09, 0.095, 0.10, 0.96)
const NOT_A_TILE: Vector2i = Vector2i(-1, -1) # as a tile for heights: whichever tile the point lies on
const LOW_DECK_M: float = 2.6

var _cur_ry: float = NAN
var _box_tile: Vector2i = NOT_A_TILE
var _bridge_places: Array = [] # approved bridge model parts queued for the chunk being built: {"style", "part", "xf"}
var _model_nodes: Dictionary = {} # chunk -> Node3D holding the bridge model parts of that chunk
var _cur_flat: bool = false # a deck over other roads lies level; other raised tiles slope
var _drawn_rounds: Array = []
var _smooth_cache: Dictionary = {} # edge id -> PackedVector2Array of smoothed tile centres (world x, z), or empty when the edge stays square


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_road_material = ShaderNoise.make_material("res://game/shaders/road_surface.gdshader")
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
	_smooth_cache.clear()
	_drawn_rounds = sim_world.road_graph.extras.centers.duplicate()
	_find_broken()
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
	_smooth_cache.clear()
	_find_broken()
	var rg: RoadGraph = sim_world.road_graph
	for t: Vector2i in tiles:
		# A new junction changes the markings of the junction beside it, two tiles from what was built.
		for d: Vector2i in [Vector2i(0, -2), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var far: Vector2i = t + d
			if sim_world.terrain.in_tile_bounds(far.x, far.y):
				dirty_chunks[Vector2i(far.x / cs, far.y / cs)] = true
		for d: Vector2i in [Vector2i.ZERO, Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			var nt: Vector2i = t + d
			if sim_world.terrain.in_tile_bounds(nt.x, nt.y):
				dirty_chunks[Vector2i(nt.x / cs, nt.y / cs)] = true
				# A curved road is drawn as one piece, so everything on the same stretch has to be redrawn with it.
				var edge_ids: Array = []
				if rg.nodes.has(nt):
					edge_ids = rg.adjacency.get(nt, []) as Array
				elif rg.get_edge_for_tile(nt) >= 0:
					edge_ids = [rg.get_edge_for_tile(nt)]
				for eid_v: Variant in edge_ids:
					var eid: int = int(eid_v)
					if not _smooth_cache.has(eid):
						_smooth_cache[eid] = _smooth_edge(eid)
					# Straight stretches are drawn tile by tile, so only bent ones need redrawing whole.
					if (_smooth_cache[eid] as PackedVector2Array).is_empty():
						continue
					for et: Vector2i in (rg.edges[eid]["tiles"] as Array[Vector2i]):
						dirty_chunks[Vector2i(et.x / cs, et.y / cs)] = true
	# A roundabout is drawn whole in the chunk of its centre, also after part of it was removed.
	for entry_v: Variant in rg.extras.centers + _drawn_rounds:
		var c: Vector2i = (entry_v as Dictionary)["c"] as Vector2i
		var reach: int = int((entry_v as Dictionary)["r"]) + 1
		for t: Vector2i in tiles:
			if absi(t.x - c.x) <= reach and absi(t.y - c.y) <= reach:
				dirty_chunks[Vector2i(c.x / cs, c.y / cs)] = true
				break
	_drawn_rounds = rg.extras.centers.duplicate()
	for chunk_coord: Variant in dirty_chunks.keys():
		_rebuild_chunk(chunk_coord as Vector2i)
	if _furniture != null:
		_furniture.rebuild_near(tiles)


## The road pieces that a disaster broke and nobody has mended yet: tile -> kind of road.
func _find_broken() -> void:
	_broken.clear()
	for job: Dictionary in sim_world.wide.disasters.repairs.jobs:
		if str(job["what"]) == "road" and not sim_world.road_graph.has_road(job["tile"] as Vector2i):
			_broken[job["tile"] as Vector2i] = str(job["type"])


## The closed sides of a road tile that lead to a broken piece: direction -> kind of road.
func _broken_arms(t: Vector2i, mask: int) -> Dictionary:
	var out: Dictionary = {}
	if _broken.is_empty():
		return out
	for i: int in range(4):
		if (mask & (1 << i)) == 0 and _broken.has(t + RoadGraph.DIRS[i]):
			out[i] = str(_broken[t + RoadGraph.DIRS[i]])
	return out


func _rebuild_chunk(chunk_coord: Vector2i) -> void:
	var cs: int = sim_world.terrain.chunk_size
	var start_x: int = chunk_coord.x * cs
	var start_y: int = chunk_coord.y * cs
	var end_x: int = mini(sim_world.width, start_x + cs)
	var end_y: int = mini(sim_world.height, start_y + cs)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bridge_places = []
	st.set_uv(Vector2.ZERO) # x = metres from the middle of the road, y = half its width; 0 where traffic does not run straight
	var has_any: bool = false
	var raised: bool = false
	var ts: float = sim_world.terrain.tile_size

	for ty: int in range(start_y, end_y):
		for tx: int in range(start_x, end_x):
			var t: Vector2i = Vector2i(tx, ty)
			if not sim_world.road_graph.has_road(t):
				continue
			has_any = true
			if RoundaboutMesh.circle_at(sim_world.road_graph.extras, t).z > 0:
				continue # drawn whole, as a circle
			raised = raised or not is_nan(sim_world.road_graph.raised_y(t, sim_world.terrain))
			_emit_road_tile(st, t, ts)
	if not sim_world.road_graph.extras.span.is_empty():
		for st_v: Variant in sim_world.road_graph.extras.span.keys():
			var sp: Vector2i = st_v as Vector2i
			if sp.x >= start_x and sp.x < end_x and sp.y >= start_y and sp.y < end_y:
				if _emit_deck_over(st, sp, ts):
					has_any = true
					raised = true
	for entry_v: Variant in sim_world.road_graph.extras.centers:
		var entry: Dictionary = entry_v as Dictionary
		var c: Vector2i = entry["c"] as Vector2i
		if c.x >= start_x and c.x < end_x and c.y >= start_y and c.y < end_y:
			RoundaboutMesh.emit(self, st, c, int(entry["r"]), ts)

	if not has_any:
		_apply_bridge_models(chunk_coord)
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
	_apply_bridge_models(chunk_coord)
	# Only bridges and flyovers stand high enough to throw a shadow.
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if raised else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _emit_road_tile(st: SurfaceTool, t: Vector2i, ts: float) -> void:
	var r_type: String = sim_world.road_graph.get_road_type(t)
	var mask: int = sim_world.road_graph.get_neighbor_mask(t)
	# The historic highway continues beyond the playable map. Draw the normal
	# highway arms to the edge rather than a capped strip of asphalt.
	if sim_world.road_graph.extras.historic.has(t):
		for i: int in range(4):
			var next: Vector2i = t + RoadGraph.DIRS[i]
			if not sim_world.terrain.in_tile_bounds(next.x, next.y):
				mask |= 1 << i
	var deg: int = (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1) + ((mask >> 3) & 1)
	var level: int = sim_world.road_graph.get_level(t)
	if level == RoadGraph.LEVEL_TUNNEL:
		_emit_tunnel_trace(st, t, ts, mask)
		return
	var curvy: Dictionary = _curvy_piece(t)
	if not curvy.is_empty():
		_emit_curvy_tile(st, t, ts, curvy, r_type)
		_finish_tile(st, t, (float(t.x) + 0.5) * ts, (float(t.y) + 0.5) * ts, ts, mask, false, level)
		return
	_cur_ry = sim_world.road_graph.raised_y(t, sim_world.terrain)
	var is_bridge: bool = not is_nan(_cur_ry)
	# The road runs on to a hole that crews will mend, instead of ending in a turning circle.
	var broken: Dictionary = _broken_arms(t, mask) if not is_bridge and not RoadGraph.is_highway(r_type) else {}
	for i: int in broken.keys():
		mask |= 1 << i
		deg += 1
	var sea: float = sim_world.terrain.sea_level
	var highway: bool = RoadGraph.is_highway(r_type)

	var asphalt_c: Color = ASPHALT.get(r_type, ASPHALT["street"]) as Color
	var x0: float = float(t.x) * ts
	var z0: float = float(t.y) * ts
	var cx: float = x0 + ts * 0.5
	var cz: float = z0 + ts * 0.5
	var half_road: float = StreetEdges.half_width(r_type, ts)
	var straight_ew: bool = (mask == 10)
	var straight_ns: bool = (mask == 5)

	# The road surface fills the tile; the raised pavement around it gives the road its shape.
	_add_surface(st, t, cx, cz, ts * 0.5, half_road if straight_ew or straight_ns else 0.0, straight_ew, is_bridge, asphalt_c)
	if is_bridge:
		_emit_bridge_structure(st, t, cx, cz, ts, mask, CONCRETE, true)
	var widths: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for i: int in range(4):
		if (mask & (1 << i)) != 0:
			# Where a wide road meets a narrow one both sides of the seam use the narrow width, so the kerbs join up.
			var beside: String = broken[i] if broken.has(i) else sim_world.road_graph.get_road_type(t + RoadGraph.DIRS[i])
			widths[i] = minf(half_road, StreetEdges.half_width(beside if not beside.is_empty() else r_type, ts))
	for line: Array in StreetEdges.lines(widths, half_road, ts):
		_emit_edge(st, t, Vector2(cx, cz), line[0] as PackedVector2Array, line[1] as PackedVector2Array, r_type, is_bridge)

	var mark_off: float = 0.235
	var bend_pivot: Vector2 = _bend_pivot(mask, x0, z0, ts)
	if deg == 2 and bend_pivot.x > -1.0e8:
		if highway:
			_emit_arc(st, t, bend_pivot, cx, cz, ts * 0.5 - 0.35, ts * 0.5 + 0.35, 0.62, is_bridge, CONCRETE)
		elif sim_world.road_graph.extras.middle.has(t):
			var bend_half: float = 1.3 if RoadGraph.is_avenue(r_type) else 0.8
			_emit_arc(st, t, bend_pivot, cx, cz, ts * 0.5 - bend_half, ts * 0.5 + bend_half, 0.30, is_bridge, MIDDLE_COLORS[sim_world.road_graph.extras.middle[t]])
		elif sim_world.road_graph.extras.rail.has(t):
			_emit_arc(st, t, bend_pivot, cx, cz, ts * 0.5 - 1.3, ts * 0.5 + 1.3, 0.30, is_bridge, BALLAST)
		elif RoadGraph.is_avenue(r_type):
			_emit_arc(st, t, bend_pivot, cx, cz, ts * 0.5 - 0.55, ts * 0.5 + 0.55, 0.30, is_bridge, KERB)
			_emit_arc(st, t, bend_pivot, cx, cz, ts * 0.5 - 0.38, ts * 0.5 + 0.38, 0.36, is_bridge, VERGE)
		elif r_type == "road":
			_emit_arc(st, t, bend_pivot, cx, cz, ts * 0.5 - 0.08, ts * 0.5 + 0.08, mark_off, is_bridge, PAINT)
		_finish_tile(st, t, cx, cz, ts, mask, is_bridge, level)
		return

	# A planted island in the turning circle of a dead end
	if deg == 1 and not highway and not is_bridge:
		_add_disc(st, cx, _sample_y(t, cx, cz, is_bridge) + 0.30, cz, 1.30, 14, KERB)
		_add_disc(st, cx, _sample_y(t, cx, cz, is_bridge) + 0.36, cz, 1.08, 14, VERGE)

	# Lane markings and the planted middle of an avenue
	if highway:
		_emit_highway_marks(st, t, cx, cz, ts, mask, is_bridge, r_type == "expressway")
	elif straight_ew or straight_ns:
		var along: Vector2 = Vector2(1.0, 0.0) if straight_ew else Vector2(0.0, 1.0)
		var across: Vector2 = Vector2(along.y, along.x)
		if not is_bridge and posmod(t.x + t.y, 4) == 0:
			_emit_storm_drain(st, t, Vector2(cx, cz), along, across, half_road)
		if sim_world.road_graph.extras.middle.has(t):
			_emit_middle(st, t, Vector2(cx, cz), along, across, 1.3 if RoadGraph.is_avenue(r_type) or RoadReshape.covered(sim_world.road_graph, t) else 0.8, is_bridge)
			if RoadGraph.is_avenue(r_type):
				for s_i: float in _lane_lines(r_type, half_road):
					_add_strip(st, t, Vector2(cx, cz) + across * s_i, along, 1.0, 0.07, mark_off, is_bridge, PAINT)
		elif r_type == "road":
			for s_i: float in [-2.0, 2.0]:
				_add_strip(st, t, Vector2(cx, cz) + along * s_i, along, 1.0, 0.08, mark_off, is_bridge, PAINT)
		elif RoadGraph.is_avenue(r_type):
			if sim_world.road_graph.extras.rail.has(t):
				_add_strip(st, t, Vector2(cx, cz), along, ts * 0.5, 1.3, 0.30, is_bridge, BALLAST)
			else:
				_add_strip(st, t, Vector2(cx, cz), along, ts * 0.5, 0.55, 0.30, is_bridge, KERB)
				_add_strip(st, t, Vector2(cx, cz), along, ts * 0.5, 0.38, 0.36, is_bridge, VERGE)
			for s_i: float in _lane_lines(r_type, half_road):
				_add_strip(st, t, Vector2(cx, cz) + across * s_i, along, 1.0, 0.07, mark_off, is_bridge, PAINT)

	if sim_world.road_graph.extras.side.has(t) and (straight_ew or straight_ns):
		_emit_side_walks(st, t, Vector2(cx, cz), r_type, half_road, is_bridge)

	# Zebra crossings and stop lines. A junction of small streets has none, so quiet neighbourhoods stay quiet.
	if deg >= 3 and not highway:
		for i: int in range(4):
			# Junction tiles that touch are one crossing: only its outer arms are painted.
			if widths[i] <= 0.0 or r_type == "street" or _is_crossing(t + RoadGraph.DIRS[i]):
				continue
			var out: Vector2 = Vector2(RoadGraph.DIRS[i])
			var left: Vector2 = Vector2(-out.y, out.x)
			var mid: Vector2 = Vector2(cx, cz)
			var stripes: int = floori((widths[i] - 0.3) / 0.75)
			for k: int in range(-stripes, stripes + 1):
				_add_strip(st, t, mid + out * 3.45 + left * float(k) * 0.75, out, 0.5, 0.2, mark_off, is_bridge, PAINT)
			_add_strip(st, t, mid + out * 4.3 - left * widths[i] * 0.5, left, widths[i] * 0.45, 0.12, mark_off, is_bridge, PAINT)
	_finish_tile(st, t, cx, cz, ts, mask, is_bridge, level)


func _is_crossing(t: Vector2i) -> bool:
	var mask: int = sim_world.road_graph.get_neighbor_mask(t) if sim_world.road_graph.has_road(t) else 0
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1) + ((mask >> 3) & 1) >= 3


## A recessed-looking cast-iron gutter grate, spaced 32 m apart on straight local roads.
## It shares the road chunk surface; no separate meshes, textures or draw calls.
func _emit_storm_drain(st: SurfaceTool, t: Vector2i, centre: Vector2, along: Vector2, across: Vector2, half_road: float) -> void:
	var side: float = -1.0 if posmod(floori(float(t.x + t.y) / 4.0), 2) == 0 else 1.0
	var at: Vector2 = centre + across * side * (half_road - 0.24)
	_add_strip(st, t, at, along, 0.26, 0.16, StreetEdges.ROAD_TOP + 0.012, false, DRAIN_FRAME)
	for offset: float in [-0.15, 0.0, 0.15]:
		_add_strip(st, t, at + along * offset, along, 0.035, 0.125, StreetEdges.ROAD_TOP + 0.018, false, DRAIN_SLOT)


## The road surface of one tile. On a straight piece the shader gets the distance from the middle, for tyre tracks and gutters.
func _add_surface(st: SurfaceTool, t: Vector2i, cx: float, cz: float, h: float, half_road: float, ew: bool, is_bridge: bool, col: Color) -> void:
	for c: Vector2 in [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, -h), Vector2(h, h), Vector2(-h, h)]:
		if half_road > 0.0:
			st.set_uv(Vector2(c.y if ew else c.x, half_road))
		st.set_color(col)
		st.add_vertex(Vector3(cx + c.x, _sample_y(t, cx + c.x, cz + c.y, is_bridge) + StreetEdges.ROAD_TOP, cz + c.y))
	st.set_uv(Vector2.ZERO)


## A flat strip along a direction that is parallel to the grid.
func _add_strip(st: SurfaceTool, t: Vector2i, at: Vector2, along: Vector2, half_len: float, half_wide: float, y_off: float, is_bridge: bool, col: Color) -> void:
	var ew: bool = absf(along.x) > 0.5
	_add_sloped_rect(st, t, at.x, at.y, half_len if ew else half_wide, half_wide if ew else half_len, y_off, is_bridge, col)


## A street corner has 7 points and is all paved. The kerb along `kerb` and the pavement behind it, out to `rim`. Residential streets get a strip of grass, highways a low wall.
func _emit_edge(st: SurfaceTool, t: Vector2i, mid: Vector2, kerb: PackedVector2Array, rim: PackedVector2Array, r_type: String, is_bridge: bool) -> void:
	var top: float = 0.62 if RoadGraph.is_highway(r_type) and kerb.size() != 7 else StreetEdges.WALK_TOP
	var bands: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(StreetEdges.KERB_W, 0.0)] # x = metres from the kerb, y = share of the rest
	var colors: Array[Color] = [KERB]
	if r_type == "street" and kerb.size() != 7 and not is_bridge:
		bands.append(Vector2(0.75, 0.0))
		colors.append(VERGE)
	bands.append(Vector2(0.0, 1.0))
	colors.append(CONCRETE if RoadGraph.is_highway(r_type) else PAVING)
	var rows: Array[PackedVector3Array] = []
	for i: int in range(kerb.size()):
		var out: Vector2 = rim[i] - kerb[i]
		var far: float = out.length()
		out = out / maxf(far, 0.001)
		var row: PackedVector3Array = PackedVector3Array()
		var foot: Vector2 = mid + kerb[i]
		row.append(Vector3(foot.x, _sample_y(t, foot.x, foot.y, is_bridge) + StreetEdges.ROAD_TOP - 0.03, foot.y))
		for b: Vector2 in bands:
			var p: Vector2 = foot + out * (far if b.y > 0.0 else minf(b.x, far))
			row.append(Vector3(p.x, _sample_y(t, p.x, p.y, is_bridge) + top, p.y))
		row.append(row[row.size() - 1] - Vector3(0.0, top, 0.0))
		rows.append(row)
	for i: int in range(rows.size() - 1):
		var a: PackedVector3Array = rows[i]
		var b: PackedVector3Array = rows[i + 1]
		# Which way round the corners go decides from which side a face is seen: here from the road and from above.
		var turn: float = (rim[i] + rim[i + 1] - kerb[i] - kerb[i + 1]).cross(kerb[i + 1] - kerb[i])
		for k: int in range(a.size() - 1):
			var upright: bool = k == 0 or k == a.size() - 2
			st.set_smooth_group(1 + k if upright else 0)
			var col: Color = KERB.darkened(0.12) if k == 0 else colors[mini(k - 1, colors.size() - 1)]
			if turn < 0.0:
				_quad(st, a[k], b[k], b[k + 1], a[k + 1], col)
			else:
				_quad(st, a[k], a[k + 1], b[k + 1], b[k], col)
	st.set_smooth_group(0)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for p: Vector3 in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(p)


## A bridge deck passing over the road on tile t. The road below is drawn as usual; this adds the deck high above it.
func _emit_deck_over(st: SurfaceTool, t: Vector2i, ts: float) -> bool:
	var rg: RoadGraph = sim_world.road_graph
	var flanks: Array[Vector2i] = rg.span_flanks(t)
	if flanks.is_empty():
		return false
	var r_type: String = rg.get_road_type(flanks[0])
	_cur_ry = (rg.raised_y(flanks[0], sim_world.terrain) + rg.raised_y(flanks[1], sim_world.terrain)) * 0.5
	if is_nan(_cur_ry):
		return false # a tunnel
	_cur_flat = true
	var ew: bool = int(rg.extras.span[t]) % 2 == 1
	var half_road: float = StreetEdges.half_width(r_type, ts)
	var cx: float = (float(t.x) + 0.5) * ts
	var cz: float = (float(t.y) + 0.5) * ts
	_add_surface(st, t, cx, cz, ts * 0.5, half_road, ew, true, ASPHALT.get(r_type, ASPHALT["street"]) as Color)
	_emit_bridge_structure(st, t, cx, cz, ts, 10 if ew else 5, CONCRETE, false)
	if RoadGraph.is_highway(r_type):
		_emit_highway_marks(st, t, cx, cz, ts, 10 if ew else 5, true, r_type == "expressway")
	else:
		_add_strip(st, t, Vector2(cx, cz), Vector2.RIGHT if ew else Vector2.DOWN, ts * 0.25, 0.08, 0.235, true, PAINT)
	var widths: PackedFloat32Array = PackedFloat32Array([0.0, half_road, 0.0, half_road] if ew else [half_road, 0.0, half_road, 0.0])
	for line: Array in StreetEdges.lines(widths, half_road, ts):
		_emit_edge(st, t, Vector2(cx, cz), line[0] as PackedVector2Array, line[1] as PackedVector2Array, r_type, true)
	_cur_flat = false
	return true


## One-way arrows and tunnel portals, on any kind of tile.
func _finish_tile(st: SurfaceTool, t: Vector2i, cx: float, cz: float, ts: float, mask: int, is_bridge: bool, level: int) -> void:
	_emit_bus_lane(st, t, cx, cz, ts, mask, is_bridge)
	if sim_world.road_graph.extras.flyover.has(t):
		_emit_flyover(st, t, ts)
	if sim_world.road_graph.extras.footbridge.has(t):
		_emit_footbridge(st, t, ts)
	_emit_lane_arrows(st, t, cx, cz, ts, is_bridge)
	var flow: int = sim_world.road_graph.get_one_way(t)
	if flow >= 0 and not _by_player_lanes(t):
		_emit_arrow(st, t, cx, cz, Vector2(RoadGraph.DIRS[flow]), is_bridge)
	if level == RoadGraph.LEVEL_RAMP:
		for i: int in range(RoadGraph.DIRS.size()):
			if (mask & (1 << i)) != 0 and sim_world.road_graph.get_level(t + RoadGraph.DIRS[i]) == RoadGraph.LEVEL_TUNNEL:
				_emit_portal(st, t, cx, cz, ts, RoadGraph.DIRS[i], is_bridge)


## The decks of the flyovers over a tile: a slab with parapets and lane marks, and a pillar under every other tile clear of junctions.
## A walkway on posts across the junction, with a stair block at each end.
func _emit_footbridge(st: SurfaceTool, t: Vector2i, ts: float) -> void:
	var ground: float = maxf(sim_world.terrain.get_tile_height(t.x, t.y), sim_world.terrain.sea_level) + 0.2
	var mid: Vector3 = Vector3((float(t.x) + 0.5) * ts, ground, (float(t.y) + 0.5) * ts)
	var corner: Vector3 = Vector3(ts * 0.45, 0.0, ts * 0.45)
	var a: Vector3 = mid - corner + Vector3.UP * 4.6
	var b: Vector3 = mid + corner + Vector3.UP * 4.6
	var across: Vector3 = Vector3(-1.0, 0.0, 1.0).normalized()
	_slab(st, a, b, across, 1.0, 0.25, CONCRETE)
	for side: float in [-1.0, 1.0]:
		_slab(st, a + across * side + Vector3.UP * 1.0, b + across * side + Vector3.UP * 1.0, across, 0.06, 0.1, PAINT)
	for end: Vector3 in [mid - corner, mid + corner]:
		_slab(st, end - Vector3(0.7, 0.0, 0.0) + Vector3.UP * 4.4, end + Vector3(0.7, 0.0, 0.0) + Vector3.UP * 4.4, Vector3(0, 0, 1), 0.7, 4.4, CONCRETE)


func _emit_flyover(st: SurfaceTool, t: Vector2i, ts: float) -> void:
	var rg: RoadGraph = sim_world.road_graph
	var terrain: TerrainMap = sim_world.terrain
	if Flyovers.is_turn(rg, t):
		_emit_flyover_bend(st, t, ts)
		return
	if (int(rg.extras.flyover.get(t, 0)) & Flyovers.RAMP) != 0:
		_emit_flyover_ramp(st, t, ts)
	for axis: int in [Flyovers.EAST_WEST, Flyovers.NORTH_SOUTH]:
		if Flyovers.level_at(rg, t, axis) == 0:
			continue
		var rise: Vector2 = Flyovers.deck_heights(rg, t, axis)
		var along: Vector3 = Vector3(1, 0, 0) if axis == Flyovers.EAST_WEST else Vector3(0, 0, 1)
		var across: Vector3 = Vector3(along.z, 0, along.x)
		var ground: float = maxf(terrain.get_tile_height(t.x, t.y), terrain.sea_level)
		var mid: Vector3 = Vector3((float(t.x) + 0.5) * ts, ground + 0.2, (float(t.y) + 0.5) * ts)
		var a: Vector3 = mid - along * ts * 0.5 + Vector3.UP * rise.x
		var b: Vector3 = mid + along * ts * 0.5 + Vector3.UP * rise.y
		_slab(st, a, b, across, 2.4, 0.5, CONCRETE)
		_slab(st, a + Vector3.UP * 0.04, b + Vector3.UP * 0.04, across, 2.0, 0.02, ASPHALT["highway"])
		_slab(st, a + Vector3.UP * 0.06, b + Vector3.UP * 0.06, across, 0.06, 0.02, PAINT)
		for side: float in [-2.3, 2.3]:
			_slab(st, a + across * side + Vector3.UP * 0.6, b + across * side + Vector3.UP * 0.6, across, 0.12, 0.6, CONCRETE)
		var top: float = (rise.x + rise.y) * 0.5 - 0.5
		if top > 2.0 and not rg.is_junction(t) and posmod(t.x + t.y, 2) == 0:
			_slab(st, mid - along * 0.4 + Vector3.UP * top, mid + along * 0.4 + Vector3.UP * top, across, 0.4, top, CONCRETE)


## The deck turning: from each of its two sides to the middle of the tile.
func _emit_flyover_bend(st: SurfaceTool, t: Vector2i, ts: float) -> void:
	var rg: RoadGraph = sim_world.road_graph
	var ground: float = maxf(sim_world.terrain.get_tile_height(t.x, t.y), sim_world.terrain.sea_level) + 0.2
	var mid: Vector3 = Vector3((float(t.x) + 0.5) * ts, ground, (float(t.y) + 0.5) * ts)
	var high: Vector3 = Vector3.UP * Flyovers.HEIGHT_M[Flyovers.level_at(rg, t, Flyovers.EAST_WEST)]
	var value: int = int(rg.extras.flyover[t])
	for dir: int in 4:
		if (value >> (Flyovers.SIDES_SHIFT + dir)) & 1 == 0:
			continue
		var way: Vector3 = Vector3(float(RoadGraph.DIRS[dir].x), 0.0, float(RoadGraph.DIRS[dir].y))
		var across: Vector3 = Vector3(absf(way.z), 0.0, absf(way.x))
		var a: Vector3 = mid + high - way * 0.4
		var b: Vector3 = mid + high + way * ts * 0.5
		_slab(st, a, b, across, 2.4, 0.5, CONCRETE)
		_slab(st, a + Vector3.UP * 0.04, b + Vector3.UP * 0.04, across, 2.0, 0.02, ASPHALT["highway"])
	if not rg.is_junction(t):
		var top: float = high.y - 0.5
		_slab(st, mid + Vector3(-0.4, top, 0.0), mid + Vector3(0.4, top, 0.0), Vector3(0, 0, 1), 0.4, top, CONCRETE)


## A narrow slip road from the side of the deck down to the ground.
func _emit_flyover_ramp(st: SurfaceTool, t: Vector2i, ts: float) -> void:
	var rg: RoadGraph = sim_world.road_graph
	var axis: int = Flyovers.EAST_WEST if Flyovers.level_at(rg, t, Flyovers.EAST_WEST) > 0 else Flyovers.NORTH_SOUTH
	var level: int = Flyovers.level_at(rg, t, axis)
	var step: Vector2i = Flyovers.step_of(axis) * (-1 if (int(rg.extras.flyover[t]) & Flyovers.RAMP_BACK) != 0 else 1)
	var way: Vector3 = Vector3(float(step.x), 0.0, float(step.y))
	var across: Vector3 = Vector3(absf(way.z), 0.0, absf(way.x))
	var ground: float = maxf(sim_world.terrain.get_tile_height(t.x, t.y), sim_world.terrain.sea_level) + 0.2
	var side: Vector3 = Vector3((float(t.x) + 0.5) * ts, ground, (float(t.y) + 0.5) * ts) + across * 3.7
	var a: Vector3 = side + Vector3.UP * Flyovers.HEIGHT_M[level]
	var b: Vector3 = side + way * ts * float(Flyovers.RAMP_TILES[level]) + Vector3.UP * 0.1
	_slab(st, a, b, across, 1.3, 0.3, CONCRETE)
	_slab(st, a + Vector3.UP * 0.04, b + Vector3.UP * 0.04, across, 1.1, 0.02, ASPHALT["highway"])


## A box from a to b, `half` wide to each side, hanging `deep` below the line.
func _slab(st: SurfaceTool, a: Vector3, b: Vector3, across: Vector3, half: float, deep: float, col: Color) -> void:
	var p: Array[Vector3] = []
	for end: Vector3 in [a, b]:
		for drop: float in [0.0, -deep]:
			for side: float in [-half, half]:
				p.append(end + across * side + Vector3.UP * drop)
	for quad: Array in [[0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5], [0, 2, 3, 1], [4, 5, 7, 6]]:
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.add_vertex(p[int(quad[i])])


const BUS_LANE: Color = Color(0.46, 0.17, 0.13, 0.0)


## Whether this tile leads into a junction whose lanes the player has set.
func _by_player_lanes(t: Vector2i) -> bool:
	var ex: RoadExtras = sim_world.road_graph.extras
	if ex.lanes.is_empty() or sim_world.road_graph.nodes.has(t):
		return false
	for d: Vector2i in RoadGraph.DIRS:
		if ex.lanes.has(t + d):
			return true
	return false


## The turning arrows of the player's lanes, on the last tile before the junction.
func _emit_lane_arrows(st: SurfaceTool, t: Vector2i, cx: float, cz: float, ts: float, is_bridge: bool) -> void:
	if not _by_player_lanes(t):
		return
	var rg: RoadGraph = sim_world.road_graph
	var eid: int = rg.get_edge_for_tile(t)
	var col: Color = Color(0.92, 0.91, 0.86, 0.75)
	for i: int in range(RoadGraph.DIRS.size()):
		var node: Vector2i = t + RoadGraph.DIRS[i]
		var arm: int = (i + 2) % 4
		if not rg.extras.lanes.has(node) or not LaneControl.can_control(rg, node):
			continue
		var at: Dictionary = LaneControl.arms(rg, node)
		if int(at.get(arm, -1)) != eid or not LaneControl.comes_in(rg, node, eid):
			continue
		var lanes: Array = LaneControl.lanes(rg, node, at, arm)
		var ahead: Vector2 = Vector2(RoadGraph.DIRS[i])
		var left: Vector2 = Vector2(ahead.y, -ahead.x)
		var r_type: String = rg.get_road_type(t)
		var half_road: float = StreetEdges.half_width(r_type, ts)
		var kerb: float = half_road - (ts * 0.17 if rg.has_bus_lane(t) else 0.0)
		var inner: float = -half_road if int(rg.edges[eid]["flow"]) != 0 else 0.3
		for k: int in range(lanes.size()):
			var off: float = lerpf(kerb, inner, (float(k) + 0.5) / float(lanes.size()))
			_emit_turn_arrow(st, t, Vector2(cx, cz) + left * off, ahead, left, int(lanes[k]), is_bridge, col)


func _emit_turn_arrow(st: SurfaceTool, t: Vector2i, at: Vector2, ahead: Vector2, left: Vector2, mask: int, is_bridge: bool, col: Color) -> void:
	var y: float = 0.27
	var joint: Vector2 = at + ahead * 0.3
	_stroke(st, t, at - ahead * 2.0, joint, left, 0.13, y, is_bridge, col)
	if (mask & LaneControl.AHEAD) != 0:
		_stroke(st, t, joint, at + ahead * 1.3, left, 0.13, y, is_bridge, col)
		_add_tri(st, t, at + ahead * 2.4, at + ahead * 1.2 - left * 0.42, at + ahead * 1.2 + left * 0.42, y, is_bridge, col)
	for side: float in [1.0, -1.0]:
		if (mask & (LaneControl.LEFT if side > 0.0 else LaneControl.RIGHT)) != 0:
			var out: Vector2 = left * side
			_stroke(st, t, joint, joint + out * 0.35, ahead, 0.16, y, is_bridge, col)
			var a: Vector2 = joint + out * 0.3 + ahead * 0.55
			var b: Vector2 = joint + out * 0.3 - ahead * 0.55
			_add_tri(st, t, joint + out * 0.95, a if side > 0.0 else b, b if side > 0.0 else a, y, is_bridge, col)


func _stroke(st: SurfaceTool, t: Vector2i, a: Vector2, b: Vector2, side: Vector2, half: float, y: float, is_bridge: bool, col: Color) -> void:
	var s: Vector2 = side * half
	if (b - a).cross(side) < 0.0:
		s = -s
	_add_tri(st, t, b + s, a + s, a - s, y, is_bridge, col)
	_add_tri(st, t, b + s, a - s, b - s, y, is_bridge, col)


## How far the bus lane of this tile lies from the middle of the road, as a share of the tile, or 0 when it has none.
func _bus_lane_at(t: Vector2i) -> float:
	if not sim_world.road_graph.has_bus_lane(t):
		return 0.0
	return 0.17 if sim_world.road_graph.get_road_type(t) == "road" else 0.305


## The red strip of a bus lane: both sides of the road, or the left side of a one-way road.
func _emit_bus_lane(st: SurfaceTool, t: Vector2i, cx: float, cz: float, ts: float, mask: int, is_bridge: bool) -> void:
	var off: float = _bus_lane_at(t) * ts
	if off <= 0.0 or not _curvy_piece(t).is_empty():
		return
	var flow: int = sim_world.road_graph.get_one_way(t)
	var half: float = ts * 0.085
	var pivot: Vector2 = _bend_pivot(mask, cx - ts * 0.5, cz - ts * 0.5, ts)
	for side: float in [-1.0, 1.0]:
		if pivot.x > -1.0e8:
			if flow >= 0:
				var d: Vector2 = Vector2(RoadGraph.DIRS[flow])
				if signf(Vector2(d.y, -d.x).dot(Vector2(cx, cz) - pivot)) != side:
					continue
			_emit_arc(st, t, pivot, cx, cz, ts * 0.5 + side * off - half, ts * 0.5 + side * off + half, 0.215, is_bridge, BUS_LANE)
		elif mask == 5 or mask == 10:
			if flow >= 0:
				var left: Vector2i = Vector2i(RoadGraph.DIRS[flow].y, -RoadGraph.DIRS[flow].x)
				if float(left.x + left.y) != side:
					continue
			if mask == 10:
				_add_sloped_rect(st, t, cx, cz + side * off, ts * 0.5, half, 0.215, is_bridge, BUS_LANE)
			else:
				_add_sloped_rect(st, t, cx + side * off, cz, half, ts * 0.5, 0.215, is_bridge, BUS_LANE)


## For an ordinary tile on a bending stretch of road: which stretch and where in it, so it can be drawn as part of one smooth curve.
func _curvy_piece(t: Vector2i) -> Dictionary:
	var rg: RoadGraph = sim_world.road_graph
	var eid: int = rg.get_edge_for_tile(t)
	if eid < 0:
		return {}
	if not _smooth_cache.has(eid):
		_smooth_cache[eid] = _smooth_edge(eid)
	var pts: PackedVector2Array = _smooth_cache[eid] as PackedVector2Array
	if pts.is_empty():
		return {}
	var tiles: Array[Vector2i] = rg.edges[eid]["tiles"] as Array[Vector2i]
	var idx: int = tiles.find(t)
	if idx > 0 and idx < pts.size() - 1:
		return {"pts": pts, "idx": idx}
	# A dead end of a road drawn at an angle runs straight to its tip.
	return {"pts": pts, "idx": idx} if idx >= 0 and rg.extras.line.has(t) and _is_dead_end(t) else {}


func _is_dead_end(t: Vector2i) -> bool:
	var mask: int = sim_world.road_graph.get_neighbor_mask(t)
	return mask != 0 and (mask & (mask - 1)) == 0


## Smoothed centre line of a stretch of road, or empty when it has no bends worth smoothing. The ends stay where they are so it joins up.
func _smooth_edge(eid: int) -> PackedVector2Array:
	var rg: RoadGraph = sim_world.road_graph
	var edge: Dictionary = rg.edges[eid]
	var tiles: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
	var n: int = tiles.size()
	var lined: bool = tiles.any(func(t: Vector2i) -> bool: return rg.extras.line.has(t))
	if n < (2 if lined else 4) or int(edge.get("level", 0)) != RoadGraph.LEVEL_GROUND or bool(edge.get("roundabout", false)):
		return PackedVector2Array()
	for t: Vector2i in tiles:
		if rg.get_level(t) != RoadGraph.LEVEL_GROUND:
			return PackedVector2Array()
	var bends: int = 0
	for i: int in range(1, n - 1):
		if tiles[i + 1] - tiles[i] != tiles[i] - tiles[i - 1]:
			bends += 1
	if bends == 0 and not lined:
		return PackedVector2Array()
	var ts: float = sim_world.terrain.tile_size
	var centers: PackedVector2Array = PackedVector2Array()
	for t: Vector2i in tiles:
		centers.append(Vector2((float(t.x) + 0.5) * ts, (float(t.y) + 0.5) * ts))
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(n)
	for i: int in range(n):
		var radius: int = mini(2, mini(i, n - 1 - i))
		var sum: Vector2 = Vector2.ZERO
		var weight: float = 0.0
		for k: int in range(-radius, radius + 1):
			var w: float = float(radius + 1 - absi(k))
			sum += centers[i + k] * w
			weight += w
		out[i] = sum / weight
	if lined:
		# A road drawn at an angle or with a bend follows the line it was drawn with, not its staircase of tiles.
		for i: int in range(n):
			if rg.extras.line.has(tiles[i]):
				out[i] = centers[i] + (rg.extras.line[tiles[i]] as Vector2) * ts
		# At a junction the line has to start where the junction tile's arm ends, halfway to the next tile.
		for end: Array in [[0, 1], [n - 1, n - 2]]:
			var at_end: int = end[0] as int
			var next: int = end[1] as int
			if not _is_dead_end(tiles[at_end]):
				out[at_end] = centers[at_end] + centers[next] - out[next]
	return out


func _spline_point(pts: PackedVector2Array, u: float) -> Vector2:
	var i: int = clampi(floori(u), 0, pts.size() - 2)
	var f: float = u - float(i)
	var p0: Vector2 = pts[maxi(0, i - 1)]
	var p1: Vector2 = pts[i]
	var p2: Vector2 = pts[i + 1]
	var p3: Vector2 = pts[mini(pts.size() - 1, i + 2)]
	var f2: float = f * f
	var f3: float = f2 * f
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * f + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f3)


func _emit_curvy_tile(st: SurfaceTool, t: Vector2i, ts: float, piece: Dictionary, r_type: String) -> void:
	var pts: PackedVector2Array = piece["pts"] as PackedVector2Array
	var idx: int = int(piece["idx"])
	var half_road: float = StreetEdges.half_width(r_type, ts)
	var asphalt: Color = ASPHALT.get(r_type, ASPHALT["street"]) as Color
	var lane: float = _bus_lane_at(t) * ts
	# The curve runs in the order of the stretch's tiles; a one-way road may flow against it.
	var one_way: int = int(sim_world.road_graph.edges[sim_world.road_graph.get_edge_for_tile(t)]["flow"])
	var steps: int = 8
	var at: PackedVector2Array = PackedVector2Array()
	var side: PackedVector2Array = PackedVector2Array()
	for s: int in range(steps + 1):
		var u: float = clampf(float(idx) - 0.5 + float(s) / float(steps), 0.0, float(pts.size() - 1))
		at.append(_spline_point(pts, u))
		var ahead: float = minf(u + 0.03, float(pts.size() - 1))
		var behind: float = maxf(u - 0.03, 0.0)
		side.append((_spline_point(pts, ahead) - _spline_point(pts, behind)).normalized().orthogonal() * -1.0)
	if idx == 0 or idx == pts.size() - 1:
		# A kerb across the tip.
		var tip: int = 0 if idx == 0 else steps
		var out: Vector2 = side[tip].orthogonal() * (1.0 if idx == 0 else -1.0)
		if out.dot(at[tip] - at[steps - tip]) < 0.0:
			out = -out
		_emit_edge(st, t, Vector2.ZERO, PackedVector2Array([at[tip] - side[tip] * half_road, at[tip] + side[tip] * half_road]), PackedVector2Array([at[tip] - side[tip] * half_road + out * 0.8, at[tip] + side[tip] * half_road + out * 0.8]), r_type, false)
	for s: int in range(steps):
		if at[s].is_equal_approx(at[s + 1]):
			continue
		_ribbon_seg(st, t, at, side, s, half_road + 0.1, StreetEdges.ROAD_TOP, asphalt, 0.0, half_road)
		if lane > 0.0:
			for s2: float in [-1.0, 1.0]:
				if one_way == 0 or signf(float(one_way)) == -s2:
					_ribbon_seg(st, t, at, side, s, ts * 0.085, 0.215, BUS_LANE, lane * s2)
		if RoadGraph.is_avenue(r_type):
			_ribbon_seg(st, t, at, side, s, 0.55, 0.30, KERB)
			_ribbon_seg(st, t, at, side, s, 0.38, 0.36, VERGE)
		elif r_type == "road" and s % 4 < 2:
			_ribbon_seg(st, t, at, side, s, 0.08, 0.235, PAINT)
		elif RoadGraph.is_highway(r_type):
			_ribbon_seg(st, t, at, side, s, 0.35, 0.62, CONCRETE)
			for s2: float in [-1.0, 1.0]:
				_ribbon_seg(st, t, at, side, s, 0.08, 0.235, PAINT, s2 * ts * 0.40)
				# Carry the existing straight highway's lane markings through curves.
				if s == 3 or s == 4:
					var offsets: PackedFloat32Array = PackedFloat32Array([0.15, 0.27]) if r_type == "expressway" else PackedFloat32Array([0.20])
					for offset: float in offsets:
						_ribbon_seg(st, t, at, side, s, 0.06, 0.235, PAINT, s2 * ts * offset)
	for s2: float in [-1.0, 1.0]:
		for s: int in range(steps):
			var kerb: PackedVector2Array = PackedVector2Array([at[s] + side[s] * half_road * s2, at[s + 1] + side[s + 1] * half_road * s2])
			var rim: PackedVector2Array = PackedVector2Array([at[s] + side[s] * ts * 0.5 * s2, at[s + 1] + side[s + 1] * ts * 0.5 * s2])
			_emit_edge(st, t, Vector2.ZERO, kerb, rim, r_type, false)


## A footpath widened over the outside lane, with what stands on it.
func _emit_side_walks(st: SurfaceTool, t: Vector2i, c: Vector2, r_type: String, half_road: float, is_bridge: bool) -> void:
	var value: int = int(sim_world.road_graph.extras.side[t])
	var decor: String = SideWalks.decor_of(value)
	var ts: float = sim_world.terrain.tile_size
	var lane: float = (half_road - 0.55) / float(maxi(1, int(LaneControl.LANES_OF.get(r_type, 1))))
	if not RoadGraph.is_avenue(r_type):
		lane = half_road * 0.5
	for dir: int in SideWalks.sides_of(sim_world.road_graph, t):
		if (value & (1 << dir)) == 0:
			continue
		var out: Vector2 = Vector2(RoadGraph.DIRS[dir])
		var along: Vector2 = Vector2(absf(out.y), absf(out.x))
		var at: Vector2 = c + out * (half_road - lane * 0.5)
		_add_strip(st, t, at, along, ts * 0.5, lane * 0.5, 0.36, is_bridge, MIDDLE_COLORS["pavement"])
		_add_strip(st, t, c + out * (half_road - lane), along, ts * 0.5, 0.08, 0.38, is_bridge, KERB)
		var flat: Vector3 = Vector3(along.x, 0.0, along.y)
		var across: Vector3 = Vector3(out.x, 0.0, out.y)
		var ground: Vector3 = Vector3(at.x, _sample_y(t, at.x, at.y, is_bridge) + 0.36, at.y)
		match decor:
			"trees":
				for step: float in [-2.0, 2.0]:
					var foot: Vector3 = ground + flat * step
					_slab(st, foot - flat * 0.12 + Vector3.UP * 1.8, foot + flat * 0.12 + Vector3.UP * 1.8, across, 0.12, 1.8, Color(0.36, 0.26, 0.18, 1.0))
					_slab(st, foot - flat * 0.8 + Vector3.UP * 3.2, foot + flat * 0.8 + Vector3.UP * 3.2, across, 0.8, 1.4, MIDDLE_COLORS["trees"])
			"benches":
				_slab(st, ground - flat * 0.9 + Vector3.UP * 0.5, ground + flat * 0.9 + Vector3.UP * 0.5, across, 0.28, 0.15, Color(0.48, 0.32, 0.18, 1.0))
				_slab(st, ground - flat * 0.9 + across * 0.3 + Vector3.UP * 0.95, ground + flat * 0.9 + across * 0.3 + Vector3.UP * 0.95, across, 0.05, 0.45, Color(0.48, 0.32, 0.18, 1.0))
			"statue":
				if posmod(t.x + t.y, 3) == 0:
					_slab(st, ground - flat * 0.5 + Vector3.UP * 1.0, ground + flat * 0.5 + Vector3.UP * 1.0, across, 0.5, 1.0, CONCRETE)
					_slab(st, ground - flat * 0.22 + Vector3.UP * 2.6, ground + flat * 0.22 + Vector3.UP * 2.6, across, 0.2, 1.6, Color(0.27, 0.38, 0.33, 1.0))
			"fountain":
				if posmod(t.x + t.y, 3) == 0:
					var rim: float = minf(lane * 0.5, 1.2)
					_add_disc(st, ground.x, ground.y + 0.25, ground.z, rim, 14, CONCRETE)
					_add_disc(st, ground.x, ground.y + 0.3, ground.z, rim * 0.75, 14, Color(0.24, 0.52, 0.76, 1.0))
					_slab(st, ground - flat * 0.08 + Vector3.UP * 1.3, ground + flat * 0.08 + Vector3.UP * 1.3, across, 0.08, 1.0, Color(0.75, 0.88, 0.95, 1.0))


## The middle strip of a reshaped road, with the marks that say what it is.
func _emit_middle(st: SurfaceTool, t: Vector2i, c: Vector2, along: Vector2, across: Vector2, half: float, is_bridge: bool) -> void:
	var use: String = str(sim_world.road_graph.extras.middle[t])
	var ts: float = sim_world.terrain.tile_size
	_add_strip(st, t, c, along, ts * 0.5, half, 0.30, is_bridge, MIDDLE_COLORS[use])
	match use:
		"park":
			_add_strip(st, t, c, along, ts * 0.5, 0.22, 0.33, is_bridge, Color(0.72, 0.64, 0.48, 1.0))
		"cycle":
			for s_i: float in [-2.0, 2.0]:
				_add_strip(st, t, c + along * s_i, along, 0.8, 0.05, 0.33, is_bridge, PAINT)
		"parking":
			for s_i: float in [-3.0, -1.0, 1.0, 3.0]:
				_add_strip(st, t, c + along * s_i, across, half, 0.06, 0.33, is_bridge, PAINT)


## Where the dashed lines between lanes going the same way lie, beside the middle of a road with a planted middle.
static func _lane_lines(road_type: String, half_road: float) -> Array[float]:
	var count: int = int(LaneControl.LANES_OF.get(road_type, 2))
	var out: Array[float] = []
	for k: int in range(1, count):
		var off: float = 0.55 + (half_road - 0.55) * float(k) / float(count)
		out.append(off)
		out.append(-off)
	return out


## One piece of a strip that follows a curve: `half` wide on both sides of a line `shift` metres beside the middle.
func _ribbon_seg(st: SurfaceTool, t: Vector2i, at: PackedVector2Array, side: PackedVector2Array, i: int, half: float, y_off: float, col: Color, shift: float = 0.0, half_road: float = 0.0) -> void:
	# Corner order decides which side is drawn: this one faces up.
	for c: Vector2i in [Vector2i(0, -1), Vector2i(1, 1), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 1)]:
		var across: float = shift + half * float(c.y)
		var v: Vector2 = at[i + c.x] + side[i + c.x] * across
		if half_road > 0.0:
			st.set_uv(Vector2(across, half_road))
		st.set_color(col)
		st.add_vertex(Vector3(v.x, _sample_y(t, v.x, v.y, false) + y_off, v.y))
	st.set_uv(Vector2.ZERO)


func _bend_pivot(mask: int, x0: float, z0: float, ts: float) -> Vector2:
	match mask:
		3:
			return Vector2(x0 + ts, z0)
		6:
			return Vector2(x0 + ts, z0 + ts)
		12:
			return Vector2(x0, z0 + ts)
		9:
			return Vector2(x0, z0)
	return Vector2(-1.0e9, 0.0)


func _emit_arc(st: SurfaceTool, t: Vector2i, pivot: Vector2, cx: float, cz: float, r_in: float, r_out: float, y_off: float, is_bridge: bool, col: Color) -> void:
	var mid: float = atan2(cz - pivot.y, cx - pivot.x)
	var steps: int = 8
	var prev_in: Vector3 = Vector3.ZERO
	var prev_out: Vector3 = Vector3.ZERO
	for i: int in range(steps + 1):
		var a: float = mid - PI * 0.25 + PI * 0.5 * float(i) / float(steps)
		var dir: Vector2 = Vector2(cos(a), sin(a))
		var pi_: Vector2 = pivot + dir * r_in
		var po: Vector2 = pivot + dir * r_out
		var v_in: Vector3 = Vector3(pi_.x, _sample_y(t, pi_.x, pi_.y, is_bridge) + y_off, pi_.y)
		var v_out: Vector3 = Vector3(po.x, _sample_y(t, po.x, po.y, is_bridge) + y_off, po.y)
		if i > 0:
			st.set_color(col); st.add_vertex(prev_in)
			st.set_color(col); st.add_vertex(prev_out)
			st.set_color(col); st.add_vertex(v_out)
			st.set_color(col); st.add_vertex(prev_in)
			st.set_color(col); st.add_vertex(v_out)
			st.set_color(col); st.add_vertex(v_in)
		prev_in = v_in
		prev_out = v_out


func _emit_arrow(st: SurfaceTool, t: Vector2i, cx: float, cz: float, d: Vector2, is_bridge: bool) -> void:
	var side: Vector2 = Vector2(-d.y, d.x)
	var col: Color = Color(0.92, 0.91, 0.86, 0.75)
	var y: float = 0.26
	var tip: Vector2 = Vector2(cx, cz) + d * 2.3
	var base: Vector2 = Vector2(cx, cz) + d * 0.2
	_add_tri(st, t, tip, base + side * 1.05, base - side * 1.05, y, is_bridge, col)
	var tail: Vector2 = Vector2(cx, cz) - d * 2.0
	var q0: Vector2 = tail + side * 0.32
	var q1: Vector2 = tail - side * 0.32
	var q2: Vector2 = base - side * 0.32
	var q3: Vector2 = base + side * 0.32
	_add_tri(st, t, q0, q1, q2, y, is_bridge, col)
	_add_tri(st, t, q0, q2, q3, y, is_bridge, col)


func _add_tri(st: SurfaceTool, t: Vector2i, a: Vector2, b: Vector2, c: Vector2, y_off: float, is_bridge: bool, col: Color) -> void:
	for p: Vector2 in [a, b, c]:
		st.set_color(col)
		st.add_vertex(Vector3(p.x, _sample_y(t, p.x, p.y, is_bridge) + y_off, p.y))


func _emit_highway_marks(st: SurfaceTool, t: Vector2i, cx: float, cz: float, ts: float, mask: int, is_bridge: bool, four_lanes: bool = false) -> void:
	var white: Color = PAINT
	var barrier: Color = CONCRETE
	if mask == 10 or mask == 5:
		var ew: bool = mask == 10
		var hx: float = ts * 0.5 if ew else 0.45
		var hz: float = 0.45 if ew else ts * 0.5
		_add_sloped_rect(st, t, cx, cz, hx if ew else 0.45, hz if not ew else 0.45, 0.62, is_bridge, barrier)
		var edge: float = ts * 0.40
		# Dashed lines between the lanes: three lanes each way, or four on the expressway.
		var dashes: Array[float] = [ts * 0.2]
		if four_lanes:
			dashes = [ts * 0.15, ts * 0.27]
		for side: float in [-1.0, 1.0]:
			if ew:
				_add_sloped_rect(st, t, cx, cz + edge * side, ts * 0.5, 0.09, 0.235, is_bridge, white)
			else:
				_add_sloped_rect(st, t, cx + edge * side, cz, 0.09, ts * 0.5, 0.235, is_bridge, white)
			for off: float in dashes:
				if ew:
					_add_sloped_rect(st, t, cx, cz + off * side, ts * 0.12, 0.06, 0.235, is_bridge, white)
				else:
					_add_sloped_rect(st, t, cx + off * side, cz, 0.06, ts * 0.12, 0.235, is_bridge, white)


func _emit_tunnel_trace(st: SurfaceTool, t: Vector2i, ts: float, mask: int) -> void:
	var cx: float = float(t.x) * ts + ts * 0.5
	var cz: float = float(t.y) * ts + ts * 0.5
	var col: Color = Color(0.16, 0.17, 0.2, 0.0)
	var w: float = ts * 0.10
	_add_sloped_rect(st, t, cx, cz, w, w, 0.12, false, col)
	if (mask & 1) != 0:
		_add_sloped_rect(st, t, cx, cz - ts * 0.25, w, ts * 0.25, 0.12, false, col)
	if (mask & 4) != 0:
		_add_sloped_rect(st, t, cx, cz + ts * 0.25, w, ts * 0.25, 0.12, false, col)
	if (mask & 2) != 0:
		_add_sloped_rect(st, t, cx + ts * 0.25, cz, ts * 0.25, w, 0.12, false, col)
	if (mask & 8) != 0:
		_add_sloped_rect(st, t, cx - ts * 0.25, cz, ts * 0.25, w, 0.12, false, col)


func _emit_portal(st: SurfaceTool, t: Vector2i, cx: float, cz: float, ts: float, dir: Vector2i, is_bridge: bool) -> void:
	var y: float = _sample_y(t, cx, cz, is_bridge)
	var concrete: Color = Color("#9e9b93")
	var dark: Color = Color("#141517")
	var d: Vector3 = Vector3(float(dir.x), 0.0, float(dir.y))
	var side: Vector3 = Vector3(-d.z, 0.0, d.x)
	var at: Vector3 = Vector3(cx, y, cz) + d * (ts * 0.42)
	var half: float = StreetEdges.half_width(sim_world.road_graph.get_road_type(t), ts)
	var h: float = 2.5
	var thick: float = 0.55
	# Solid masonry arch with a dark recessed opening and wing walls at the entrance.
	for sign_: float in [-1.0, 1.0]:
		var base: Vector3 = at + side * (half + thick * 0.5) * sign_
		_bridge_rod(st, base, base + Vector3.UP * h, thick, concrete)
		_bridge_rod(st, base + Vector3.UP * 0.7 - d * 2.0, base + Vector3.UP * 1.4, 0.65, concrete)
	var crown: Vector3 = at + Vector3.UP * h
	for k: int in range(12):
		var a: float = PI * float(k) / 12.0
		var b: float = PI * float(k + 1) / 12.0
		var p: Vector3 = crown + side * cos(a) * half + Vector3.UP * sin(a) * 1.65
		var q: Vector3 = crown + side * cos(b) * half + Vector3.UP * sin(b) * 1.65
		_bridge_rod(st, p, q, thick, concrete)
		var middle: Vector3 = at + d * 0.28
		_quad(st, middle, p + d * 0.28, q + d * 0.28, middle, dark)
	# The lower part of the entrance is recessed too.
	_quad(st, at - side * half + d * 0.29, at + side * half + d * 0.29,
		crown + side * half + d * 0.29, crown - side * half + d * 0.29, dark)


## Bridges and ramps: parapets, the edge of the deck, and what holds it up. A low deck stands on a solid bank wall, a high one on piers.
func _emit_bridge_structure(st: SurfaceTool, t: Vector2i, cx: float, cz: float, ts: float, mask: int, col: Color, supported: bool) -> void:
	var hw: float = ts * 0.5
	# A bridge with approved model parts is drawn from them (parapets, deck and supports are in the models).
	if _queue_bridge_models(t, cx, cz, ts, mask):
		return
	# Side parapets/railings along open edges
	if (mask & 1) == 0:
		_emit_beam(st, t, Vector3(cx, 0.65, cz - hw + 0.18), Vector3(ts, 1.1, 0.28), col)
	if (mask & 4) == 0:
		_emit_beam(st, t, Vector3(cx, 0.65, cz + hw - 0.18), Vector3(ts, 1.1, 0.28), col)
	if (mask & 2) == 0:
		_emit_beam(st, t, Vector3(cx + hw - 0.18, 0.65, cz), Vector3(0.28, 1.1, ts), col)
	if (mask & 8) == 0:
		_emit_beam(st, t, Vector3(cx - hw + 0.18, 0.65, cz), Vector3(0.28, 1.1, ts), col)
	_emit_beam(st, t, Vector3(cx, -0.35, cz), Vector3(ts, 0.9, ts), col.darkened(0.14))
	_emit_bridge_style(st, t, cx, cz, ts, mask)
	if not supported:
		return
	var terrain: TerrainMap = sim_world.terrain
	var ground: float = terrain.get_tile_height(t.x, t.y)
	var clear: float = _cur_ry - maxf(ground, terrain.sea_level)
	var ew: bool = (mask & 10) != 0
	if clear < LOW_DECK_M and not terrain.is_water_tile(t.x, t.y):
		var tall: float = _cur_ry - ground + 2.0
		_emit_beam(st, t, Vector3(cx, -0.2 - tall * 0.5, cz), Vector3(ts if ew else ts * 0.94, tall, ts * 0.94 if ew else ts), col.darkened(0.08))
	elif (t.x + t.y) % 2 == 0:
		# One broad pier under every second tile, with a wider head that carries the deck.
		var foot: float = ground - 1.0
		var wide: Vector3 = Vector3(1.0, 1.0, ts * 0.62) if ew else Vector3(ts * 0.62, 1.0, 1.0)
		_emit_box(st, Vector3(cx, (_cur_ry - 1.2 + foot) * 0.5, cz), Vector3(wide.x, _cur_ry - 1.2 - foot, wide.z), col.darkened(0.16))
		_emit_box(st, Vector3(cx, _cur_ry - 1.15, cz), Vector3(1.5, 0.8, ts * 0.92) if ew else Vector3(ts * 0.92, 0.8, 1.5), col.darkened(0.08))


## Bridge GLB model integration: loads approved bridge models and adds their geometry to the road chunk mesh.
func _bridge_look(t: Vector2i) -> String:
	var rg: RoadGraph = sim_world.road_graph
	var stored: String = str(rg.extras.bridge_style.get(t, BridgeTypes.DEFAULT))
	return BridgeModels.look_of(stored, rg.get_road_type(t), rg.extras.rail.has(t))


func _emit_bridge_style(st: SurfaceTool, t: Vector2i, cx: float, cz: float, ts: float, mask: int) -> void:
	# The bridge types without model parts keep their built-in shapes. Types with model parts are queued by _queue_bridge_models.
	var id: String = _bridge_look(t)
	if id == BridgeTypes.DEFAULT or BridgeModels.has_bridge_models(id):
		return
	_emit_bridge_style_legacy(st, t, cx, cz, ts, mask, id)


func _is_deck(n: Vector2i) -> bool:
	var rg: RoadGraph = sim_world.road_graph
	return rg.has_road(n) and rg.get_level(n) == RoadGraph.LEVEL_BRIDGE or rg.extras.span.has(n)


## Queues the approved model parts of this bridge tile (end, span, pier, tower), drawn after the chunk by _apply_bridge_models.
## False when the tile is a junction or a bend, or its type has no model: it then keeps the built-in drawing.
func _queue_bridge_models(t: Vector2i, cx: float, cz: float, ts: float, mask: int) -> bool:
	var style: String = _bridge_look(t)
	if not BridgeModels.has_bridge_models(style) or is_nan(_cur_ry):
		return false
	var ns: bool = (mask & 5) != 0 and (mask & 10) == 0
	var ew: bool = (mask & 10) != 0 and (mask & 5) == 0
	if not ns and not ew:
		return false
	var dir: Vector2i = Vector2i(1, 0) if ew else Vector2i(0, 1)
	var back: int = 0
	while back < 24 and _is_deck(t - dir * (back + 1)):
		back += 1
	var ahead: int = 0
	while ahead < 24 and _is_deck(t + dir * (ahead + 1)):
		ahead += 1
	var along: Vector3 = Vector3(float(dir.x), 0.0, float(dir.y))
	var across: Vector3 = Vector3.UP.cross(along)
	var hw: float = StreetEdges.half_width(sim_world.road_graph.get_road_type(t), ts)
	var sx: float = clampf((2.0 * hw + 1.5) / BridgeModels.MODEL_WIDTH, 0.55, 2.6)
	var at: Vector3 = Vector3(cx, _cur_ry, cz)
	var part: String = "span"
	var facing: Vector3 = along
	if back == 0 and ahead > 0:
		part = "end"
		facing = -along # the end piece faces away from the bridge
	elif ahead == 0 and back > 0:
		part = "end"
	_bridge_places.append({"style": style, "part": part, "xf": Transform3D(Basis(across * sx if facing == along else -across * sx, Vector3.UP, facing), at)})
	var ground: float = minf(sim_world.terrain.get_tile_height(t.x, t.y), sim_world.terrain.sea_level)
	if (t.x + t.y) % 2 == 0 and _cur_ry - ground > 3.0:
		var sy: float = clampf((_cur_ry - ground) / BridgeModels.PIER_HEIGHT, 0.3, 4.0)
		_bridge_places.append({"style": style, "part": "pier", "xf": Transform3D(Basis(across * sx, Vector3.UP * sy, along), at)})
	var towers: String = BridgeModels.tower_mode(style)
	var length: int = back + ahead + 1
	if length >= 5 and ((towers == "ends" and (back == 1 or ahead == 1)) or (towers == "mid" and (back == ahead or back == ahead + 1))):
		_bridge_places.append({"style": style, "part": "tower", "xf": Transform3D(Basis(across * sx, Vector3.UP, along), at)})
	return true


## Puts the queued model parts of a chunk into the scene: one group per part, with the near model close up and the simple ones further away.
func _apply_bridge_models(chunk_coord: Vector2i) -> void:
	if _model_nodes.has(chunk_coord):
		(_model_nodes[chunk_coord] as Node3D).queue_free()
		_model_nodes.erase(chunk_coord)
	if _bridge_places.is_empty():
		return
	var root: Node3D = Node3D.new()
	root.name = "BridgeModels_%d_%d" % [chunk_coord.x, chunk_coord.y]
	add_child(root)
	_model_nodes[chunk_coord] = root
	var groups: Dictionary = {} # "style|part" -> Array[Transform3D]
	for place_v: Variant in _bridge_places:
		var place: Dictionary = place_v as Dictionary
		var key: String = "%s|%s" % [place["style"], place["part"]]
		if not groups.has(key):
			var fresh: Array[Transform3D] = []
			groups[key] = fresh
		(groups[key] as Array[Transform3D]).append(place["xf"] as Transform3D)
	for key_v: Variant in groups.keys():
		var bits: PackedStringArray = str(key_v).split("|")
		var xforms: Array[Transform3D] = groups[key_v] as Array[Transform3D]
		for lv: Array in [["near", 0.0, 110.0], ["mid", 110.0, 260.0], ["far", 260.0, 0.0]]:
			var parts: Dictionary = BridgeModels.bridge_parts(bits[0], str(lv[0]))
			var mesh: ArrayMesh = parts.get(bits[1]) as ArrayMesh
			if mesh == null:
				continue
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = xforms.size()
			for i: int in range(xforms.size()):
				mm.set_instance_transform(i, xforms[i])
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mmi.name = "%s_%s" % [str(key_v).replace("|", "_"), str(lv[0])]
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if str(lv[0]) != "far" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)
			ViewScale.set_range(mmi, float(lv[1]), float(lv[2]))


## Legacy geometric bridge drawing for styles without GLB models.
func _emit_bridge_style_legacy(st: SurfaceTool, t: Vector2i, cx: float, cz: float, ts: float, mask: int, id: String) -> void:
	var ew: bool = (mask & 10) != 0
	var along: Vector3 = Vector3.RIGHT if ew else Vector3.BACK
	var across: Vector3 = Vector3.BACK if ew else Vector3.RIGHT
	var r_type: String = sim_world.road_graph.get_road_type(t)
	if _cur_flat and sim_world.road_graph.extras.span.has(t):
		var flanks: Array[Vector2i] = sim_world.road_graph.span_flanks(t)
		if not flanks.is_empty():
			r_type = sim_world.road_graph.get_road_type(flanks[0])
	var width: float = StreetEdges.half_width(r_type, ts)
	var center: Vector3 = Vector3(cx, _cur_ry + 0.2, cz)
	var tint: Color = Color("#866e56") if id == "trestle" else Color("#aab2b4")
	if id in ["stone", "arch", "viaduct", "causeway", "trestle"]:
		for side: float in [-1.0, 1.0]:
			var base: Vector3 = center + across * width * side
			for j: int in range(4):
				var a: float = -ts * 0.5 + ts * float(j) / 4.0
				var b: float = a + ts * 0.25
				var y1: float = -0.8 - (1.0 - sin(PI * float(j) / 4.0)) * 2.3
				var y2: float = -0.8 - (1.0 - sin(PI * float(j+1) / 4.0)) * 2.3
				if id == "causeway":
					y1 = -1.8
					y2 = -1.8
				elif id == "trestle":
					y1 = -0.8 if j % 2 == 0 else -3.0
					y2 = -3.0 if j % 2 == 0 else -0.8
				_bridge_rod(st, base + along * a + Vector3.UP * y1, base + along * b + Vector3.UP * y2, 0.48, tint)
	else:
		var h: float = 3.1 if id in ["truss", "cantilever"] else 5.4
		for side: float in [-1.0, 1.0]:
			var base: Vector3 = center + across * width * side
			var left: Vector3 = base - along * ts * 0.5
			var right: Vector3 = base + along * ts * 0.5
			if id in ["truss", "cantilever"]:
				_bridge_rod(st, left + Vector3.UP * h, right + Vector3.UP * h, 0.25, tint)
				_bridge_rod(st, left, base + Vector3.UP * h, 0.25, tint)
				_bridge_rod(st, base + Vector3.UP * h, right, 0.25, tint)
				_bridge_rod(st, left, left + Vector3.UP * h, 0.25, tint)
			else:
				var top: Vector3 = base + Vector3.UP * h
				_bridge_rod(st, base, top, 0.55, tint)
				_bridge_rod(st, top, left, 0.15, tint)
				_bridge_rod(st, top, right, 0.15, tint)
		if id in ["lift", "drawbridge"]:
			_bridge_rod(st, center - across * width + Vector3.UP * h, center + across * width + Vector3.UP * h, 0.38, tint)

func _bridge_rod(st: SurfaceTool, a: Vector3, b: Vector3, width: float, col: Color) -> void:
	var direction: Vector3 = (b - a).normalized()
	var side: Vector3 = direction.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	var up: Vector3 = side.cross(direction).normalized()
	var xf: Transform3D = Transform3D(Basis(side, up, direction), (a + b) * 0.5)
	TransitModels.box(st, xf, Vector3.ZERO, Vector3(width, width, a.distance_to(b)), col)


func _sample_y(t: Vector2i, wx: float, wz: float, is_bridge: bool) -> float:
	var ts: float = sim_world.terrain.tile_size
	if t == NOT_A_TILE:
		t = Vector2i(clampi(floori(wx / ts), 0, sim_world.width - 1), clampi(floori(wz / ts), 0, sim_world.height - 1))
	var u: float = clampf(wx / ts - float(t.x), 0.0, 1.0)
	var v: float = clampf(wz / ts - float(t.y), 0.0, 1.0)
	if is_bridge:
		if _cur_flat:
			return _cur_ry
		return sim_world.road_graph.raised_at(t, u, v, sim_world.terrain)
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


## A box that lies along the deck of a raised tile; its middle's height counts from the deck.
func _emit_beam(st: SurfaceTool, t: Vector2i, center: Vector3, sz: Vector3, col: Color) -> void:
	_box_tile = t
	_emit_box(st, center, sz, col)
	_box_tile = NOT_A_TILE


func _emit_box(st: SurfaceTool, center: Vector3, sz: Vector3, col: Color) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	st.set_smooth_group(-1) # every face flat
	var p: Array[Vector3] = [
		center + Vector3(-hx, -hy, -hz), center + Vector3(hx, -hy, -hz),
		center + Vector3(hx, -hy, hz), center + Vector3(-hx, -hy, hz),
		center + Vector3(-hx, hy, -hz), center + Vector3(hx, hy, -hz),
		center + Vector3(hx, hy, hz), center + Vector3(-hx, hy, hz),
	]
	if _box_tile != NOT_A_TILE:
		for i: int in range(p.size()):
			p[i].y += _sample_y(_box_tile, p[i].x, p[i].z, true)
	for face: Array in [[4, 5, 6, 7], [3, 2, 6, 7], [1, 0, 4, 5], [2, 1, 5, 6], [0, 3, 7, 4]]:
		st.set_color(col); st.add_vertex(p[face[0]])
		st.set_color(col); st.add_vertex(p[face[1]])
		st.set_color(col); st.add_vertex(p[face[2]])
		st.set_color(col); st.add_vertex(p[face[0]])
		st.set_color(col); st.add_vertex(p[face[2]])
		st.set_color(col); st.add_vertex(p[face[3]])
	st.set_smooth_group(0)
