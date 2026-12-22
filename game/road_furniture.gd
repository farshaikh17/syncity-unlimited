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

var sim_world: SimWorld
var _lamp_bulb_mat: StandardMaterial3D
var _pool_mat: ShaderMaterial
var _mmi_lamps: MultiMeshInstance3D
var _mmi_bulbs: MultiMeshInstance3D
var _mmi_pools: MultiMeshInstance3D
var _mmi_trees: MultiMeshInstance3D
var _mmi_signals: MultiMeshInstance3D
var _mmi_signs: MultiMeshInstance3D
var _mmi_props: MultiMeshInstance3D
var _mmi_shelters: MultiMeshInstance3D
var _mmi_parked: MultiMeshInstance3D
var _near_lights: Array[OmniLight3D] = []
var _lamp_world_positions: Array[Vector3] = []
var _night_active: bool = false


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_nodes()
	rebuild()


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
	_lamp_world_positions.clear()
	var lamps: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []
	var pools: Array[Transform3D] = []
	var trees: Array[Transform3D] = []
	var signals: Array[Transform3D] = []
	var signs: Array[Transform3D] = []
	var props: Array[Transform3D] = []
	var shelters: Array[Transform3D] = []
	var parked: Array[Dictionary] = []

	var ts: float = sim_world.terrain.tile_size
	var sea: float = sim_world.terrain.sea_level
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sim_world.seed_value + 551

	for t_v: Variant in sim_world.road_graph.road_tiles.keys():
		var t: Vector2i = t_v as Vector2i
		var r_type: String = sim_world.road_graph.get_road_type(t)
		var mask: int = sim_world.road_graph.get_neighbor_mask(t)
		var deg: int = _popcount(mask)
		var is_bridge: bool = sim_world.terrain.is_water_tile(t.x, t.y)
		var c: Vector3 = sim_world.terrain.tile_to_world(t.x, t.y)
		var gy: float = (sea + 2.8) if is_bridge else maxf(c.y, sea) + 0.14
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
			lamps.append(Transform3D(Basis(Vector3.UP, lyaw), lpos))
			var bulb_pos: Vector3 = lpos + Basis(Vector3.UP, lyaw) * Vector3(0.0, 4.35, -0.95)
			bulbs.append(Transform3D(Basis.IDENTITY, bulb_pos))
			pools.append(Transform3D(Basis.IDENTITY.scaled(Vector3(13.5, 1.0, 13.5)), Vector3(bulb_pos.x, gy + 0.10, bulb_pos.z)))
			_lamp_world_positions.append(bulb_pos)

		if is_bridge:
			continue

		# Planted median trees on straight avenues
		if r_type == "avenue" and deg == 2 and ((mask == 10) or (mask == 5)):
			trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.62, 0.80)), base + Vector3(0.0, 0.04, 0.0)))

		# Intersections: traffic lights on road/avenue, stop signs on streets
		if deg >= 3:
			var sp_pos: Vector3 = base + Vector3(half_w - 0.2, 0.0, half_w - 0.2)
			if r_type == "street":
				signs.append(Transform3D(Basis(Vector3.UP, road_yaw), sp_pos))
			else:
				signals.append(Transform3D(Basis(Vector3.UP, road_yaw), sp_pos))
				signals.append(Transform3D(Basis(Vector3.UP, road_yaw + PI), base - Vector3(half_w - 0.2, 0.0, half_w - 0.2)))
			continue

		# Street props (street tree, bench/bin/hydrant, bus shelter, parked car) along sidewalks
		var roll: float = rng.randf()
		if r_type != "street" and roll < 0.14 and deg == 2:
			var bpos: Vector3 = base - side_vec * (half_w + 0.05)
			shelters.append(Transform3D(Basis(Vector3.UP, road_yaw), bpos))
		elif roll < 0.36:
			var side_s: float = -1.0 if rng.randf() < 0.5 else 1.0
			var ppos: Vector3 = base + side_vec * (side_s * (half_w - 0.18)) + along_vec * rng.randf_range(-2.0, 2.0)
			props.append(Transform3D(Basis(Vector3.UP, road_yaw), ppos))
		elif r_type == "road" and roll < 0.56 and deg == 2:
			var side_t: float = 1.0 if rng.randf() < 0.5 else -1.0
			trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.55, 0.72)), base + side_vec * (side_t * (half_w + 0.2))))

		# Occasional parked cars along curb on straight residential/shop streets
		if deg == 2 and (mask == 10 or mask == 5) and r_type != "avenue" and rng.randf() < 0.22:
			var lane_s: float = 1.0 if rng.randf() < 0.5 else -1.0
			var cpos: Vector3 = base + side_vec * (lane_s * 1.85) + along_vec * rng.randf_range(-1.4, 1.4) + Vector3(0.0, 0.06, 0.0)
			parked.append({
				"xform": Transform3D(Basis(Vector3.UP, road_yaw + (0.0 if lane_s > 0.0 else PI)), cpos),
				"col": PARKED_PALETTE[rng.randi_range(0, PARKED_PALETTE.size() - 1)],
			})

	_fill(_mmi_lamps, lamps)
	_fill(_mmi_bulbs, bulbs)
	_fill(_mmi_pools, pools)
	_fill(_mmi_trees, trees)
	_fill(_mmi_signals, signals)
	_fill(_mmi_signs, signs)
	_fill(_mmi_props, props)
	_fill(_mmi_shelters, shelters)
	var pmm: MultiMesh = _mmi_parked.multimesh
	pmm.instance_count = parked.size()
	for i: int in range(parked.size()):
		pmm.set_instance_transform(i, parked[i]["xform"] as Transform3D)
		pmm.set_instance_color(i, parked[i]["col"] as Color)


func _fill(mmi: MultiMeshInstance3D, xforms: Array[Transform3D]) -> void:
	var mm: MultiMesh = mmi.multimesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])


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

	_mmi_lamps = _make_mmi("LampPosts", _build_lamp_mesh(), vcol_mat, 0.0, 420.0, true, false)
	var bulb_box: BoxMesh = BoxMesh.new()
	bulb_box.size = Vector3(0.42, 0.16, 0.28)
	_mmi_bulbs = _make_mmi("LampBulbs", bulb_box, _lamp_bulb_mat, 0.0, 750.0, false, false)

	var tree_mat: ShaderMaterial = ShaderMaterial.new()
	tree_mat.shader = load("res://game/shaders/foliage.gdshader") as Shader
	_mmi_trees = _make_mmi("MedianTrees", _build_street_tree(), tree_mat, 0.0, 480.0, true, false)
	_mmi_signals = _make_mmi("TrafficLights", _build_traffic_light(), vcol_mat, 0.0, 320.0, true, false)
	_mmi_signs = _make_mmi("StopSigns", _build_stop_sign(), vcol_mat, 0.0, 260.0, false, false)
	_mmi_props = _make_mmi("StreetProps", _build_prop_cluster(), vcol_mat, 0.0, 220.0, false, false)
	_mmi_shelters = _make_mmi("BusShelters", _build_bus_shelter(), vcol_mat, 0.0, 320.0, true, false)

	var car_mat: StandardMaterial3D = StandardMaterial3D.new()
	car_mat.vertex_color_use_as_albedo = true
	car_mat.vertex_color_is_srgb = true
	car_mat.roughness = 0.35
	car_mat.metallic = 0.25
	_mmi_parked = _make_mmi("ParkedCars", _build_parked_car(), car_mat, 0.0, 320.0, true, true)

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


func _make_mmi(n: String, mesh: Mesh, mat: Material, v0: float, v1: float, shad: bool, use_col: bool) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_col
	mm.mesh = mesh
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visibility_range_begin = v0
	mmi.visibility_range_end = v1
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shad else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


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


func _blob(st: SurfaceTool, center: Vector3, radii: Vector3, segs: int, col: Color) -> void:
	var rings: int = 4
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
			st.set_color(col); st.add_vertex(v00)
			st.set_color(col); st.add_vertex(v10)
			st.set_color(col); st.add_vertex(v11)
			st.set_color(col); st.add_vertex(v00)
			st.set_color(col); st.add_vertex(v11)
			st.set_color(col); st.add_vertex(v01)


func _build_traffic_light() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dk: Color = Color(0.18, 0.20, 0.22)
	_box(st, Vector3(0.0, 2.2, 0.0), Vector3(0.14, 4.4, 0.14), dk)
	_box(st, Vector3(0.0, 4.15, -0.95), Vector3(0.12, 0.12, 1.9), dk)
	_box(st, Vector3(0.0, 4.0, -1.65), Vector3(0.26, 0.72, 0.26), Color(0.12, 0.12, 0.13))
	_box(st, Vector3(0.0, 4.2, -1.52), Vector3(0.12, 0.12, 0.06), Color(0.90, 0.18, 0.14))
	_box(st, Vector3(0.0, 3.82, -1.52), Vector3(0.12, 0.12, 0.06), Color(0.22, 0.85, 0.32))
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
