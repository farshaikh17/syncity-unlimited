class_name NatureView
extends Node3D
## Scatters 6 original tree species x 3 sizes in natural noise clumps with 3-tier LOD, wind sway, bushes, rocks, and clearing/regrowth.

const SPECIES_COUNT: int = 6
const SIZES_PER_SPECIES: int = 3
const LOD_FULL_DIST: float = 210.0
const LOD_MID_DIST: float = 700.0
const LOD_BILLBOARD_DIST: float = 2600.0
const DETAIL_DIST: float = 190.0
const TUFT_DIST: float = 130.0
const CONE_SPECIES: Array[int] = [3, 4]
## Far trees share two shapes. Each species is that shape scaled (radius, height) and tinted, which saves draw calls.
const MID_CROWN: Vector2 = Vector2(2.7, 5.6)
const MID_CONE: Vector2 = Vector2(2.1, 6.8)
## From far away every second tree is drawn, this much bigger, which covers the same ground.
const FAR_GROW: float = 1.3
const FAR_GROUP: int = 2
const FAR_SHAPE: Vector2 = Vector2(2.3, 5.6)
const SPECIES_COLOR: Array[Color] = [
	Color(0.28, 0.38, 0.15), Color(0.36, 0.42, 0.16), Color(0.41, 0.47, 0.22),
	Color(0.18, 0.30, 0.15), Color(0.20, 0.31, 0.16), Color(0.34, 0.42, 0.23),
]
const SPECIES_MID: Array[Vector2] = [Vector2(2.7, 5.6), Vector2(2.5, 5.0), Vector2(1.9, 5.4), Vector2(2.1, 6.8), Vector2(1.1, 8.2), Vector2(3.0, 5.1)]
const SPECIES_FAR: Array[Vector2] = [Vector2(2.3, 5.6), Vector2(2.2, 5.2), Vector2(1.7, 5.6), Vector2(1.7, 7.0), Vector2(1.0, 8.4), Vector2(2.5, 5.2)]

var sim_world: SimWorld
var _foliage_mat: ShaderMaterial
var _tree_count: int = 0
var _tree_records: Dictionary = {} # Vector2i tile -> Array[Dictionary]
var _cell_tiles: Dictionary = {} # Vector2i cell -> Dictionary of tiles that hold trees
var _skirt_records: Dictionary = {} # Vector2i cell -> Array[Dictionary], decorative trees outside the map
var _cleared_tiles: Dictionary = {} # Vector2i tile -> int months_empty
var _dirty_cells: Dictionary = {}
var _seen_services: Dictionary = {}
var _seen_utilities: Dictionary = {}
var _full: Array[ChunkedMultiMesh] = []
var _mid_crown: ChunkedMultiMesh
var _mid_cone: ChunkedMultiMesh
var _far: ChunkedMultiMesh
var _shade_crown: ChunkedMultiMesh
var _shade_cone: ChunkedMultiMesh
var _far_xforms: Dictionary = {} # Vector2i cell -> Array[Transform3D]
var _far_colors: Dictionary = {} # Vector2i cell -> PackedColorArray
var _dirty_far: Dictionary = {} # Vector2i group of 2 x 2 cells
var _bushes: ChunkedMultiMesh
var _rocks: ChunkedMultiMesh
var _tufts: ChunkedMultiMesh


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_ensure_assets()
	_connect_signals()
	_generate_initial_nature()
	_generate_outer_skirt_trees()
	if sim_world.wide.forest_count > 0:
		plant_forest(Rect2i(0, 0, sim_world.width, sim_world.height))
	_rebuild_dirty_cells()


func get_tree_count() -> int:
	return _tree_count


func get_species_count() -> int:
	return SPECIES_COUNT


func set_lod_scale(lod: float) -> void:
	var s: float = maxf(0.35, lod)
	_ensure_assets()
	for f: ChunkedMultiMesh in _full:
		f.set_range(0.0, LOD_FULL_DIST * s)
	for f: ChunkedMultiMesh in [_shade_crown, _shade_cone]:
		f.set_range(0.0, LOD_FULL_DIST * s)
	for m: ChunkedMultiMesh in [_mid_crown, _mid_cone]:
		m.set_range(LOD_FULL_DIST * s, LOD_MID_DIST * s)
	_far.set_range(LOD_MID_DIST * s, LOD_BILLBOARD_DIST)
	_bushes.set_range(0.0, DETAIL_DIST * s)
	_rocks.set_range(0.0, DETAIL_DIST * 1.4 * s)
	_tufts.set_range(0.0, TUFT_DIST * s)


func _process(_delta: float) -> void:
	# One map cell per frame keeps the picture smooth while land is being cleared.
	if not _dirty_cells.is_empty():
		var cell: Vector2i = _dirty_cells.keys()[0] as Vector2i
		_dirty_cells.erase(cell)
		_rebuild_cell(cell)
	elif not _dirty_far.is_empty():
		_rebuild_far(_dirty_far.keys()[0] as Vector2i)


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
	if not sim_world.wide.terrain_changed.is_connected(refresh_terrain):
		sim_world.wide.terrain_changed.connect(refresh_terrain)
	if not sim_world.wide.forest_changed.is_connected(plant_forest):
		sim_world.wide.forest_changed.connect(plant_forest)


func _clear_tile(t: Vector2i) -> void:
	if _tree_records.has(t):
		_set_tile_trees(t, [])
		_cleared_tiles[t] = 0


func _set_tile_trees(t: Vector2i, entries: Array) -> void:
	_tree_count += entries.size() - (_tree_records.get(t, []) as Array).size()
	var cell: Vector2i = ChunkedMultiMesh.cell_of(sim_world.terrain.tile_to_world(t.x, t.y))
	if not _cell_tiles.has(cell):
		_cell_tiles[cell] = {}
	if entries.is_empty():
		_tree_records.erase(t)
		(_cell_tiles[cell] as Dictionary).erase(t)
	else:
		_tree_records[t] = entries
		(_cell_tiles[cell] as Dictionary)[t] = true
	_dirty_cells[cell] = true


func _on_tiles_cleared(tiles: Array[Vector2i]) -> void:
	for t: Vector2i in tiles:
		_clear_tile(t)


func _on_rect_cleared(rect: Rect2i) -> void:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			_clear_tile(Vector2i(x, y))


func _on_building_added(bid: int) -> void:
	if not sim_world.buildings.has(bid):
		return
	var b: Dictionary = sim_world.buildings[bid] as Dictionary
	var r: Rect2i = Rect2i(b["origin"] as Vector2i, b["size"] as Vector2i)
	_on_rect_cleared(r)


## Fires often, so only buildings that were not here last time are looked at.
func _on_services_or_utils() -> void:
	_clear_new_footprints(sim_world.services.service_buildings, _seen_services)
	_clear_new_footprints(sim_world.utilities.utility_buildings, _seen_utilities)


func _clear_new_footprints(source: Dictionary, seen: Dictionary) -> void:
	if source.size() == seen.size() and source.has_all(seen.keys()):
		return
	for id_v: Variant in source.keys():
		if not seen.has(id_v):
			var b: Dictionary = source[id_v] as Dictionary
			_on_rect_cleared(Rect2i(b["origin"] as Vector2i, b["size"] as Vector2i))
	seen.clear()
	for id_v: Variant in source.keys():
		seen[id_v] = true


func _on_month_passed(_month: int, _tick: int) -> void:
	for t_v: Variant in _cleared_tiles.keys():
		var t: Vector2i = t_v as Vector2i
		if _is_tile_blocked(t.x, t.y):
			_cleared_tiles[t] = 0
			continue
		var age: int = int(_cleared_tiles[t]) + 1
		if age >= 6:
			_cleared_tiles.erase(t)
			var sp: int = absi(t.x * 31 + t.y * 17) % SPECIES_COUNT
			_set_tile_trees(t, [_make_tree_entry(t.x, t.y, sp, 0, 0.45, 0.0)])
		else:
			_cleared_tiles[t] = age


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
	for cell_v: Variant in _cell_tiles.keys():
		_dirty_cells[cell_v] = true
	_tree_count = 0
	_tree_records.clear()
	_cell_tiles.clear()
	_cleared_tiles.clear()
	_seen_services.clear()
	_seen_utilities.clear()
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
			_set_tile_trees(Vector2i(tx, ty), list)


## After the land changed shape: trees follow the ground, and trees that ended up in water disappear.
func refresh_terrain(rect: Rect2i) -> void:
	var area: Rect2i = rect.intersection(Rect2i(0, 0, sim_world.width, sim_world.height))
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var t: Vector2i = Vector2i(x, y)
			if not _tree_records.has(t):
				continue
			if sim_world.terrain.is_water_tile(x, y):
				_set_tile_trees(t, [])
				continue
			var moved: Array = []
			for e_v: Variant in (_tree_records[t] as Array):
				var e: Dictionary = (e_v as Dictionary).duplicate()
				var xf: Transform3D = e["xform"] as Transform3D
				var ts: float = sim_world.terrain.tile_size
				var gh: float = sim_world.terrain.get_tile_height(clampi(int(xf.origin.x / ts), 0, sim_world.width - 1), clampi(int(xf.origin.z / ts), 0, sim_world.height - 1))
				xf.origin.y = maxf(gh, sim_world.terrain.sea_level) - 0.12
				e["xform"] = xf
				moved.append(e)
			_set_tile_trees(t, moved)
	_dirty_cells_for_rect(area)


func _dirty_cells_for_rect(area: Rect2i) -> void:
	for y: int in range(area.position.y, area.end.y, 8):
		for x: int in range(area.position.x, area.end.x, 8):
			_dirty_cells[ChunkedMultiMesh.cell_of(sim_world.terrain.tile_to_world(x, y))] = true


## Player-planted forest: thick mixed trees on every tile of the forest layer inside the rectangle.
func plant_forest(rect: Rect2i) -> void:
	var area: Rect2i = rect.intersection(Rect2i(0, 0, sim_world.width, sim_world.height))
	var ts: float = sim_world.terrain.tile_size
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var t: Vector2i = Vector2i(x, y)
			if not sim_world.wide.is_forest(t) or _is_tile_blocked(x, y):
				if _is_tile_blocked(x, y) and sim_world.wide.is_forest(t):
					sim_world.wide.set_forest(t, false)
				continue
			if _tree_records.has(t) and (_tree_records[t] as Array).size() >= 3:
				continue
			var h: int = absi(x * 7919 + y * 104729 + sim_world.seed_value)
			var list: Array[Dictionary] = []
			for k: int in range(4):
				var hk: int = absi(h * (k + 3) + k * 31)
				var sp: int = 3 + (hk % 2) if (hk / 7) % 3 != 0 else hk % 3
				var tier: int = (hk / 13) % SIZES_PER_SPECIES
				var sc: float = [0.8, 1.0, 1.25][tier] * (0.92 + float(hk % 17) / 100.0)
				var ox: float = (float((hk / 3) % 100) / 100.0 - 0.5) * ts * 0.85
				var oz: float = (float((hk / 5) % 100) / 100.0 - 0.5) * ts * 0.85
				list.append(_make_tree_entry(x, y, sp, tier, sc, float(hk % 628) / 100.0, ox, oz))
			_set_tile_trees(t, list)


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
	}


func _rebuild_dirty_cells() -> void:
	for cell_v: Variant in _dirty_cells.keys():
		_rebuild_cell(cell_v as Vector2i)
	_dirty_cells.clear()
	for group_v: Variant in _dirty_far.keys():
		_rebuild_far(group_v as Vector2i)


func _rebuild_cell(cell: Vector2i) -> void:
	var full: Array = []
	for _sp: int in range(SPECIES_COUNT):
		var list: Array[Transform3D] = []
		full.append(list)
	var crown_x: Array[Transform3D] = []
	var crown_c: PackedColorArray = PackedColorArray()
	var cone_x: Array[Transform3D] = []
	var cone_c: PackedColorArray = PackedColorArray()
	var far_x: Array[Transform3D] = []
	var far_c: PackedColorArray = PackedColorArray()

	var tiles: Dictionary = _cell_tiles.get(cell, {}) as Dictionary
	var records: Array = (_skirt_records.get(cell, []) as Array).duplicate()
	for t_v: Variant in tiles.keys():
		for e_v: Variant in (_tree_records[t_v] as Array):
			var e: Dictionary = e_v as Dictionary
			(full[int(e["species"])] as Array[Transform3D]).append(e["xform"] as Transform3D)
			records.append(e)
	var nth: int = 0
	for e_v: Variant in records:
		var e: Dictionary = e_v as Dictionary
		var sp: int = int(e["species"])
		var xf: Transform3D = e["xform"] as Transform3D
		if CONE_SPECIES.has(sp):
			cone_x.append(_reshape(xf, SPECIES_MID[sp], MID_CONE))
			cone_c.append(SPECIES_COLOR[sp])
		else:
			crown_x.append(_reshape(xf, SPECIES_MID[sp], MID_CROWN))
			crown_c.append(SPECIES_COLOR[sp])
		nth += 1
		if nth % 2 == 0:
			far_x.append(_reshape(xf, SPECIES_FAR[sp] * FAR_GROW, FAR_SHAPE))
			far_c.append(SPECIES_COLOR[sp])

	for sp: int in range(SPECIES_COUNT):
		_full[sp].set_cell(cell, full[sp] as Array[Transform3D])
	_mid_crown.set_cell(cell, crown_x, crown_c)
	_mid_cone.set_cell(cell, cone_x, cone_c)
	_shade_crown.set_cell(cell, crown_x)
	_shade_cone.set_cell(cell, cone_x)
	_far_xforms[cell] = far_x
	_far_colors[cell] = far_c
	_dirty_far[Vector2i(floori(float(cell.x) / FAR_GROUP), floori(float(cell.y) / FAR_GROUP))] = true
	_rebuild_ground_details(cell, tiles)


func _rebuild_far(group: Vector2i) -> void:
	_dirty_far.erase(group)
	var xforms: Array[Transform3D] = []
	var colors: PackedColorArray = PackedColorArray()
	for y: int in range(FAR_GROUP):
		for x: int in range(FAR_GROUP):
			var cell: Vector2i = group * FAR_GROUP + Vector2i(x, y)
			if _far_xforms.has(cell):
				xforms.append_array(_far_xforms[cell] as Array[Transform3D])
				colors.append_array(_far_colors[cell] as PackedColorArray)
	_far.set_cell(group, xforms, colors)


static func _reshape(xf: Transform3D, target: Vector2, source: Vector2) -> Transform3D:
	var sr: float = target.x / source.x
	return xf.scaled_local(Vector3(sr, target.y / source.y, sr))


func _generate_outer_skirt_trees() -> void:
	# Scatter lightweight mid/billboard forest clumps beyond the playable edge so no square treeline shows.
	for cell_v: Variant in _skirt_records.keys():
		_dirty_cells[cell_v] = true
	_skirt_records.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sim_world.seed_value + 9101
	var total_w: float = float(sim_world.width) * sim_world.terrain.tile_size
	var total_h: float = float(sim_world.height) * sim_world.terrain.tile_size
	var n_clump: FastNoiseLite = FastNoiseLite.new()
	n_clump.seed = sim_world.seed_value + 301
	n_clump.frequency = 0.0055
	var sea: float = sim_world.terrain.sea_level
	for i: int in range(650 * SPECIES_COUNT):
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
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(wx, y_est - 0.15, wz))
		var cell: Vector2i = ChunkedMultiMesh.cell_of(xf.origin)
		if not _skirt_records.has(cell):
			_skirt_records[cell] = []
		(_skirt_records[cell] as Array).append({"species": i % SPECIES_COUNT, "xform": xf})
		_dirty_cells[cell] = true


func _rebuild_ground_details(cell: Vector2i, tiles: Dictionary) -> void:
	var bushes: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []
	var tufts: Array[Transform3D] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for t_v: Variant in tiles.keys():
		var t: Vector2i = t_v as Vector2i
		# Seeded by tile, so clearing one tile never reshuffles its neighbours.
		rng.seed = sim_world.seed_value + 4099 + t.y * 8191 + t.x * 131
		var gy: float = sim_world.terrain.get_tile_height(t.x, t.y)
		var c: Vector3 = sim_world.terrain.tile_to_world(t.x, t.y)
		if rng.randf() < 0.45:
			bushes.append(_scatter(rng, c, gy - 0.08, 3.2, Vector3.ONE * rng.randf_range(0.7, 1.35)))
		if rng.randf() < 0.16:
			var sc: float = rng.randf_range(0.6, 1.65)
			rocks.append(_scatter(rng, c, gy - 0.08, 3.2, Vector3(sc * 1.15, sc * 0.72, sc)))
		if rng.randf() < 0.35:
			tufts.append(_scatter(rng, c, gy - 0.02, 3.4, Vector3.ONE * rng.randf_range(0.75, 1.25)))
	_bushes.set_cell(cell, bushes)
	_rocks.set_cell(cell, rocks)
	_tufts.set_cell(cell, tufts)


func _scatter(rng: RandomNumberGenerator, c: Vector3, y: float, spread: float, sc: Vector3) -> Transform3D:
	var b: Basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(sc)
	return Transform3D(b, Vector3(c.x + rng.randf_range(-spread, spread), y, c.z + rng.randf_range(-spread, spread)))


func _ensure_assets() -> void:
	if _foliage_mat != null:
		return
	_foliage_mat = ShaderMaterial.new()
	_foliage_mat.shader = load("res://game/shaders/foliage.gdshader") as Shader
	var full_meshes: Array[ArrayMesh] = [
		_build_broadleaf(Color(0.27, 0.37, 0.15), Color(0.28, 0.22, 0.15), 5.8, 2.9),
		_build_broadleaf(Color(0.35, 0.41, 0.16), Color(0.26, 0.20, 0.14), 5.2, 2.6),
		_build_birch(),
		_build_pine(),
		_build_cypress(),
		_build_willow(),
	]
	for sp: int in range(SPECIES_COUNT):
		_full.append(_add_layer("TreesFull_%d" % sp, full_meshes[sp], 0.0, LOD_FULL_DIST, false, false))
	_mid_crown = _add_layer("TreesMidCrown", _build_simple_crown(Color.WHITE, MID_CROWN.y, MID_CROWN.x), LOD_FULL_DIST, LOD_MID_DIST, false, true)
	_mid_cone = _add_layer("TreesMidCone", _build_simple_cone(Color.WHITE, MID_CONE.y, MID_CONE.x), LOD_FULL_DIST, LOD_MID_DIST, false, true)
	_far = _add_layer("TreesFar", _build_far_crown(Color.WHITE, FAR_SHAPE.y, FAR_SHAPE.x * 2.0), LOD_MID_DIST, LOD_BILLBOARD_DIST, false, true)
	_far.cell_m = ChunkedMultiMesh.CELL_M * float(FAR_GROUP)
	# Detailed trees borrow the shadow of the simple ones: the difference can't be seen on the ground.
	_shade_crown = _add_layer("TreeShadowsCrown", _mid_crown.mesh, 0.0, LOD_FULL_DIST, true, false)
	_shade_cone = _add_layer("TreeShadowsCone", _mid_cone.mesh, 0.0, LOD_FULL_DIST, true, false)
	_shade_crown.shadow_only = true
	_shade_cone.shadow_only = true
	_bushes = _add_layer("Bushes", _build_bush(), 0.0, DETAIL_DIST, false, false)
	_rocks = _add_layer("Rocks", _build_rock(), 0.0, DETAIL_DIST * 1.4, false, false)
	_tufts = _add_layer("GrassTufts", _build_tuft(), 0.0, TUFT_DIST, false, false)


func _add_layer(n_name: String, mesh: Mesh, v_begin: float, v_end: float, shadows: bool, colors: bool) -> ChunkedMultiMesh:
	var layer: ChunkedMultiMesh = ChunkedMultiMesh.create(n_name, mesh, _foliage_mat, v_begin, v_end, shadows, colors)
	add_child(layer)
	return layer


func _build_broadleaf(leaf_col: Color, bark_col: Color, h: float, rad: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cylinder(st, Vector3(0.0, 0.0, 0.0), 0.32, 0.18, h * 0.50, 4, bark_col)
	# Three overlapping clusters keep an irregular silhouette at under half the triangles of the old five.
	_add_blob(st, Vector3(0.0, h * 0.72, 0.0), Vector3(rad * 0.88, rad * 0.66, rad * 0.88), 9, leaf_col.lightened(0.05))
	_add_blob(st, Vector3(rad * 0.50, h * 0.57, rad * 0.28), Vector3(rad * 0.64, rad * 0.50, rad * 0.60), 6, leaf_col, 3)
	_add_blob(st, Vector3(-rad * 0.46, h * 0.56, -rad * 0.28), Vector3(rad * 0.62, rad * 0.48, rad * 0.58), 6, leaf_col.darkened(0.07), 3)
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
	_add_blob(st, Vector3(1.2, 2.8, 0.8), Vector3(1.3, 1.8, 1.3), 6, Color(0.28, 0.36, 0.19), 3)
	_add_blob(st, Vector3(-1.2, 2.7, -0.7), Vector3(1.3, 1.8, 1.3), 6, Color(0.28, 0.36, 0.19), 3)
	st.generate_normals()
	return st.commit()


func _build_simple_crown(col: Color, h: float, rad: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cylinder(st, Vector3.ZERO, 0.3, 0.2, h * 0.45, 3, Color(0.75, 0.50, 0.70))
	_add_blob(st, Vector3(0.0, h * 0.65, 0.0), Vector3(rad, rad * 0.8, rad), 6, col, 3)
	st.generate_normals()
	return st.commit()


func _build_simple_cone(col: Color, h: float, rad: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_cone(st, Vector3(0.0, 1.0, 0.0), rad, h - 1.0, 5, col)
	st.generate_normals()
	return st.commit()


func _build_far_crown(col: Color, h: float, w: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = w * 0.5
	# A four-sided crown, a few dots high on screen: rounded a little by its light top.
	var top: Vector3 = Vector3(0.0, h, 0.0)
	for i: int in range(4):
		var a: float = float(i) * PI * 0.5
		var p0: Vector3 = Vector3(cos(a) * hw, h * 0.22, sin(a) * hw)
		var p1: Vector3 = Vector3(cos(a + PI * 0.5) * hw, h * 0.22, sin(a + PI * 0.5) * hw)
		st.set_color(col.darkened(0.10)); st.add_vertex(p0)
		st.set_color(col.darkened(0.10)); st.add_vertex(p1)
		st.set_color(col.lightened(0.06)); st.add_vertex(top)
	st.generate_normals()
	return st.commit()


func _build_bush() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_blob(st, Vector3(0.0, 0.5, 0.0), Vector3(0.95, 0.65, 0.90), 5, Color(0.24, 0.32, 0.14), 3)
	_add_blob(st, Vector3(0.45, 0.4, 0.25), Vector3(0.60, 0.48, 0.55), 4, Color(0.29, 0.36, 0.16), 3)
	st.generate_normals()
	return st.commit()


func _build_rock() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_blob(st, Vector3(0.0, 0.35, 0.0), Vector3(0.85, 0.55, 0.72), 5, Color(0.42, 0.41, 0.39), 3)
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


func _add_blob(st: SurfaceTool, center: Vector3, radii: Vector3, segs: int, col: Color, rings: int = 4) -> void:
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
