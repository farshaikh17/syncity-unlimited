class_name RoadFurniture
extends Node3D
## MultiMesh street furniture: real lamp posts, street trees, traffic lights, stop signs, benches, bins, hydrants, bus shelters, parked cars, and night light pools.

const PARKED_PALETTE: Array[Color] = [
	Color(0.55, 0.16, 0.14),
	Color(0.18, 0.30, 0.48),
	Color(0.76, 0.75, 0.72),
	Color(0.20, 0.22, 0.24),
	Color(0.42, 0.45, 0.42),
	Color(0.68, 0.54, 0.18),
]

## Street trees use a simple crown beyond this distance.
const TREE_FULL_M: float = 110.0
var sim_world: SimWorld
var _lamp_bulb_mat: StandardMaterial3D
var _pool_mat: ShaderMaterial
var _mmi_lamps: ChunkedMultiMesh
var _mmi_bulbs: ChunkedMultiMesh
var _mmi_pools: ChunkedMultiMesh
var _mmi_trees: ChunkedMultiMesh
var _mmi_trees_far: ChunkedMultiMesh
var _mmi_tree_shadows: ChunkedMultiMesh
var _mmi_signals: ChunkedMultiMesh
var _mmi_signs: ChunkedMultiMesh
var _mmi_props: ChunkedMultiMesh
var _mmi_shelters: ChunkedMultiMesh
var _mmi_parked: ChunkedMultiMesh
var _near_lights: Array[OmniLight3D] = []
var _lamp_world_positions: Array[Vector3] = []
var _night_active: bool = false
## The lights the cars obey. Without it every lamp stays red.
var lane_places: LanePlaces
var _signal_lamps: SignalLamps = SignalLamps.new()
var _signal_mat: ShaderMaterial


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	_signal_lamps.setup(sim_world)
	_signal_mat.set_shader_parameter("lamps", _signal_lamps.texture)
	_signal_mat.set_shader_parameter("tile_m", sim_world.terrain.tile_size)
	rebuild()


func _process(delta: float) -> void:
	if lane_places != null and lane_places.is_ready():
		_signal_lamps.update(lane_places, delta)


func set_night(is_night: bool, camera_pos: Vector3 = Vector3.ZERO) -> void:
	_night_active = is_night
	if _lamp_bulb_mat != null:
		_lamp_bulb_mat.emission_enabled = is_night
		_lamp_bulb_mat.albedo_color = Color(1.0, 0.88, 0.52) if is_night else Color(0.65, 0.66, 0.62)
	if _pool_mat != null:
		_pool_mat.set_shader_parameter("intensity", 0.72 if is_night else 0.0)
	if _mmi_pools != null:
		_mmi_pools.visible = is_night
	_update_near_lights(camera_pos)


func _update_near_lights(cam_pos: Vector3) -> void:
	if _near_lights.is_empty():
		return
	if not _night_active or _lamp_world_positions.is_empty():
		for l: OmniLight3D in _near_lights:
			l.visible = false
		return
	var ranked: Array[Dictionary] = []
	for p: Vector3 in _lamp_world_positions:
		var d2: float = p.distance_squared_to(cam_pos)
		if d2 < 140.0 * 140.0:
			ranked.append({"p": p, "d2": d2})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d2"]) < float(b["d2"]))
	for i: int in range(_near_lights.size()):
		if i < ranked.size():
			_near_lights[i].position = (ranked[i]["p"] as Vector3) + Vector3(0.0, -0.4, 0.0)
			_near_lights[i].visible = true
		else:
			_near_lights[i].visible = false


func rebuild() -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	var b: Dictionary = _new_buffers()
	for t_v: Variant in sim_world.road_graph.road_tiles.keys():
		_collect_tile(t_v as Vector2i, b)
	_lamp_world_positions = b["lamp_pos"] as Array[Vector3]
	_apply(b, null)


## Redraws the street furniture only in the map cells next to changed road tiles (one cell is 16 by 16 tiles).
func rebuild_near(changed: Array[Vector2i]) -> void:
	if sim_world == null:
		return
	_ensure_nodes()
	var ts: float = sim_world.terrain.tile_size
	var dirty: Dictionary = {}
	for t: Vector2i in changed:
		for dx: int in range(-2, 3):
			for dy: int in range(-2, 3):
				var p: Vector3 = sim_world.terrain.tile_to_world(t.x + dx, t.y + dy)
				dirty[ChunkedMultiMesh.cell_of(p)] = true
	var b: Dictionary = _new_buffers()
	var seen: Dictionary = {}
	for cell_v: Variant in dirty.keys():
		var cell: Vector2i = cell_v as Vector2i
		var x0: int = floori(float(cell.x) * ChunkedMultiMesh.CELL_M / ts) - 2
		var x1: int = ceili(float(cell.x + 1) * ChunkedMultiMesh.CELL_M / ts) + 2
		var y0: int = floori(float(cell.y) * ChunkedMultiMesh.CELL_M / ts) - 2
		var y1: int = ceili(float(cell.y + 1) * ChunkedMultiMesh.CELL_M / ts) + 2
		for y: int in range(y0, y1):
			for x: int in range(x0, x1):
				var t: Vector2i = Vector2i(x, y)
				if not seen.has(t) and sim_world.road_graph.road_tiles.has(t):
					seen[t] = true
					_collect_tile(t, b)
	var kept: Array[Vector3] = []
	for p: Vector3 in _lamp_world_positions:
		if not dirty.has(ChunkedMultiMesh.cell_of(p)):
			kept.append(p)
	for p: Vector3 in (b["lamp_pos"] as Array[Vector3]):
		if dirty.has(ChunkedMultiMesh.cell_of(p)):
			kept.append(p)
	_lamp_world_positions = kept
	_apply(b, dirty)


func _new_buffers() -> Dictionary:
	var lamp_pos: Array[Vector3] = []
	return {"lamps": [] as Array[Transform3D], "bulbs": [] as Array[Transform3D], "pools": [] as Array[Transform3D], "trees": [] as Array[Transform3D],
		"signals": [] as Array[Transform3D], "signs": [] as Array[Transform3D], "props": [] as Array[Transform3D], "shelters": [] as Array[Transform3D],
		"parked": [] as Array[Dictionary], "lamp_pos": lamp_pos}


## Everything standing beside one road tile. Chance is decided per tile, so redrawing one part of the city never changes another.
func _collect_tile(t: Vector2i, b: Dictionary) -> void:
	var ts: float = sim_world.terrain.tile_size
	var sea: float = sim_world.terrain.sea_level
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(t.x, t.y, sim_world.seed_value + 551))
	var r_type: String = sim_world.road_graph.get_road_type(t)
	var mask: int = sim_world.road_graph.get_neighbor_mask(t)
	var deg: int = _popcount(mask)
	if sim_world.road_graph.get_level(t) == RoadGraph.LEVEL_TUNNEL:
		return
	var raised: float = sim_world.road_graph.raised_y(t, sim_world.terrain)
	var is_bridge: bool = not is_nan(raised)
	var c: Vector3 = sim_world.terrain.tile_to_world(t.x, t.y)
	var gy: float = raised if is_bridge else maxf(c.y, sea) + 0.14
	var base: Vector3 = Vector3(c.x, gy, c.z)
	var horiz: bool = ((mask & 10) != 0) and ((mask & 5) == 0)
	var road_yaw: float = 0.0 if horiz else PI * 0.5
	var half_w: float = ts * (0.48 if r_type == "avenue" else (0.42 if r_type == "road" else 0.36))
	var side_vec: Vector3 = Vector3(0.0, 0.0, 1.0) if horiz else Vector3(1.0, 0.0, 0.0)
	var along_vec: Vector3 = Vector3(1.0, 0.0, 0.0) if horiz else Vector3(0.0, 0.0, 1.0)

	# Lamps spaced every 2 tiles on straight/corner pieces + bridges
	if (t.x + t.y) % 2 == 0:
		var side_sign: float = 1.0 if ((t.x * 3 + t.y * 5) % 2 == 0) else -1.0
		var lpos: Vector3 = base + side_vec * (side_sign * (half_w - 0.15))
		var lyaw: float = (PI * 0.5 if side_sign > 0.0 else -PI * 0.5) + (0.0 if horiz else PI * 0.5)
		b["lamps"].append(Transform3D(Basis(Vector3.UP, lyaw), lpos))
		var bulb_pos: Vector3 = lpos + Basis(Vector3.UP, lyaw) * Vector3(0.0, 4.35, -0.95)
		b["bulbs"].append(Transform3D(Basis.IDENTITY, bulb_pos))
		b["pools"].append(Transform3D(Basis.IDENTITY.scaled(Vector3(13.5, 1.0, 13.5)), Vector3(bulb_pos.x, gy + 0.10, bulb_pos.z)))
		b["lamp_pos"].append(bulb_pos)

	if is_bridge:
		return

	# Planted median trees on straight avenues
	if r_type == "avenue" and deg == 2 and ((mask == 10) or (mask == 5)):
		b["trees"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.62, 0.80)), base + Vector3(0.0, 0.04, 0.0)))

	# Intersections: traffic lights on road/avenue, stop signs on streets
	if deg >= 3:
		var sp_pos: Vector3 = base + Vector3(half_w - 0.2, 0.0, half_w - 0.2)
		var control: String = sim_world.road_graph.junction_control(t)
		if control == "stop":
			b["signs"].append(Transform3D(Basis(Vector3.UP, road_yaw), sp_pos))
		elif control == "lights":
			# One light for each road that comes in, at the right-hand kerb with its arm over the lane.
			var d: float = half_w - 0.2
			var corners: Array[Vector3] = [Vector3(-d, 0.0, -d), Vector3(d, 0.0, -d), Vector3(d, 0.0, d), Vector3(-d, 0.0, d)]
			for i: int in range(4): # from the north, east, south and west
				if (mask & (1 << i)) != 0:
					b["signals"].append(Transform3D(Basis(Vector3.UP, PI * 0.5 * float(3 - i)), base + corners[i]))
		return

	# Street props (street tree, bench/bin/hydrant, bus shelter, parked car) along sidewalks
	var roll: float = rng.randf()
	if r_type != "street" and roll < 0.14 and deg == 2:
		var bpos: Vector3 = base - side_vec * (half_w + 0.05)
		b["shelters"].append(Transform3D(Basis(Vector3.UP, road_yaw), bpos))
	elif roll < 0.36:
		var side_s: float = -1.0 if rng.randf() < 0.5 else 1.0
		var ppos: Vector3 = base + side_vec * (side_s * (half_w - 0.18)) + along_vec * rng.randf_range(-2.0, 2.0)
		b["props"].append(Transform3D(Basis(Vector3.UP, road_yaw), ppos))
	elif r_type == "road" and roll < 0.56 and deg == 2:
		var side_t: float = 1.0 if rng.randf() < 0.5 else -1.0
		b["trees"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.55, 0.72)), base + side_vec * (side_t * (half_w + 0.2))))

	# Occasional parked cars along curb on straight residential/shop streets
	if deg == 2 and (mask == 10 or mask == 5) and r_type != "avenue" and rng.randf() < 0.22:
		var lane_s: float = 1.0 if rng.randf() < 0.5 else -1.0
		var cpos: Vector3 = base + side_vec * (lane_s * 1.85) + along_vec * rng.randf_range(-1.4, 1.4) + Vector3(0.0, 0.06, 0.0)
		b["parked"].append({
			"xform": Transform3D(Basis(Vector3.UP, road_yaw + (0.0 if lane_s > 0.0 else PI)), cpos),
			"col": PARKED_PALETTE[rng.randi_range(0, PARKED_PALETTE.size() - 1)],
		})


func _apply(b: Dictionary, dirty: Variant) -> void:
	var sets: Array = [[_mmi_lamps, "lamps"], [_mmi_bulbs, "bulbs"], [_mmi_pools, "pools"], [_mmi_trees, "trees"], [_mmi_trees_far, "trees"], [_mmi_tree_shadows, "trees"], [_mmi_signals, "signals"],
		[_mmi_signs, "signs"], [_mmi_props, "props"], [_mmi_shelters, "shelters"]]
	for pair_v: Variant in sets:
		var pair: Array = pair_v as Array
		_apply_one(pair[0] as ChunkedMultiMesh, b[pair[1]] as Array[Transform3D], PackedColorArray(), dirty)
	var parked_x: Array[Transform3D] = []
	var parked_c: PackedColorArray = PackedColorArray()
	for p: Dictionary in (b["parked"] as Array[Dictionary]):
		parked_x.append(p["xform"] as Transform3D)
		parked_c.append(p["col"] as Color)
	_apply_one(_mmi_parked, parked_x, parked_c, dirty)


func _apply_one(mmi: ChunkedMultiMesh, xforms: Array[Transform3D], colors: PackedColorArray, dirty: Variant) -> void:
	if dirty == null:
		mmi.set_instances(xforms, colors)
		return
	var cells: Dictionary = dirty as Dictionary
	var by_x: Dictionary = {}
	var by_c: Dictionary = {}
	for cell_v: Variant in cells.keys():
		by_x[cell_v] = [] as Array[Transform3D]
		by_c[cell_v] = []
	for i: int in range(xforms.size()):
		var cell: Vector2i = ChunkedMultiMesh.cell_of(xforms[i].origin)
		if by_x.has(cell):
			(by_x[cell] as Array[Transform3D]).append(xforms[i])
			if not colors.is_empty():
				(by_c[cell] as Array).append(colors[i])
	for cell_v: Variant in cells.keys():
		mmi.set_cell(cell_v as Vector2i, by_x[cell_v] as Array[Transform3D], PackedColorArray(by_c[cell_v] as Array))


func _popcount(m: int) -> int:
	return (m & 1) + ((m >> 1) & 1) + ((m >> 2) & 1) + ((m >> 3) & 1)


func _ensure_nodes() -> void:
	if _mmi_lamps != null:
		return
	var vcol_mat: StandardMaterial3D = StandardMaterial3D.new()
	vcol_mat.vertex_color_use_as_albedo = true
	vcol_mat.vertex_color_is_srgb = true
	vcol_mat.roughness = 0.62
	vcol_mat.metallic = 0.35

	_lamp_bulb_mat = StandardMaterial3D.new()
	_lamp_bulb_mat.albedo_color = Color(0.65, 0.66, 0.62)
	_lamp_bulb_mat.emission = Color(1.0, 0.80, 0.42)
	_lamp_bulb_mat.emission_energy_multiplier = 3.0
	_lamp_bulb_mat.emission_enabled = false

	_pool_mat = ShaderMaterial.new()
	_pool_mat.shader = load("res://game/shaders/light_pool.gdshader") as Shader
	_pool_mat.set_shader_parameter("intensity", 0.0)

	var pool_quad: PlaneMesh = PlaneMesh.new()
	pool_quad.size = Vector2(1.0, 1.0)
	_mmi_pools = _make_mmi("LightPools", pool_quad, _pool_mat, 0.0, 520.0, false, false)
	_mmi_pools.visible = false

	_mmi_lamps = _make_mmi("LampPosts", _build_lamp_mesh(), vcol_mat, 0.0, 420.0, false, false)
	var bulb_box: BoxMesh = BoxMesh.new()
	bulb_box.size = Vector3(0.42, 0.16, 0.28)
	_mmi_bulbs = _make_mmi("LampBulbs", bulb_box, _lamp_bulb_mat, 0.0, 750.0, false, false)

	var tree_mat: ShaderMaterial = ShaderMaterial.new()
	tree_mat.shader = load("res://game/shaders/foliage.gdshader") as Shader
	_mmi_trees = _make_mmi("MedianTrees", _build_street_tree(), tree_mat, 0.0, TREE_FULL_M, false, false)
	var simple: ArrayMesh = _build_simple_street_tree()
	_mmi_trees_far = _make_mmi("MedianTreesFar", simple, tree_mat, TREE_FULL_M, 480.0, false, false)
	_mmi_tree_shadows = _make_mmi("MedianTreeShadows", simple, tree_mat, 0.0, 260.0, true, false)
	_mmi_tree_shadows.shadow_only = true
	_signal_mat = ShaderMaterial.new()
	_signal_mat.shader = load("res://game/shaders/traffic_light.gdshader") as Shader
	_mmi_signals = _make_mmi("TrafficLights", _build_traffic_light(), _signal_mat, 0.0, 320.0, false, false)
	_mmi_signs = _make_mmi("StopSigns", _build_stop_sign(), vcol_mat, 0.0, 260.0, false, false)
	_mmi_props = _make_mmi("StreetProps", _build_prop_cluster(), vcol_mat, 0.0, 220.0, false, false)
	_mmi_shelters = _make_mmi("BusShelters", _build_bus_shelter(), vcol_mat, 0.0, 320.0, false, false)

	var car_mat: StandardMaterial3D = StandardMaterial3D.new()
	car_mat.vertex_color_use_as_albedo = true
	car_mat.vertex_color_is_srgb = true
	car_mat.roughness = 0.35
	car_mat.metallic = 0.25
	_mmi_parked = _make_mmi("ParkedCars", _build_parked_car(), car_mat, 0.0, 320.0, false, true)

	for i: int in range(4):
		var l: OmniLight3D = OmniLight3D.new()
		l.name = "NearLamp_%d" % i
		l.light_color = Color(1.0, 0.80, 0.45)
		l.light_energy = 1.6
		l.omni_range = 16.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_near_lights.append(l)


func _make_mmi(n: String, mesh: Mesh, mat: Material, v0: float, v1: float, shad: bool, use_col: bool) -> ChunkedMultiMesh:
	var c: ChunkedMultiMesh = ChunkedMultiMesh.create(n, mesh, mat, v0, v1, shad, use_col)
	add_child(c)
	return c


func _build_lamp_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel: Color = Color(0.22, 0.24, 0.26)
	_box(st, Vector3(0.0, 2.25, 0.0), Vector3(0.14, 4.5, 0.14), steel)
	_box(st, Vector3(0.0, 4.45, -0.52), Vector3(0.10, 0.10, 1.05), steel)
	_box(st, Vector3(0.0, 4.45, -0.95), Vector3(0.50, 0.12, 0.34), steel.darkened(0.12))
	_box(st, Vector3(0.0, 0.2, 0.0), Vector3(0.28, 0.4, 0.28), steel.darkened(0.15))
	st.generate_normals()
	return st.commit()


func _build_street_tree() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.0, 1.35, 0.0), Vector3(0.28, 2.7, 0.28), Color(0.28, 0.22, 0.15))
	_blob(st, Vector3(0.0, 3.65, 0.0), Vector3(1.55, 1.25, 1.55), 8, Color(0.28, 0.37, 0.15))
	_blob(st, Vector3(0.55, 3.25, 0.45), Vector3(1.05, 0.90, 1.05), 6, Color(0.32, 0.41, 0.17))
	_blob(st, Vector3(-0.52, 3.18, -0.42), Vector3(0.98, 0.86, 0.96), 6, Color(0.24, 0.32, 0.13))
	st.generate_normals()
	return st.commit()


## One crown on a thin trunk: the same height and width as the full tree.
func _build_simple_street_tree() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.0, 1.35, 0.0), Vector3(0.28, 2.7, 0.28), Color(0.28, 0.22, 0.15))
	_blob(st, Vector3(0.0, 3.5, 0.0), Vector3(1.65, 1.35, 1.65), 5, Color(0.28, 0.37, 0.15), 3)
	st.generate_normals()
	return st.commit()


func _blob(st: SurfaceTool, center: Vector3, radii: Vector3, segs: int, col: Color, rings: int = 4) -> void:
	for r_i: int in range(rings):
		var p0: float = (float(r_i) / float(rings)) * PI - PI * 0.5
		var p1: float = (float(r_i + 1) / float(rings)) * PI - PI * 0.5
		for s_i: int in range(segs):
			var t0: float = (float(s_i) / float(segs)) * TAU
			var t1: float = (float(s_i + 1) / float(segs)) * TAU
			var v00: Vector3 = center + Vector3(cos(p0) * cos(t0) * radii.x, sin(p0) * radii.y, cos(p0) * sin(t0) * radii.z)
			var v10: Vector3 = center + Vector3(cos(p0) * cos(t1) * radii.x, sin(p0) * radii.y, cos(p0) * sin(t1) * radii.z)
			var v01: Vector3 = center + Vector3(cos(p1) * cos(t0) * radii.x, sin(p1) * radii.y, cos(p1) * sin(t0) * radii.z)
			var v11: Vector3 = center + Vector3(cos(p1) * cos(t1) * radii.x, sin(p1) * radii.y, cos(p1) * sin(t1) * radii.z)
			# At the poles one of the two triangles would be a line, so it is left out.
			if r_i > 0:
				st.set_color(col); st.add_vertex(v00)
				st.set_color(col); st.add_vertex(v10)
				st.set_color(col); st.add_vertex(v11)
			if r_i < rings - 1:
				st.set_color(col); st.add_vertex(v00)
				st.set_color(col); st.add_vertex(v11)
				st.set_color(col); st.add_vertex(v01)


func _build_traffic_light() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dk: Color = Color(0.18, 0.20, 0.22)
	st.set_uv(Vector2.ZERO)
	_box(st, Vector3(0.0, 2.3, 0.0), Vector3(0.14, 4.6, 0.14), dk)
	_box(st, Vector3(0.0, 4.5, -0.95), Vector3(0.12, 0.12, 1.9), dk)
	_box(st, Vector3(0.0, 4.2, -1.65), Vector3(0.28, 1.06, 0.36), Color(0.12, 0.12, 0.13))
	var lamps: Array[Color] = [Color(0.95, 0.16, 0.10), Color(1.0, 0.66, 0.10), Color(0.16, 0.88, 0.36)]
	for i: int in range(3):
		st.set_uv(Vector2(float(i + 1), 0.0)) # tells the shader which lamp this is
		_box(st, Vector3(-0.16, 4.52 - 0.32 * float(i), -1.65), Vector3(0.10, 0.24, 0.24), lamps[i])
	st.generate_normals()
	return st.commit()


func _build_stop_sign() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.0, 1.15, 0.0), Vector3(0.08, 2.3, 0.08), Color(0.50, 0.52, 0.54))
	_box(st, Vector3(0.0, 2.25, 0.0), Vector3(0.56, 0.56, 0.06), Color(0.76, 0.14, 0.12))
	st.generate_normals()
	return st.commit()


func _build_prop_cluster() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Bench + trash bin + hydrant miniature cluster
	_box(st, Vector3(0.0, 0.42, 0.0), Vector3(1.1, 0.12, 0.42), Color(0.42, 0.28, 0.17))
	_box(st, Vector3(0.0, 0.65, -0.18), Vector3(1.1, 0.35, 0.08), Color(0.42, 0.28, 0.17))
	_box(st, Vector3(0.85, 0.38, 0.0), Vector3(0.36, 0.76, 0.36), Color(0.22, 0.28, 0.24))
	_box(st, Vector3(-0.9, 0.32, 0.0), Vector3(0.22, 0.64, 0.22), Color(0.74, 0.16, 0.14))
	st.generate_normals()
	return st.commit()


func _build_bus_shelter() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var metal: Color = Color(0.24, 0.27, 0.30)
	_box(st, Vector3(-1.35, 1.15, 0.0), Vector3(0.10, 2.3, 0.10), metal)
	_box(st, Vector3(1.35, 1.15, 0.0), Vector3(0.10, 2.3, 0.10), metal)
	_box(st, Vector3(0.0, 2.32, 0.2), Vector3(3.1, 0.14, 1.35), metal.lightened(0.1))
	_box(st, Vector3(0.0, 1.2, -0.35), Vector3(2.6, 1.9, 0.08), Color(0.55, 0.66, 0.72))
	_box(st, Vector3(0.0, 0.45, 0.05), Vector3(2.1, 0.12, 0.40), Color(0.45, 0.30, 0.18))
	st.generate_normals()
	return st.commit()


func _build_parked_car() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.0, 0.48, 0.0), Vector3(1.75, 0.62, 4.1), Color(1.0, 1.0, 1.0))
	_box(st, Vector3(0.0, 1.02, -0.15), Vector3(1.52, 0.52, 2.25), Color(0.85, 0.88, 0.92))
	_box(st, Vector3(0.0, 1.02, 0.98), Vector3(1.42, 0.40, 0.08), Color(0.18, 0.24, 0.30))
	_box(st, Vector3(0.0, 1.02, -1.28), Vector3(1.42, 0.40, 0.08), Color(0.18, 0.24, 0.30))
	for sx: float in [-0.78, 0.78]:
		for sz: float in [-1.25, 1.25]:
			_box(st, Vector3(sx, 0.28, sz), Vector3(0.24, 0.54, 0.54), Color(0.12, 0.12, 0.13))
	st.generate_normals()
	return st.commit()


func _box(st: SurfaceTool, center: Vector3, sz: Vector3, col: Color) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var c000: Vector3 = center + Vector3(-hx, -hy, -hz)
	var c100: Vector3 = center + Vector3(hx, -hy, -hz)
	var c101: Vector3 = center + Vector3(hx, -hy, hz)
	var c001: Vector3 = center + Vector3(-hx, -hy, hz)
	var c010: Vector3 = center + Vector3(-hx, hy, -hz)
	var c110: Vector3 = center + Vector3(hx, hy, -hz)
	var c111: Vector3 = center + Vector3(hx, hy, hz)
	var c011: Vector3 = center + Vector3(-hx, hy, hz)
	_quad(st, c010, c110, c111, c011, col) # top
	_quad(st, c001, c101, c111, c011, col.darkened(0.06)) # +Z
	_quad(st, c100, c000, c010, c110, col.darkened(0.06)) # -Z
	_quad(st, c101, c100, c110, c111, col.darkened(0.10)) # +X
	_quad(st, c000, c001, c011, c010, col.darkened(0.10)) # -X


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.set_color(col); st.add_vertex(a)
	st.set_color(col); st.add_vertex(b)
	st.set_color(col); st.add_vertex(c)
	st.set_color(col); st.add_vertex(a)
	st.set_color(col); st.add_vertex(c)
	st.set_color(col); st.add_vertex(d)
