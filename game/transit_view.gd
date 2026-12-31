class_name TransitView
extends Node3D
## Draws public transport in the city: the route of each line, its stops with people waiting, and the vehicles that run along it.

const TunnelPortal := preload("res://game/tunnel_portal.gd")
const ROUTE_LIFT_M: float = 0.55
const TRAIN_LIFT_M: float = 0.45
const MAX_VISIBLE_VEHICLES: int = 8
const VEHICLE_KPH_VISUAL: Dictionary = {"bus": 22.0, "tram": 24.0, "metro": 40.0, "train": 55.0, "highspeed": 120.0, "monorail": 50.0, "ferry": 18.0, "skytrain": 95.0, "skybridge": 8.0}
## Height of a rail bridge above the sea, and the tiles a train takes to climb to it.
const RAIL_BRIDGE_M: float = 3.0
const RAIL_CLIMB_TILES: int = 4
## How far above its street a raised railway runs.
const RAISED_M: float = 6.0

var sim_world: SimWorld
var _portals: Array[Node] = []
## Says whether the player is working on transit. The coloured route lines show only then; rails and track always.
var routes_wanted: Callable
var _route_mi: MeshInstance3D
var _track_mi: MeshInstance3D
var _stops_mi: MeshInstance3D
var _vehicle_nodes: Array[Dictionary] = [] # {"node", "line", "offset", "length"}
var _shared_mat: StandardMaterial3D
var _built_revision: int = -1
var _built_riders: float = -1.0
var _rebuild_wait: float = 0.0
var _time: float = 0.0
var _routes: Dictionary = {} # line id -> {"pts": PackedVector3Array, "cum": PackedFloat32Array}


func setup(p_world: SimWorld) -> void:
	if sim_world != null:
		if sim_world.road_tiles_changed.is_connected(_road_changed):
			sim_world.road_tiles_changed.disconnect(_road_changed)
		if sim_world.wide.terrain_changed.is_connected(_terrain_changed):
			sim_world.wide.terrain_changed.disconnect(_terrain_changed)
	sim_world = p_world
	sim_world.road_tiles_changed.connect(_road_changed)
	sim_world.wide.terrain_changed.connect(_terrain_changed)
	_ensure_nodes()
	_built_revision = -1
	_rebuild()


func _ensure_nodes() -> void:
	if _shared_mat != null:
		return
	_shared_mat = StandardMaterial3D.new()
	_shared_mat.vertex_color_use_as_albedo = true
	_shared_mat.vertex_color_is_srgb = true
	_shared_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_shared_mat.roughness = 0.8
	_route_mi = MeshInstance3D.new()
	_route_mi.name = "Routes"
	_route_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_route_mi)
	_track_mi = MeshInstance3D.new()
	_track_mi.name = "Tracks"
	_track_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_track_mi)
	_stops_mi = MeshInstance3D.new()
	_stops_mi.name = "Stops"
	add_child(_stops_mi)


func _process(delta: float) -> void:
	if sim_world == null:
		return
	_time += delta
	_route_mi.visible = routes_wanted.is_valid() and bool(routes_wanted.call())
	_rebuild_wait -= delta
	if _rebuild_wait <= 0.0:
		_rebuild_wait = 0.5
		if sim_world.transit.revision() != _built_revision or absf(sim_world.transit.total_daily_riders - _built_riders) > 0.5:
			_rebuild()
	_move_vehicles()


func _rebuild() -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	_built_revision = sim_world.transit.revision()
	_built_riders = sim_world.transit.total_daily_riders
	for entry: Dictionary in _vehicle_nodes:
		(entry["node"] as Node3D).queue_free()
	_vehicle_nodes.clear()
	_routes.clear()
	var route_st: SurfaceTool = SurfaceTool.new()
	route_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	route_st.set_smooth_group(-1)
	var track_st: SurfaceTool = SurfaceTool.new()
	track_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	track_st.set_smooth_group(-1)
	var any_track: bool = false
	var stop_st: SurfaceTool = SurfaceTool.new()
	stop_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	stop_st.set_smooth_group(-1)
	var any_route: bool = false
	var any_stop: bool = false
	for line_v: Variant in sim_world.transit.lines.values():
		var line: Dictionary = line_v as Dictionary
		var mode: String = str(line["mode"])
		var def: Dictionary = sim_world.transit.get_def(mode)
		var col: Color = Color(str(def.get("color", "#ffffff")))
		var pts: PackedVector3Array = _route_points(line)
		if pts.size() < 2:
			continue
		var cum: PackedFloat32Array = PackedFloat32Array()
		cum.resize(pts.size())
		var total: float = 0.0
		for i: int in range(pts.size()):
			if i > 0:
				total += pts[i].distance_to(pts[i - 1])
			cum[i] = total
		_routes[int(line["id"])] = {"pts": pts, "cum": cum}
		if mode == "skybridge":
			# Part of the towers, not a route mark: it stays in the picture when the route lines are hidden.
			_emit_sky_bridge(stop_st, pts, col)
			any_stop = true
		elif mode == "skytrain":
			_emit_sky_line(stop_st, line, pts, col)
			any_stop = true
		else:
			if TransitSystem.RAILWAY_MODES.has(mode) and str(line.get("place", "")) != "under":
				TransitModels.railway(track_st, pts)
				_emit_rail_piers(track_st, line)
				any_track = true
			elif TransitSystem.RAILWAY_MODES.has(mode):
				any_track = _emit_under_bridge(track_st, line) or any_track
			elif mode == "monorail":
				_emit_beam(track_st, pts)
				_emit_rail_piers(track_st, line)
				any_track = true
			elif mode == "tram":
				_emit_tram_rails(track_st, pts)
				any_track = true
			_emit_ribbon(route_st, pts, mode, col, bool(line.get("broken", false)))
			any_route = true
		var stops: Array = line["stops"] as Array
		var riders: Array = line["stop_riders"] as Array
		for i: int in range(stops.size() if mode != "skybridge" else 0):
			var waiting: float = float(riders[i]) if i < riders.size() else 0.0
			var at_stop: Vector2i = stops[i] as Vector2i
			var heading: Vector3 = _heading(line["path"] as Array, at_stop)
			if mode == "monorail" or (TransitSystem.RAILWAY_MODES.has(mode) and sim_world.road_graph.has_road(at_stop) and str(line.get("place", "")) != "under"):
				var where: int = (line["path"] as Array).find(at_stop)
				_emit_road_station(stop_st, at_stop, col, heading, _line_heights(line)[where] if where >= 0 else _tile_y(at_stop))
			else:
				_emit_stop(stop_st, at_stop, mode, col, waiting, i, heading)
			any_stop = true
		_spawn_vehicles(line, mode, col, total)
	# A paid-for first bus stop is a physical stop even before its partner
	# exists. Use the same shelter as an active line, without phantom riders.
	var bus_color: Color = Color(str(sim_world.transit.get_def("bus").get("color", "#ffffff")))
	for waiting: Variant in sim_world.transit.pending_stops:
		var tile: Vector2i = waiting as Vector2i
		if not sim_world.road_graph.has_road(tile) or sim_world.transit._has_stop("bus", tile):
			continue
		_emit_stop(stop_st, tile, "bus", bus_color, 0.0, 0, Vector3.RIGHT)
		any_stop = true
	if any_route:
		route_st.generate_normals()
		_route_mi.mesh = route_st.commit()
		_route_mi.material_override = _shared_mat
	else:
		_route_mi.mesh = null
	for corr_v: Variant in sim_world.transit.external_rails:
		var corr: Dictionary = corr_v as Dictionary
		var path: Array = corr.get("path", []) as Array
		if path.size() < 2:
			continue
		var fake_line: Dictionary = {"mode": "train", "place": "middle", "path": path}
		var corr_pts: PackedVector3Array = _route_points(fake_line)
		var offsets: PackedVector2Array = corr.get("offsets", PackedVector2Array())
		if offsets.size() == path.size():
			# A region railway follows the map's curve, not the staircase of its tiles.
			var ts: float = sim_world.terrain.tile_size
			corr_pts.clear()
			var heights: PackedFloat32Array = _line_heights(fake_line)
			for i: int in range(path.size()):
				var t: Vector2i = path[i] as Vector2i
				corr_pts.append(Vector3((float(t.x) + 0.5 + offsets[i].x) * ts, heights[i], (float(t.y) + 0.5 + offsets[i].y) * ts))
		if corr_pts.size() >= 2:
			TransitModels.railway(track_st, corr_pts)
			_emit_rail_piers(track_st, fake_line)
			any_track = true
	if any_track:
		track_st.generate_normals()
		_track_mi.mesh = track_st.commit()
		_track_mi.material_override = _shared_mat
	else:
		_track_mi.mesh = null
	_add_portals()
	if any_stop:
		stop_st.generate_normals()
		_stops_mi.mesh = stop_st.commit()
		_stops_mi.material_override = _shared_mat
	else:
		_stops_mi.mesh = null


## The line as drawn, in the world, heights and all.
func route_points(line_id: int) -> PackedVector3Array:
	return (_routes[line_id] as Dictionary)["pts"] as PackedVector3Array if _routes.has(line_id) else PackedVector3Array()


func _tile_y(t: Vector2i) -> float:
	var raised: float = sim_world.road_graph.raised_y(t, sim_world.terrain)
	if not is_nan(raised):
		return raised
	return maxf(sim_world.terrain.get_tile_height(t.x, t.y), sim_world.terrain.sea_level)


func _route_points(line: Dictionary) -> PackedVector3Array:
	var ts: float = sim_world.terrain.tile_size
	var mode: String = str(line["mode"])
	var pts: PackedVector3Array = PackedVector3Array()
	if mode == "skytrain":
		return _smooth(_rail_points(line))
	if mode == "skybridge":
		for s_v: Variant in (line["stops"] as Array):
			var s: Vector2i = s_v as Vector2i
			pts.append(Vector3((float(s.x) + 0.5) * ts, _tile_y(s) + _bridge_height(s), (float(s.y) + 0.5) * ts))
		return pts
	var heights: PackedFloat32Array = _line_heights(line) if mode in ["train", "highspeed", "monorail"] else PackedFloat32Array()
	for k: int in range((line["path"] as Array).size()):
		var t: Vector2i = (line["path"] as Array)[k] as Vector2i
		var y: float = heights[k] if mode in ["train", "highspeed", "monorail"] else _tile_y(t) + ROUTE_LIFT_M
		if mode == "ferry":
			y = sim_world.terrain.sea_level + 0.2
		pts.append(Vector3((float(t.x) + 0.5) * ts, y, (float(t.y) + 0.5) * ts))
	return _smooth(pts)


## A raised line keeps well clear of the street all the way; the others follow _train_heights.
func _line_heights(line: Dictionary) -> PackedFloat32Array:
	var out: PackedFloat32Array = _train_heights(line["path"] as Array)
	if str(line.get("place", "")) == "raised" or str(line["mode"]) == "monorail":
		for i: int in range(out.size()):
			var at: Vector2i = (line["path"] as Array)[i] as Vector2i
			out[i] += RAISED_M
			for axis: int in [Flyovers.EAST_WEST, Flyovers.NORTH_SOUTH]:
				var rise: Vector2 = Flyovers.deck_heights(sim_world.road_graph, at, axis)
				out[i] = maxf(out[i], _tile_y(at) + TRAIN_LIFT_M + RAISED_M + maxf(rise.x, rise.y)) # a third storey
	return out


## Rail heights along a train line: on the ground, raised over water, and climbing to the bridge over a few tiles.
func _train_heights(path: Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for t_v: Variant in path:
		var t: Vector2i = t_v as Vector2i
		var y: float = _tile_y(t) + TRAIN_LIFT_M
		if sim_world.terrain.is_water_tile(t.x, t.y):
			y = sim_world.terrain.sea_level + RAIL_BRIDGE_M
		out.append(y)
	_level_bores(path, out)
	var climb: float = RAIL_BRIDGE_M / float(RAIL_CLIMB_TILES)
	for i: int in range(1, out.size()):
		out[i] = maxf(out[i], out[i - 1] - climb)
	for i: int in range(out.size() - 2, -1, -1):
		out[i] = maxf(out[i], out[i + 1] - climb)
	return out


## The railway's tunnel tiles on this map.
func _bore_tiles() -> Dictionary:
	var out: Dictionary = {}
	for corr: Dictionary in sim_world.transit.external_rails:
		var bore: PackedByteArray = corr.get("bore", PackedByteArray())
		for i: int in range(bore.size()):
			if bore[i] == 1:
				out[(corr["path"] as Array)[i]] = true
	return out


## Through a mountain the rails run straight from mouth to mouth, under the ground.
func _level_bores(path: Array, out: PackedFloat32Array) -> void:
	var bores: Dictionary = _bore_tiles()
	var i: int = 0
	while i < out.size() and not bores.is_empty():
		if not bores.has(path[i]):
			i += 1
			continue
		var first: int = i
		while i < out.size() and bores.has(path[i]):
			i += 1
		var a: float = out[first - 1] if first > 0 else (out[i] if i < out.size() else out[first])
		var b: float = out[i] if i < out.size() else a
		for k: int in range(first, i):
			out[k] = minf(out[k], lerpf(a, b, float(k - first + 1) / float(i - first + 1)))


## A stone mouth wherever the region's highway or railway goes into a mountain.
func _add_portals() -> void:
	for old: Node in _portals:
		old.queue_free()
	_portals.clear()
	var rg: RoadGraph = sim_world.road_graph
	var ts: float = sim_world.terrain.tile_size
	for t: Vector2i in rg.extras.historic:
		if rg.get_level(t) != RoadGraph.LEVEL_TUNNEL:
			continue
		for d: Vector2i in RoadGraph.DIRS:
			var n: Vector2i = t + d
			if rg.road_tiles.has(n) and rg.get_level(n) == RoadGraph.LEVEL_RAMP and rg.extras.historic.has(n):
				_add_portal(n, t, ts * 0.62)
	var bores: Dictionary = _bore_tiles()
	for corr: Dictionary in sim_world.transit.external_rails:
		var path: Array = corr["path"]
		for i: int in range(1, path.size()):
			if bores.has(path[i]) != bores.has(path[i - 1]):
				var inside: int = i if bores.has(path[i]) else i - 1
				_add_portal(path[2 * i - 1 - inside], path[inside], ts * 0.45)


func _add_portal(open: Vector2i, inside: Vector2i, half: float) -> void:
	var ts: float = sim_world.terrain.tile_size
	var at: Vector2 = (Vector2(open) + Vector2(inside) + Vector2.ONE) * 0.5 * ts
	var y: float = maxf(sim_world.terrain.get_tile_height(open.x, open.y), sim_world.terrain.sea_level)
	var mouth: MeshInstance3D = TunnelPortal.node(Vector3(at.x, y - 0.3, at.y), Vector2(inside - open).normalized(), half)
	add_child(mouth)
	_portals.append(mouth)


## Piers under every third tile of a rail bridge.
func _emit_rail_piers(st: SurfaceTool, line: Dictionary) -> void:
	var path: Array = line["path"] as Array
	var ts: float = sim_world.terrain.tile_size
	var heights: PackedFloat32Array = _line_heights(line)
	var raised: bool = str(line.get("place", "")) == "raised" or str(line["mode"]) == "monorail"
	var col: Color = Color(0.5, 0.49, 0.46)
	for i: int in range(0, path.size(), 3):
		var t: Vector2i = path[i] as Vector2i
		if not sim_world.terrain.is_water_tile(t.x, t.y) and not (raised and not sim_world.road_graph.is_junction(t)):
			continue
		var c: Vector3 = Vector3((float(t.x) + 0.5) * ts, 0.0, (float(t.y) + 0.5) * ts)
		var low: float = sim_world.terrain.get_tile_height(t.x, t.y)
		var top: float = heights[i] - 0.1
		if raised and sim_world.road_graph.has_road(t):
			# One slim pillar in the middle of the street, between the lanes.
			TransitModels.box(st, Transform3D.IDENTITY, Vector3(c.x, (low + top) * 0.5, c.z), Vector3(0.8, top - low, 0.8), col)
			continue
		for side: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var across: Vector3 = Vector3(side.z, 0.0, -side.x) * 0.9
			var a: Vector3 = c + side * 0.9 - across
			var b: Vector3 = c + side * 0.9 + across
			_quad(st, a + Vector3.UP * low, b + Vector3.UP * low, b + Vector3.UP * top, a + Vector3.UP * top, col)


## How high up a tower its transport level is, where the sky bridge leaves it.
func _bridge_height(t: Vector2i) -> float:
	var levels: Array[int] = FutureLandmarks.unpack_levels(Extensions.stack_variant(Extensions.building_at(sim_world, t)))
	var at: int = maxi(0, levels.find(FutureLandmarks.SECTIONS.find("sky_transport")))
	return FutureLandmarks.PODIUM_H + (float(at) + 0.3) * FutureLandmarks.SECTION_H


func _rail_points(line: Dictionary) -> PackedVector3Array:
	var ts: float = sim_world.terrain.tile_size
	var ground: PackedFloat32Array = PackedFloat32Array()
	for t_v: Variant in (line["path"] as Array):
		ground.append(_street_y(t_v as Vector2i))
	var rail: PackedFloat32Array = SkyTrain.rail_heights(ground)
	var pts: PackedVector3Array = PackedVector3Array()
	for i: int in range(rail.size()):
		var t: Vector2i = (line["path"] as Array)[i] as Vector2i
		pts.append(Vector3((float(t.x) + 0.5) * ts, rail[i], (float(t.y) + 0.5) * ts))
	return pts


## The road or the bridge it is on, and the open ground where the road dives into a tunnel.
func _street_y(t: Vector2i) -> float:
	return maxf(_tile_y(t), maxf(sim_world.terrain.get_tile_height(t.x, t.y), sim_world.terrain.sea_level))


## The rail, its legs beside the lanes and the stations. Junctions stay free of legs.
func _emit_sky_line(st: SurfaceTool, line: Dictionary, pts: PackedVector3Array, col: Color) -> void:
	if bool(line.get("broken", false)):
		col = Color(0.8, 0.2, 0.2)
	SkyTrain.rail(st, pts, col)
	var path: Array = line["path"] as Array
	var plain: PackedVector3Array = _rail_points(line)
	var reach: float = sim_world.terrain.tile_size * 0.47
	var last_leg: int = -SkyTrain.LEG_EVERY
	for i: int in range(path.size()):
		var t: Vector2i = path[i] as Vector2i
		var to: Vector3 = plain[mini(i + 1, plain.size() - 1)] - plain[maxi(i - 1, 0)]
		var along: Vector3 = Vector3(to.x, 0.0, to.z).normalized()
		if (line["stops"] as Array).has(t):
			if absf(along.x) > 0.01 and absf(along.z) > 0.01: # on a corner the station lines up with the street it leaves by
				var on: Vector3 = plain[mini(i + 1, plain.size() - 1)] - plain[i]
				along = Vector3(on.x, 0.0, on.z).normalized()
			SkyTrain.station(st, plain[i], _street_y(t), along, reach, col)
			last_leg = i
		elif i - last_leg >= SkyTrain.LEG_EVERY and not sim_world.road_graph.is_junction(t) and not sim_world.road_graph.extras.span.has(t) and (absf(along.x) < 0.01 or absf(along.z) < 0.01):
			SkyTrain.legs(st, plain[i], _street_y(t), along, reach)
			last_leg = i


## Rounds the corners of a tile-by-tile path so vehicles turn instead of snapping.
func _smooth(pts: PackedVector3Array) -> PackedVector3Array:
	if pts.size() < 3:
		return pts
	var out: PackedVector3Array = PackedVector3Array()
	out.append(pts[0])
	for i: int in range(1, pts.size() - 1):
		var a: Vector3 = pts[i].lerp(pts[i - 1], 0.5)
		var b: Vector3 = pts[i].lerp(pts[i + 1], 0.5)
		var d_in: Vector3 = (pts[i] - pts[i - 1]).normalized()
		var d_out: Vector3 = (pts[i + 1] - pts[i]).normalized()
		if d_in.dot(d_out) > 0.99:
			out.append(pts[i])
			continue
		for s: int in range(0, 5):
			var f: float = float(s) / 4.0
			out.append(a.lerp(pts[i], f).lerp(pts[i].lerp(b, f), f))
	out.append(pts[pts.size() - 1])
	return out


func _emit_ribbon(st: SurfaceTool, pts: PackedVector3Array, mode: String, col: Color, broken: bool) -> void:
	var half: float = 0.4 if mode == "bus" else (0.25 if mode == "tram" else 0.9)
	if mode == "metro":
		half = 0.6
	if broken:
		col = Color(0.8, 0.2, 0.2)
	var dash: bool = mode == "metro" or mode == "ferry"
	var run: float = 0.0
	for i: int in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var seg: float = a.distance_to(b)
		if seg < 0.001:
			continue
		var along: Vector3 = (b - a) / seg
		var side: Vector3 = Vector3(-along.z, 0.0, along.x)
		var visible_seg: bool = not dash or int(run / 4.0) % 2 == 0
		run += seg
		if not visible_seg:
			continue
		var c: Color = col
		if mode == "metro":
			c = Color(col.r, col.g, col.b, 1.0).lerp(Color(0.1, 0.1, 0.12), 0.25)
		_quad(st, a - side * half, b - side * half, b + side * half, a + side * half, c)


## The covered walkway between two towers' transport levels: a deck, rails and a roof, open so the pods show.
func _emit_sky_bridge(st: SurfaceTool, pts: PackedVector3Array, col: Color) -> void:
	for i: int in range(1, pts.size()):
		var length: float = pts[i - 1].distance_to(pts[i])
		if length < 0.001:
			continue
		var along: Vector3 = (pts[i] - pts[i - 1]) / length
		var side: Vector3 = Vector3.UP.cross(along).normalized()
		var xf: Transform3D = Transform3D(Basis(side, along.cross(side), along), (pts[i - 1] + pts[i]) * 0.5)
		TransitModels.box(st, xf, Vector3(0.0, -0.7, 0.0), Vector3(7.0, 1.4, length), TransitModels.WHITE)
		TransitModels.box(st, xf, Vector3(0.0, 3.0, 0.0), Vector3(7.0, 0.7, length), col)
		for sgn: float in [-3.3, 3.3]:
			TransitModels.box(st, xf, Vector3(sgn, 0.5, 0.0), Vector3(0.3, 1.0, length), col)


## Two steel rails along a tram route, on top of the road.
func _emit_tram_rails(st: SurfaceTool, pts: PackedVector3Array) -> void:
	var lift: Vector3 = Vector3(0.0, 0.05, 0.0)
	for i: int in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		if a.distance_to(b) < 0.001:
			continue
		var along: Vector3 = (b - a).normalized()
		var side: Vector3 = Vector3(-along.z, 0.0, along.x)
		for sgn: float in [-0.72, 0.72]:
			TransitModels.quad(st, a + side * (sgn - 0.07) + lift, a + side * (sgn + 0.07) + lift, b + side * (sgn + 0.07) + lift, b + side * (sgn - 0.07) + lift, Vector3.UP, Color(0.2, 0.2, 0.22))


func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color) -> void:
	for p: Vector3 in [p0, p1, p2, p0, p2, p3]:
		st.set_color(col)
		st.add_vertex(p)


## Which way the route runs where it passes a stop.
static func _heading(path: Array, t: Vector2i) -> Vector3:
	var i: int = path.find(t)
	if i < 0 or path.size() < 2:
		return Vector3.RIGHT
	var d: Vector2i = (path[mini(i + 1, path.size() - 1)] as Vector2i) - (path[maxi(i - 1, 0)] as Vector2i)
	if absi(d.x) >= absi(d.y):
		return Vector3.RIGHT
	return Vector3.BACK


func _emit_stop(st: SurfaceTool, t: Vector2i, mode: String, col: Color, waiting_per_day: float, index: int, heading: Vector3) -> void:
	var ts: float = sim_world.terrain.tile_size
	var base: Vector3 = Vector3((float(t.x) + 0.5) * ts, _tile_y(t), (float(t.y) + 0.5) * ts)
	var mask: int = sim_world.road_graph.get_neighbor_mask(t)
	var runs_east: bool = (mask & 10) != 0 and (mask & 5) == 0
	var flip: float = 1.0 if (t.x + t.y) % 2 == 0 else -1.0
	var side: Vector3 = Vector3(0.0, 0.0, ts * 0.42 * flip) if runs_east else Vector3(ts * 0.42 * flip, 0.0, 0.0)
	match mode:
		"bus", "tram":
			# On the pavement, open to the street.
			var out_to: Vector3 = side.normalized()
			var along_street: Vector3 = Vector3.RIGHT if runs_east else Vector3.BACK
			var bay: Vector2i = TransitSystem.bay_side(sim_world, t) if mode == "bus" else Vector2i.ZERO
			if bay != Vector2i.ZERO:
				# Back on the wide footpath, out of the traffic.
				out_to = Vector3(float(bay.x), 0.0, float(bay.y))
				along_street = Vector3(absf(out_to.z), 0.0, absf(out_to.x))
				side = out_to * ts * 0.62
			TransitModels.stop(st, mode, base + side * 1.1 + Vector3(0.0, 0.1, 0.0), along_street, out_to, col)
		"train", "highspeed":
			TransitModels.stop(st, mode, base, heading, Vector3(-heading.z, 0.0, heading.x), col)
		_:
			TransitModels.stop(st, mode, base, Vector3.RIGHT, Vector3.BACK, col)
	# People waiting: more riders a day, a longer queue.
	var people: int = clampi(ceili(waiting_per_day / 40.0), 0, 10)
	var coats: Array[Color] = [Color(0.8, 0.3, 0.25), Color(0.25, 0.45, 0.75), Color(0.9, 0.8, 0.3), Color(0.3, 0.6, 0.4), Color(0.6, 0.35, 0.65), Color(0.85, 0.85, 0.85)]
	var along: Vector3 = Vector3(0.0, 0.0, 1.0) if side.x != 0.0 else Vector3(1.0, 0.0, 0.0)
	var out: Vector3 = side.normalized() if side.length() > 0.0 else Vector3(0.0, 0.0, 1.0)
	for k: int in range(people):
		var spot: Vector3 = base + out * (ts * 0.42 + 1.9 + float(k / 5) * 1.0) + along * (-2.4 + float(k % 5) * 1.2)
		var tint: Color = coats[(k + index) % coats.size()]
		TransitModels.box(st, Transform3D.IDENTITY, spot + Vector3(0, 0.9, 0), Vector3(0.45, 1.5, 0.35), tint)
		TransitModels.box(st, Transform3D.IDENTITY, spot + Vector3(0, 1.82, 0), Vector3(0.3, 0.3, 0.3), Color(0.85, 0.68, 0.55))


## The monorail's own beam.
func _emit_beam(st: SurfaceTool, pts: PackedVector3Array) -> void:
	for i: int in range(1, pts.size()):
		var length: float = pts[i - 1].distance_to(pts[i])
		if length < 0.001:
			continue
		var along: Vector3 = (pts[i] - pts[i - 1]) / length
		var side: Vector3 = Vector3.UP.cross(along).normalized()
		var xf: Transform3D = Transform3D(Basis(side, along.cross(side), along), (pts[i - 1] + pts[i]) * 0.5)
		TransitModels.box(st, xf, Vector3(0.0, -0.35, 0.0), Vector3(0.9, 0.7, length), Color(0.66, 0.65, 0.62))


## Where an underground line runs along a road bridge, it shows as a second deck hung below the road. True when it drew any.
func _emit_under_bridge(st: SurfaceTool, line: Dictionary) -> bool:
	var path: Array = line["path"] as Array
	var ts: float = sim_world.terrain.tile_size
	var drawn: bool = false
	for i: int in range(path.size()):
		var t: Vector2i = path[i] as Vector2i
		if not sim_world.road_graph.has_road(t) or sim_world.road_graph.get_level(t) != RoadGraph.LEVEL_BRIDGE:
			continue
		var deck: float = _tile_y(t) - 2.6
		if deck < maxf(sim_world.terrain.get_tile_height(t.x, t.y), sim_world.terrain.sea_level) + 0.3:
			continue # no room under the bridge here
		var next: Vector2i = path[i + 1] as Vector2i if i < path.size() - 1 else path[i - 1] as Vector2i
		var size: Vector3 = Vector3(ts, 0.4, 3.0) if next.x != t.x else Vector3(3.0, 0.4, ts)
		var c: Vector3 = Vector3((float(t.x) + 0.5) * ts, deck, (float(t.y) + 0.5) * ts)
		TransitModels.box(st, Transform3D.IDENTITY, c, size, Color(0.45, 0.44, 0.42))
		for s: float in [-0.75, 0.75]:
			var rail: Vector3 = Vector3(0.0, 0.3, s) if next.x != t.x else Vector3(s, 0.3, 0.0)
			TransitModels.box(st, Transform3D.IDENTITY, c + rail, Vector3(ts, 0.12, 0.12) if next.x != t.x else Vector3(0.12, 0.12, ts), Color(0.25, 0.25, 0.27))
		drawn = true
	return drawn


## A station in the middle of a road: a slim platform with a roof on each side of the track.
func _emit_road_station(st: SurfaceTool, t: Vector2i, col: Color, heading: Vector3, rail_y: float) -> void:
	var ts: float = sim_world.terrain.tile_size
	var at: Vector3 = Vector3((float(t.x) + 0.5) * ts, rail_y, (float(t.y) + 0.5) * ts)
	var xf: Transform3D = Transform3D(Basis(heading, Vector3.UP, heading.cross(Vector3.UP)), at)
	for side: float in [-1.6, 1.6]:
		TransitModels.box(st, xf, Vector3(0.0, 0.0, side), Vector3(ts * 0.95, 0.5, 0.7), Color(0.72, 0.71, 0.68))
		TransitModels.box(st, xf, Vector3(0.0, 2.9, side), Vector3(ts * 0.7, 0.2, 0.9), col)
		for end: float in [-2.2, 2.2]:
			TransitModels.box(st, xf, Vector3(end, 1.5, side), Vector3(0.15, 2.8, 0.15), Color(0.4, 0.4, 0.42))


func _spawn_vehicles(line: Dictionary, mode: String, col: Color, length: float) -> void:
	if length < 4.0 or bool(line.get("broken", false)) or mode == "metro" or str(line.get("place", "")) == "under":
		return
	var count: int = mini(int(line["vehicles"]), MAX_VISIBLE_VEHICLES)
	var owner_veh: ArrayMesh = null
	if mode == "bus":
		owner_veh = OwnerModels.vehicle_mesh("vehicles/bus_city_lowfloor_bluecream_near.glb", 0.0, 0.0)
	elif mode == "tram":
		owner_veh = OwnerModels.vehicle_mesh("vehicles/tram_modern_lowfloor_crimson_near.glb", 0.0, 0.0)
	elif mode == "train" or mode == "highspeed":
		owner_veh = OwnerModels.vehicle_mesh("vehicles/train_electric_locomotive_emerald_near.glb", 0.0, 0.0)
	for i: int in range(count):
		var node: Node3D = Node3D.new()
		var mi: MeshInstance3D = MeshInstance3D.new()
		if owner_veh != null:
			mi.mesh = owner_veh
			mi.material_override = null
		else:
			var st: SurfaceTool = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(-1)
			_vehicle_body(st, mode, col)
			st.generate_normals()
			mi.mesh = st.commit()
			mi.material_override = _shared_mat
		node.add_child(mi)
		if mode != "ferry" and mode != "skybridge":
			node.scale.z = 1.0 + 0.25 * float(TransitSystem.upgrade_level(line, "length"))
		add_child(node)
		_vehicle_nodes.append({"node": node, "line": int(line["id"]), "offset": float(i) / float(count), "length": length, "mode": mode})


func _vehicle_body(st: SurfaceTool, mode: String, col: Color) -> void:
	match mode:
		"monorail":
			for k: int in range(2):
				TransitModels._car(st, Transform3D.IDENTITY, -4.2 + float(k) * 8.4, 8.0, 2.2, col, false)
		"bus", "tram", "train", "highspeed":
			TransitModels.vehicle(st, mode, col)
		"skytrain":
			SkyTrain.train(st, col)
		"skybridge":
			TransitModels.box(st, Transform3D.IDENTITY, Vector3(0, 1.0, 0), Vector3(1.4, 1.8, 3.2), col)
		"ferry":
			var xf: Transform3D = Transform3D.IDENTITY
			TransitModels.box(st, xf, Vector3(0, 0.9, 0), Vector3(4.0, 1.8, 14.0), TransitModels.WHITE)
			TransitModels.box(st, xf, Vector3(0, 2.4, -1.0), Vector3(3.2, 1.4, 6.0), col)
			TransitModels.box(st, xf, Vector3(0, 3.5, -1.0), Vector3(2.4, 0.8, 3.0), TransitModels.WINDOW)


func _move_vehicles() -> void:
	for entry: Dictionary in _vehicle_nodes:
		var route: Dictionary = _routes.get(int(entry["line"]), {}) as Dictionary
		if route.is_empty():
			continue
		var pts: PackedVector3Array = route["pts"] as PackedVector3Array
		var cum: PackedFloat32Array = route["cum"] as PackedFloat32Array
		var length: float = float(entry["length"])
		var speed: float = float(VEHICLE_KPH_VISUAL.get(str(entry["mode"]), 20.0)) / 3.6
		var travelled: float = fposmod(_time * speed + float(entry["offset"]) * length * 2.0, length * 2.0)
		var forward: bool = travelled <= length
		var s: float = travelled if forward else length * 2.0 - travelled
		var idx: int = _find_segment(cum, s)
		var a: Vector3 = pts[idx]
		var b: Vector3 = pts[idx + 1]
		var seg_len: float = maxf(0.001, cum[idx + 1] - cum[idx])
		var pos: Vector3 = a.lerp(b, clampf((s - cum[idx]) / seg_len, 0.0, 1.0))
		var dir: Vector3 = (b - a).normalized() * (1.0 if forward else -1.0)
		var node: Node3D = entry["node"] as Node3D
		if str(entry["mode"]) == "bus":
			# Buses keep to the kerb lane, which is where a bus lane is.
			var on: Vector2i = sim_world.terrain.world_to_tile(pos)
			var kind: String = sim_world.road_graph.get_road_type(on)
			var side: float = sim_world.terrain.tile_size * (0.30 if RoadGraph.is_avenue(kind) or sim_world.road_graph.has_bus_lane(on) and RoadGraph.is_highway(kind) else 0.165)
			entry["side"] = lerpf(float(entry.get("side", side)), side, 0.1)
			pos += Vector3(dir.z, 0.0, -dir.x) * float(entry["side"])
		node.position = pos + Vector3(0.0, 0.1, 0.0)
		if dir.length_squared() > 0.0001:
			node.rotation.y = atan2(dir.x, dir.z)


func _find_segment(cum: PackedFloat32Array, s: float) -> int:
	var lo: int = 0
	var hi: int = cum.size() - 2
	while lo < hi:
		var mid: int = (lo + hi + 1) >> 1
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid - 1
	return clampi(lo, 0, cum.size() - 2)


func _road_changed(tiles: Array[Vector2i]) -> void:
	for t: Vector2i in tiles:
		if _near_raised_route(t):
			_built_revision = -1
			return


func _terrain_changed(rect: Rect2i) -> void:
	for line: Dictionary in sim_world.transit.lines.values():
		if str(line["mode"]) in ["skytrain", "monorail"] or str(line.get("place", "")) == "raised":
			for t: Vector2i in line["path"]:
				if rect.grow(1).has_point(t):
					_built_revision = -1
					return


func _near_raised_route(tile: Vector2i) -> bool:
	for line: Dictionary in sim_world.transit.lines.values():
		if str(line["mode"]) in ["skytrain", "monorail"] or str(line.get("place", "")) == "raised":
			for t: Vector2i in line["path"]:
				if absi(t.x-tile.x) <= 1 and absi(t.y-tile.y) <= 1:
					return true
	return false
