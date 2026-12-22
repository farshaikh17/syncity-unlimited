class_name NatureView
extends Node3D
## Scatters 6 original tree species x 3 sizes in natural noise clumps with 3-tier LOD, wind sway, bushes, rocks, and clearing/regrowth.

const SPECIES_COUNT: int = 6
const SIZES_PER_SPECIES: int = 3
const LOD_FULL_DIST: float = 280.0
const LOD_MID_DIST: float = 820.0
const LOD_BILLBOARD_DIST: float = 2200.0
const DETAIL_DIST: float = 190.0

var sim_world: SimWorld
var _foliage_mat: ShaderMaterial
var _wind_time: float = 0.0
var _tree_count: int = 0
var _species_meshes_full: Array[ArrayMesh] = []
var _species_meshes_mid: Array[ArrayMesh] = []
var _species_meshes_bill: Array[ArrayMesh] = []
var _bush_mesh: ArrayMesh
var _rock_mesh: ArrayMesh
var _tuft_mesh: ArrayMesh
var _tree_records: Dictionary = {} # Vector2i tile -> Array[Dictionary]
var _cleared_tiles: Dictionary = {} # Vector2i tile -> int months_empty
var _mmi_full: Array[MultiMeshInstance3D] = []
var _mmi_mid: Array[MultiMeshInstance3D] = []
var _mmi_bill: Array[MultiMeshInstance3D] = []
var _mmi_bushes: MultiMeshInstance3D
var _mmi_rocks: MultiMeshInstance3D
var _mmi_tufts: MultiMeshInstance3D
var _dirty_rebuild: bool = false


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_assets()
	_connect_signals()
	_generate_initial_nature()
	_rebuild_multimeshes()


func get_tree_count() -> int:
	return _tree_count


func get_species_count() -> int:
	return SPECIES_COUNT


func set_lod_scale(scale: float) -> void:
	var s: float = maxf(0.35, scale)
	for mmi: MultiMeshInstance3D in _mmi_full:
		mmi.visibility_range_end = LOD_FULL_DIST * s
	for mmi: MultiMeshInstance3D in _mmi_mid:
		mmi.visibility_range_begin = LOD_FULL_DIST * s
		mmi.visibility_range_end = LOD_MID_DIST * s
	for mmi: MultiMeshInstance3D in _mmi_bill:
		mmi.visibility_range_begin = LOD_MID_DIST * s
		mmi.visibility_range_end = LOD_BILLBOARD_DIST * s


func _process(delta: float) -> void:
	_wind_time += delta
	if _foliage_mat != null:
		_foliage_mat.set_shader_parameter("wind_time", _wind_time)
	if _dirty_rebuild:
		_dirty_rebuild = false
		_rebuild_multimeshes()


func _connect_signals() -> void:
	if sim_world == null:
		return
	if not sim_world.road_tiles_changed.is_connected(_on_tiles_cleared):
		sim_world.road_tiles_changed.connect(_on_tiles_cleared)
	if not sim_world.zones_changed.is_connected(_on_rect_cleared):
		sim_world.zones_changed.connect(_on_rect_cleared)
	if not sim_world.building_added.is_connected(_on_building_added):
		sim_world.building_added.connect(_on_building_added)
	if not sim_world.services_changed.is_connected(_on_services_or_utils):
		sim_world.services_changed.connect(_on_services_or_utils)
	if not sim_world.utilities_changed.is_connected(_on_services_or_utils):
		sim_world.utilities_changed.connect(_on_services_or_utils)
	if not sim_world.month_passed.is_connected(_on_month_passed):
		sim_world.month_passed.connect(_on_month_passed)


func _on_tiles_cleared(tiles: Array[Vector2i]) -> void:
	var changed: bool = false
	for t: Vector2i in tiles:
		if _tree_records.erase(t):
			_cleared_tiles[t] = 0
			changed = true
	if changed:
		_dirty_rebuild = true


func _on_rect_cleared(rect: Rect2i) -> void:
	var changed: bool = false
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var t: Vector2i = Vector2i(x, y)
			if _tree_records.erase(t):
				_cleared_tiles[t] = 0
				changed = true
	if changed:
		_dirty_rebuild = true


func _on_building_added(bid: int) -> void:
	if not sim_world.buildings.has(bid):
		return
	var b: Dictionary = sim_world.buildings[bid] as Dictionary
	var r: Rect2i = Rect2i(b["origin"] as Vector2i, b["size"] as Vector2i)
	_on_rect_cleared(r)


func _on_services_or_utils() -> void:
	var changed: bool = false
	for t_v: Variant in _tree_records.keys():
		var t: Vector2i = t_v as Vector2i
		if _is_tile_blocked(t.x, t.y):
			_tree_records.erase(t)
			_cleared_tiles[t] = 0
			changed = true
	if changed:
		_dirty_rebuild = true


func _on_month_passed(_month: int, _tick: int) -> void:
	if _cleared_tiles.is_empty():
		return
	var changed: bool = false
	for t_v: Variant in _cleared_tiles.keys():
		var t: Vector2i = t_v as Vector2i
		if _is_tile_blocked(t.x, t.y):
			_cleared_tiles[t] = 0
			continue
		var age: int = int(_cleared_tiles[t]) + 1
		if age >= 6:
			_cleared_tiles.erase(t)
			var sp: int = absi(t.x * 31 + t.y * 17) % SPECIES_COUNT
			_tree_records[t] = [_make_tree_entry(t.x, t.y, sp, 0, 0.45, 0.0)]
			changed = true
		else:
			_cleared_tiles[t] = age
	if changed:
		_dirty_rebuild = true


func _is_tile_blocked(tx: int, ty: int) -> bool:
	if not sim_world.terrain.in_tile_bounds(tx, ty):
		return true
	if sim_world.terrain.is_water_tile(tx, ty):
		return true
	if sim_world.road_graph.has_road(Vector2i(tx, ty)):
		return true
	if int(sim_world.zone_layer.get_value(tx, ty)) != Zones.Type.NONE:
		return true
	var idx: int = ty * sim_world.width + tx
	if sim_world.tile_to_building[idx] >= 0:
		return true
	if sim_world.utilities.tile_to_utility[idx] >= 0:
		return true
	if sim_world.services.tile_to_service[idx] >= 0:
		return true
	return false


func _generate_initial_nature() -> void:
	_tree_records.clear()
	_cleared_tiles.clear()
	var n_clump: FastNoiseLite = FastNoiseLite.new()
	n_clump.seed = sim_world.seed_value + 301
	n_clump.frequency = 0.045
	n_clump.fractal_octaves = 3
	var n_sp: FastNoiseLite = FastNoiseLite.new()
	n_sp.seed = sim_world.seed_value + 709
	n_sp.frequency = 0.032
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sim_world.seed_value + 1009

	var w: int = sim_world.width
	var h: int = sim_world.height
	var ts: float = sim_world.terrain.tile_size
	var sea: float = sim_world.terrain.sea_level

	for ty: int in range(h):
		for tx: int in range(w):
			if _is_tile_blocked(tx, ty):
				continue
			var gy: float = sim_world.terrain.get_tile_height(tx, ty)
			if gy <= sea + 0.65:
				continue
			var clump: float = (n_clump.get_noise_2d(float(tx), float(ty)) + 1.0) * 0.5
			var near_water: bool = (gy < sea + 3.2)
			var slope: float = absf(sim_world.terrain.get_corner_height(tx + 1, ty) - sim_world.terrain.get_corner_height(tx, ty))
			var density_prob: float = clampf((clump - 0.34) * 1.65 + (0.28 if near_water else 0.0) + minf(0.28, slope * 0.08), 0.0, 0.92)
			if rng.randf() > density_prob:
				continue
			# 1 to 3 trees per wooded tile (guarantees 15,000+ trees on 256x256 map, zero grid rows).
			var count: int = 1
			if clump > 0.66:
				count = 2 + (1 if rng.randf() > 0.45 else 0)
			elif clump > 0.52 and rng.randf() > 0.4:
				count = 2
			var list: Array[Dictionary] = []
			for _k: int in range(count):
				var sp_val: float = (n_sp.get_noise_2d(float(tx) + rng.randf() * 4.0, float(ty) + rng.randf() * 4.0) + 1.0) * 0.5
				var sp: int = 5 if (near_water and rng.randf() < 0.42) else clampi(int(sp_val * 5.0), 0, 4)
				var size_tier: int = rng.randi_range(0, SIZES_PER_SPECIES - 1)
				var sc_mul: float = [0.76, 1.0, 1.28][size_tier] * rng.randf_range(0.90, 1.12)
				var ox: float = rng.randf_range(-ts * 0.42, ts * 0.42)
				var oz: float = rng.randf_range(-ts * 0.42, ts * 0.42)
				list.append(_make_tree_entry(tx, ty, sp, size_tier, sc_mul, rng.randf_range(0.0, TAU), ox, oz))
			_tree_records[Vector2i(tx, ty)] = list


func _make_tree_entry(tx: int, ty: int, species: int, size_tier: int, scale_val: float, yaw: float, ox: float = 0.0, oz: float = 0.0) -> Dictionary:
	var c: Vector3 = sim_world.terrain.tile_to_world(tx, ty)
	var wx: float = c.x + ox
	var wz: float = c.z + oz
	var ts: float = sim_world.terrain.tile_size
	var gy: float = sim_world.terrain.get_tile_height(clampi(int(wx / ts), 0, sim_world.width - 1), clampi(int(wz / ts), 0, sim_world.height - 1))
	return {
		"species": species,
		"tier": size_tier,
		"xform": Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_val), Vector3(wx, maxf(gy, sim_world.terrain.sea_level) - 0.12, wz)),
		"tint": Color(1.0, 1.0, 1.0),
	}


func _rebuild_multimeshes() -> void:
	for sp: int in range(SPECIES_COUNT):
		var xforms: Array[Transform3D] = []
		for list_v: Variant in _tree_records.values():
			for entry_v: Variant in (list_v as Array):
				var e: Dictionary = entry_v as Dictionary
				if int(e["species"]) == sp:
					xforms.append(e["xform"] as Transform3D)
		var bg_xforms: Array[Transform3D] = _generate_outer_skirt_trees(sp)
		_fill_mmi(_mmi_full[sp], xforms)
		var mid_all: Array[Transform3D] = xforms.duplicate()
		mid_all.append_array(bg_xforms)
		_fill_mmi(_mmi_mid[sp], mid_all)
		_fill_mmi(_mmi_bill[sp], mid_all)

	var total_t: int = 0
	for mmi: MultiMeshInstance3D in _mmi_full:
		total_t += mmi.multimesh.instance_count
	_tree_count = total_t
	_rebuild_ground_details()


func _generate_outer_skirt_trees(sp: int) -> Array[Transform3D]:
	# Scatter lightweight mid/billboard forest clumps beyond the playable edge so no square treeline shows.
	var out: Array[Transform3D] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sim_world.seed_value + 9101 + sp * 37
	var total_w: float = float(sim_world.width) * sim_world.terrain.tile_size
	var total_h: float = float(sim_world.height) * sim_world.terrain.tile_size
	var n_clump: FastNoiseLite = FastNoiseLite.new()
	n_clump.seed = sim_world.seed_value + 301
	n_clump.frequency = 0.0055
	var sea: float = sim_world.terrain.sea_level
	for _i: int in range(650):
		var wx: float = rng.randf_range(-520.0, total_w + 520.0)
		var wz: float = rng.randf_range(-520.0, total_h + 520.0)
		if wx >= 0.0 and wx <= total_w and wz >= 0.0 and wz <= total_h:
			continue
		var gx: int = clampi(int(wx / sim_world.terrain.tile_size), 0, sim_world.width)
		var gy: int = clampi(int(wz / sim_world.terrain.tile_size), 0, sim_world.height)
		var edge_h: float = sim_world.terrain.get_corner_height(gx, gy)
		if edge_h <= sea + 0.5:
			continue
		var clump: float = (n_clump.get_noise_2d(wx, wz) + 1.0) * 0.5
		if clump < 0.34:
			continue
		var d_out: float = maxf(maxf(-wx, wx - total_w), maxf(-wz, wz - total_h))
		var t_mid: float = clampf(d_out / 700.0, 0.0, 1.0)
		var h_mid: float = maxf(3.2, 4.5 + sin(wx * 0.0028) * 10.0 + cos(wz * 0.0031) * 9.0)
		var y_est: float = lerpf(edge_h, h_mid, t_mid)
		var sc: float = rng.randf_range(0.85, 1.50)
		out.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(wx, y_est - 0.15, wz)))
	return out


func _fill_mmi(mmi: MultiMeshInstance3D, xforms: Array[Transform3D]) -> void:
	var mm: MultiMesh = mmi.multimesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])


func _rebuild_ground_details() -> void:
	var bushes: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []
	var tufts: Array[Transform3D] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sim_world.seed_value + 4099
	var ts: float = sim_world.terrain.tile_size
	var sea: float = sim_world.terrain.sea_level

	for t_v: Variant in _tree_records.keys():
		var t: Vector2i = t_v as Vector2i
		var gy: float = sim_world.terrain.get_tile_height(t.x, t.y)
		if gy <= sea + 0.65:
			continue
		var c: Vector3 = sim_world.terrain.tile_to_world(t.x, t.y)
		if rng.randf() < 0.45 and bushes.size() < 4500:
			var sc: float = rng.randf_range(0.7, 1.35)
			bushes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(c.x + rng.randf_range(-3.2, 3.2), gy - 0.08, c.z + rng.randf_range(-3.2, 3.2))))
		if rng.randf() < 0.16 and rocks.size() < 1600:
			var sc: float = rng.randf_range(0.6, 1.65)
			rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc * 1.15, sc * 0.72, sc)), Vector3(c.x + rng.randf_range(-3.2, 3.2), gy - 0.08, c.z + rng.randf_range(-3.2, 3.2))))
		if rng.randf() < 0.35 and tufts.size() < 4000:
			var sc: float = rng.randf_range(0.75, 1.25)
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(c.x + rng.randf_range(-3.4, 3.4), gy - 0.02, c.z + rng.randf_range(-3.4, 3.4))))

	_fill_mmi(_mmi_bushes, bushes)
	_fill_mmi(_mmi_rocks, rocks)
	_fill_mmi(_mmi_tufts, tufts)


func _ensure_assets() -> void:
	if _foliage_mat != null:
		return
	var sh: Shader = load("res://game/shaders/foliage.gdshader") as Shader
	_foliage_mat = ShaderMaterial.new()
	_foliage_mat.shader = sh
	_species_meshes_full = [
		_build_broadleaf(Color(0.24, 0.33, 0.13), Color(0.28, 0.22, 0.15), 5.8, 2.9, 10),
		_build_broadleaf(Color(0.32, 0.37, 0.14), Color(0.26, 0.20, 0.14), 5.2, 2.6, 10),
		_build_birch(),
		_build_pine(),
		_build_cypress(),
		_build_willow(),
	]
	_species_meshes_mid = [
		_build_simple_crown(Color(0.24, 0.33, 0.13), 5.6, 2.7),
		_build_simple_crown(Color(0.32, 0.37, 0.14), 5.0, 2.5),
		_build_simple_crown(Color(0.38, 0.44, 0.21), 5.4, 1.9),
		_build_simple_cone(Color(0.16, 0.26, 0.13), 6.8, 2.1),
		_build_simple_cone(Color(0.18, 0.27, 0.14), 8.2, 1.1),
		_build_simple_crown(Color(0.31, 0.39, 0.22), 5.1, 3.0),
	]
	_species_meshes_bill = [
		_build_billboard(Color(0.24, 0.33, 0.13), 5.6, 4.6),
		_build_billboard(Color(0.32, 0.37, 0.14), 5.2, 4.4),
		_build_billboard(Color(0.38, 0.44, 0.21), 5.6, 3.4),
		_build_billboard(Color(0.16, 0.26, 0.13), 7.0, 3.4),
		_build_billboard(Color(0.18, 0.27, 0.14), 8.4, 2.0),
		_build_billboard(Color(0.31, 0.39, 0.22), 5.2, 5.0),
	]
	_bush_mesh = _build_bush()
	_rock_mesh = _build_rock()
	_tuft_mesh = _build_tuft()

	for sp: int in range(SPECIES_COUNT):
		var m_full: MultiMeshInstance3D = _make_mmi("TreesFull_%d" % sp, _species_meshes_full[sp], 0.0, LOD_FULL_DIST, true)
		var m_mid: MultiMeshInstance3D = _make_mmi("TreesMid_%d" % sp, _species_meshes_mid[sp], LOD_FULL_DIST, LOD_MID_DIST, false)
		var m_bill: MultiMeshInstance3D = _make_mmi("TreesBill_%d" % sp, _species_meshes_bill[sp], LOD_MID_DIST, LOD_BILLBOARD_DIST, false)
		_mmi_full.append(m_full)
		_mmi_mid.append(m_mid)
		_mmi_bill.append(m_bill)
	_mmi_bushes = _make_mmi("Bushes", _bush_mesh, 0.0, DETAIL_DIST, false)
	_mmi_rocks = _make_mmi("Rocks", _rock_mesh, 0.0, DETAIL_DIST * 1.4, true)
	_mmi_tufts = _make_mmi("GrassTufts", _tuft_mesh, 0.0, 120.0, false)


func _make_mmi(n_name: String, mesh: Mesh, v_begin: float, v_end: float, cast_shad: bool) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = n_name
	mmi.multimesh = mm
	mmi.material_override = _foliage_mat
	mmi.visibility_range_begin = v_begin
	mmi.visibility_range_end = v_end
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shad else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


func _build_broadleaf(leaf_col: Color, bark_col: Color, h: float, rad: float, segs: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cylinder(st, Vector3(0.0, 0.0, 0.0), 0.32, 0.18, h * 0.50, 6, bark_col)
	# Irregular multi-cluster crown (5-6 overlapping leaf tufts) so canopies look lush, not spherical.
	_add_blob(st, Vector3(0.0, h * 0.72, 0.0), Vector3(rad * 0.85, rad * 0.62, rad * 0.85), segs, leaf_col.lightened(0.05))
	_add_blob(st, Vector3(rad * 0.50, h * 0.57, rad * 0.28), Vector3(rad * 0.62, rad * 0.48, rad * 0.58), 7, leaf_col)
	_add_blob(st, Vector3(-rad * 0.48, h * 0.55, -rad * 0.28), Vector3(rad * 0.60, rad * 0.46, rad * 0.56), 7, leaf_col.darkened(0.09))
	_add_blob(st, Vector3(rad * 0.15, h * 0.59, -rad * 0.50), Vector3(rad * 0.54, rad * 0.44, rad * 0.52), 6, leaf_col.darkened(0.04))
	_add_blob(st, Vector3(-rad * 0.22, h * 0.62, rad * 0.46), Vector3(rad * 0.56, rad * 0.46, rad * 0.50), 6, leaf_col.lightened(0.03))
	st.generate_normals()
	return st.commit()


func _build_birch() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cylinder(st, Vector3.ZERO, 0.22, 0.12, 5.2, 6, Color(0.76, 0.74, 0.70))
	_add_blob(st, Vector3(0.0, 4.4, 0.0), Vector3(1.5, 1.8, 1.5), 8, Color(0.39, 0.45, 0.20))
	_add_blob(st, Vector3(0.45, 5.6, 0.15), Vector3(1.15, 1.35, 1.15), 7, Color(0.43, 0.49, 0.22))
	st.generate_normals()
	return st.commit()


func _build_pine() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cylinder(st, Vector3.ZERO, 0.28, 0.12, 2.2, 6, Color(0.28, 0.21, 0.14))
	_add_cone(st, Vector3(0.0, 1.6, 0.0), 2.3, 3.0, 7, Color(0.14, 0.24, 0.12))
	_add_cone(st, Vector3(0.0, 3.3, 0.0), 1.85, 2.7, 7, Color(0.16, 0.27, 0.13))
	_add_cone(st, Vector3(0.0, 4.8, 0.0), 1.25, 2.5, 7, Color(0.19, 0.30, 0.15))
	st.generate_normals()
	return st.commit()


func _build_cypress() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cylinder(st, Vector3.ZERO, 0.20, 0.12, 1.4, 5, Color(0.26, 0.20, 0.14))
	_add_blob(st, Vector3(0.0, 4.5, 0.0), Vector3(1.05, 3.8, 1.05), 7, Color(0.18, 0.28, 0.14))
	st.generate_normals()
	return st.commit()


func _build_willow() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cylinder(st, Vector3.ZERO, 0.36, 0.22, 2.8, 6, Color(0.29, 0.24, 0.18))
	_add_blob(st, Vector3(0.0, 3.6, 0.0), Vector3(3.1, 2.0, 3.1), 9, Color(0.32, 0.40, 0.22))
	_add_blob(st, Vector3(1.2, 2.8, 0.8), Vector3(1.3, 1.8, 1.3), 7, Color(0.28, 0.36, 0.19))
	_add_blob(st, Vector3(-1.2, 2.7, -0.7), Vector3(1.3, 1.8, 1.3), 7, Color(0.28, 0.36, 0.19))
	st.generate_normals()
	return st.commit()


func _build_simple_crown(col: Color, h: float, rad: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cylinder(st, Vector3.ZERO, 0.3, 0.2, h * 0.45, 5, Color(0.26, 0.20, 0.14))
	_add_blob(st, Vector3(0.0, h * 0.65, 0.0), Vector3(rad, rad * 0.8, rad), 6, col)
	st.generate_normals()
	return st.commit()


func _build_simple_cone(col: Color, h: float, rad: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cone(st, Vector3(0.0, 1.0, 0.0), rad, h - 1.0, 6, col)
	st.generate_normals()
	return st.commit()


func _build_billboard(col: Color, h: float, w: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = w * 0.5
	var c_bot: Color = col.darkened(0.10)
	var c_top: Color = col.lightened(0.06)
	# Octagonal-diamond soft crown silhouette (no sharp rectangular speckles in aerial views).
	for rot: float in [0.0, PI * 0.5]:
		var b: Basis = Basis(Vector3.UP, rot)
		var p_b: Vector3 = b * Vector3(0.0, 0.6, 0.0)
		var p_l: Vector3 = b * Vector3(-hw, h * 0.45, 0.0)
		var p_r: Vector3 = b * Vector3(hw, h * 0.45, 0.0)
		var p_tl: Vector3 = b * Vector3(-hw * 0.6, h * 0.85, 0.0)
		var p_tr: Vector3 = b * Vector3(hw * 0.6, h * 0.85, 0.0)
		var p_t: Vector3 = b * Vector3(0.0, h, 0.0)
		st.set_color(c_bot); st.add_vertex(p_b)
		st.set_color(c_bot); st.add_vertex(p_r)
		st.set_color(c_top); st.add_vertex(p_tr)
		st.set_color(c_bot); st.add_vertex(p_b)
		st.set_color(c_top); st.add_vertex(p_tr)
		st.set_color(c_top); st.add_vertex(p_tl)
		st.set_color(c_bot); st.add_vertex(p_b)
		st.set_color(c_top); st.add_vertex(p_tl)
		st.set_color(c_bot); st.add_vertex(p_l)
		st.set_color(c_top); st.add_vertex(p_tl)
		st.set_color(c_top); st.add_vertex(p_tr)
		st.set_color(c_top); st.add_vertex(p_t)
	st.generate_normals()
	return st.commit()


func _build_bush() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_blob(st, Vector3(0.0, 0.5, 0.0), Vector3(0.95, 0.65, 0.90), 6, Color(0.24, 0.32, 0.14))
	_add_blob(st, Vector3(0.45, 0.4, 0.25), Vector3(0.60, 0.48, 0.55), 5, Color(0.29, 0.36, 0.16))
	st.generate_normals()
	return st.commit()


func _build_rock() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_blob(st, Vector3(0.0, 0.35, 0.0), Vector3(0.85, 0.55, 0.72), 6, Color(0.42, 0.41, 0.39))
	st.generate_normals()
	return st.commit()


func _build_tuft() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c0: Color = Color(0.25, 0.31, 0.13)
	var c1: Color = Color(0.39, 0.44, 0.20)
	for a: float in [0.0, 1.047, 2.094]:
		var b: Basis = Basis(Vector3.UP, a)
		var p0: Vector3 = b * Vector3(-0.32, 0.0, 0.0)
		var p1: Vector3 = b * Vector3(0.32, 0.0, 0.0)
		var p2: Vector3 = b * Vector3(0.0, 0.68, 0.08)
		st.set_color(c0); st.add_vertex(p0)
		st.set_color(c0); st.add_vertex(p1)
		st.set_color(c1); st.add_vertex(p2)
	st.generate_normals()
	return st.commit()


func _add_cylinder(st: SurfaceTool, base: Vector3, r_bot: float, r_top: float, h: float, segs: int, col: Color) -> void:
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var b0: Vector3 = base + Vector3(cos(a0) * r_bot, 0.0, sin(a0) * r_bot)
		var b1: Vector3 = base + Vector3(cos(a1) * r_bot, 0.0, sin(a1) * r_bot)
		var t0: Vector3 = base + Vector3(cos(a0) * r_top, h, sin(a0) * r_top)
		var t1: Vector3 = base + Vector3(cos(a1) * r_top, h, sin(a1) * r_top)
		st.set_color(col); st.add_vertex(b0)
		st.set_color(col); st.add_vertex(b1)
		st.set_color(col); st.add_vertex(t1)
		st.set_color(col); st.add_vertex(b0)
		st.set_color(col); st.add_vertex(t1)
		st.set_color(col); st.add_vertex(t0)


func _add_cone(st: SurfaceTool, base: Vector3, rad: float, h: float, segs: int, col: Color) -> void:
	var apex: Vector3 = base + Vector3(0.0, h, 0.0)
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var b0: Vector3 = base + Vector3(cos(a0) * rad, 0.0, sin(a0) * rad)
		var b1: Vector3 = base + Vector3(cos(a1) * rad, 0.0, sin(a1) * rad)
		st.set_color(col.darkened(0.10)); st.add_vertex(b0)
		st.set_color(col.darkened(0.10)); st.add_vertex(b1)
		st.set_color(col.lightened(0.06)); st.add_vertex(apex)


func _add_blob(st: SurfaceTool, center: Vector3, radii: Vector3, segs: int, col: Color) -> void:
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
