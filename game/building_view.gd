class_name BuildingView
extends Node3D
## Renders procedural architectural buildings and designed lots rotating toward roads with 3-tier textured LOD.

const DEFAULT_LOD_FULL_DISTANCE: float = 340.0
const DEFAULT_LOD_CULL_DISTANCE: float = 1600.0
const APARTMENT_CLOSE_DISTANCE: float = 42.0
const OWNER_CLOSE_DISTANCE: float = 95.0
const CONSTRUCTION_DAYS: int = 12
## Past this many buildings each district shares fewer model variants, which cuts draw calls but keeps real architecture.
const DENSE_CITY_BUILDINGS: int = 1800
## How far a themed building may leave the colours of its theme. Themes not named here keep them exactly.
const OWN_COLOUR: Dictionary = {"european": 0.25, "american": 0.45, "indian": 0.20}
const CHUNKS_PER_FRAME: int = 2
## From far away this many chunks across are drawn together, which is where most draw calls of a big city came from.
const FAR_BLOCK_CHUNKS: int = 2
const PARTIAL_REBUILD_CHUNKS: int = 8

var sim_world: SimWorld
var lod_full_distance: float = DEFAULT_LOD_FULL_DISTANCE
var lod_cull_distance: float = DEFAULT_LOD_CULL_DISTANCE
var _chunk_multimeshes: Dictionary = {} # Vector2i -> Dictionary(batch_key -> MultiMeshInstance3D)
var _chunk_mid_meshes: Dictionary = {} # Vector2i -> Dictionary(batch_key -> MultiMeshInstance3D)
var _chunk_lod_boxes: Dictionary = {} # block Vector2i -> Dictionary(far_key -> MultiMeshInstance3D)
var _chunk_far: Dictionary = {} # chunk Vector2i -> Dictionary(far_key -> {"mesh", "mat", "xforms", "own"})
var _chunk_shadows: Dictionary = {} # Vector2i -> Dictionary(batch_key -> MultiMeshInstance3D), the plain shape that throws the shadow
var _dirty_chunks: Dictionary = {}
var _generator: BuildingGenerator
var _facade_material: ShaderMaterial
var _abandoned_material: ShaderMaterial
var _apartment_material: ShaderMaterial
var _apartment_maps: bool = true
var _scaffolding_mesh: ArrayMesh
var _scaffolding_mmi: MultiMeshInstance3D
var _model_mesh_cache: Dictionary = {}
var _initialized_live: bool = false
var _construction_end_day: Dictionary = {} # building_id -> int day when scaffolding comes down
var _last_positions: Dictionary = {} # building_id -> Vector3 for demolition dust
var _dust_puffs: Array[Dictionary] = []


func get_facade_material() -> ShaderMaterial:
	_ensure_shared_resources()
	return _facade_material


func get_abandoned_facade_material() -> ShaderMaterial:
	_ensure_shared_resources()
	return _abandoned_material


## A camera query uses the same simple walls and roofs as the shadow batch.
func camera_bounds_at(point: Vector3) -> AABB:
	if sim_world == null:
		return AABB()
	var terrain: TerrainMap = sim_world.terrain
	var tile_size: float = terrain.tile_size
	var building: Dictionary = sim_world.get_building_at(floori(point.x / tile_size), floori(point.z / tile_size))
	if building.is_empty():
		return AABB()
	var origin: Vector2i = building["origin"] as Vector2i
	var size: Vector2i = building["size"] as Vector2i
	var ground: float = maxf(terrain.get_tile_height(origin.x, origin.y), terrain.sea_level)
	var centre: Vector2 = (Vector2(origin) + Vector2(size) * 0.5) * tile_size
	var chunk: Vector2i = origin / terrain.chunk_size
	var dense: bool = sim_world.buildings.size() > DENSE_CITY_BUILDINGS
	var mesh: Mesh = _mesh_pack_for(_mesh_params(building, chunk, dense), tile_size)["far"] as Mesh
	var transform_at_lot := Transform3D(Basis(Vector3.UP, _facing_yaw(building)), Vector3(centre.x, ground, centre.y))
	return transform_at_lot * mesh.get_aabb()


func setup(p_world: SimWorld) -> void:
	sim_world = p_world
	_initialized_live = false
	_construction_end_day.clear()
	_last_positions.clear()
	_ensure_shared_resources()
	if not sim_world.building_added.is_connected(_on_building_added):
		sim_world.building_added.connect(_on_building_added)
	if not sim_world.building_removed.is_connected(_on_building_removed):
		sim_world.building_removed.connect(_on_building_removed)
	if not sim_world.building_state_changed.is_connected(_on_building_changed):
		sim_world.building_state_changed.connect(_on_building_changed)
	if not sim_world.tick_passed.is_connected(_on_tick_passed):
		sim_world.tick_passed.connect(_on_tick_passed)
	_cache_positions()
	mark_all_dirty()
	flush_dirty_chunks()
	_initialized_live = true


func _process(delta: float) -> void:
	if not _dirty_chunks.is_empty():
		flush_dirty_chunks(CHUNKS_PER_FRAME)
	if not _dust_puffs.is_empty():
		_update_dust_puffs(delta)


func mark_all_dirty() -> void:
	if sim_world == null:
		return
	for cy: int in range(sim_world.terrain.get_chunk_count_y()):
		for cx: int in range(sim_world.terrain.get_chunk_count_x()):
			_dirty_chunks[Vector2i(cx, cy)] = true


## With a limit, the remaining chunks wait for the next frames so a month of growth doesn't freeze the picture.
func flush_dirty_chunks(limit: int = 0) -> void:
	if sim_world == null or _dirty_chunks.is_empty():
		return
	_ensure_shared_resources()
	var cs: int = sim_world.terrain.chunk_size
	var chunk_buckets: Dictionary = {}
	var coords: Array = _dirty_chunks.keys()
	if limit > 0 and coords.size() > limit:
		coords = coords.slice(0, limit)
	for coord_v: Variant in coords:
		chunk_buckets[coord_v as Vector2i] = {}

	var dense: bool = sim_world.buildings.size() > DENSE_CITY_BUILDINGS
	if coords.size() <= PARTIAL_REBUILD_CHUNKS:
		for chunk_v: Variant in chunk_buckets.keys():
			for b: Dictionary in _buildings_in_chunk(chunk_v as Vector2i, cs):
				_bucket_building(b, chunk_v as Vector2i, chunk_buckets, dense)
	else:
		for b_v: Variant in sim_world.buildings.values():
			var b: Dictionary = b_v as Dictionary
			var origin: Vector2i = b["origin"] as Vector2i
			_bucket_building(b, Vector2i(origin.x / cs, origin.y / cs), chunk_buckets, dense)

	var blocks: Dictionary = {}
	for chunk_v: Variant in chunk_buckets.keys():
		_rebuild_chunk(chunk_v as Vector2i, chunk_buckets[chunk_v] as Dictionary, dense)
		_dirty_chunks.erase(chunk_v)
		blocks[(chunk_v as Vector2i) / FAR_BLOCK_CHUNKS] = true
	for block_v: Variant in blocks.keys():
		_rebuild_far_block(block_v as Vector2i)
	_refresh_scaffolding()


func _bucket_building(b: Dictionary, chunk: Vector2i, chunk_buckets: Dictionary, dense: bool) -> void:
	if not chunk_buckets.has(chunk):
		return
	var by_key: Dictionary = chunk_buckets[chunk] as Dictionary
	var batch_key: String = _batch_key_for(_mesh_params(b, chunk, dense))
	if not by_key.has(batch_key):
		by_key[batch_key] = []
	(by_key[batch_key] as Array).append(b)


## Reads the chunk's tiles rather than every building in the city, so one new house never costs a full pass.
func _buildings_in_chunk(chunk: Vector2i, cs: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for y: int in range(chunk.y * cs, mini(sim_world.height, (chunk.y + 1) * cs)):
		for x: int in range(chunk.x * cs, mini(sim_world.width, (chunk.x + 1) * cs)):
			var bid: int = sim_world.tile_to_building[y * sim_world.width + x]
			if bid >= 0 and sim_world.buildings.has(bid):
				var b: Dictionary = sim_world.buildings[bid] as Dictionary
				if (b["origin"] as Vector2i) == Vector2i(x, y):
					found.append(b)
	return found


func get_rendered_instance_count() -> int:
	var total: int = 0
	for by_key_v: Variant in _chunk_multimeshes.values():
		for mmi_v: Variant in (by_key_v as Dictionary).values():
			total += (mmi_v as MultiMeshInstance3D).multimesh.instance_count
	return total


func get_multimesh_batch_count() -> int:
	var count: int = 0
	for by_key_v: Variant in _chunk_multimeshes.values():
		count += (by_key_v as Dictionary).size()
	return count


func get_lod_mid_batch_count() -> int:
	var count: int = 0
	for by_key_v: Variant in _chunk_mid_meshes.values():
		count += (by_key_v as Dictionary).size()
	return count


func get_lod_box_batch_count() -> int:
	var count: int = 0
	for by_key_v: Variant in _chunk_lod_boxes.values():
		count += (by_key_v as Dictionary).size()
	return count


func has_real_mesh(model_path: String) -> bool:
	_ensure_shared_resources()
	if _model_mesh_cache.has(model_path):
		return true
	if not model_path.is_empty() and ResourceLoader.exists(model_path):
		var res: Resource = load(model_path)
		if res != null:
			_model_mesh_cache[model_path] = res
			return true
	return false


func set_apartment_maps(use_maps: bool) -> void:
	if use_maps == _apartment_maps:
		return
	_apartment_maps = use_maps
	if _apartment_material != null:
		_apartment_material = BlenderApartment.material(use_maps)
		for store: Dictionary in [_chunk_multimeshes, _chunk_mid_meshes]:
			for batches: Dictionary in store.values():
				for instance: MultiMeshInstance3D in batches.values():
					if instance.has_meta("blender_apartment"):
						instance.material_override = _apartment_material


func _full_distance(instance: MultiMeshInstance3D) -> float:
	if instance.has_meta("blender_apartment"):
		return minf(lod_full_distance, APARTMENT_CLOSE_DISTANCE)
	if instance.has_meta("owner_building"):
		return minf(lod_full_distance, OWNER_CLOSE_DISTANCE)
	return lod_full_distance


func set_lod_distances(full_dist: float, cull_dist: float) -> void:
	lod_full_distance = maxf(1.0, full_dist)
	lod_cull_distance = maxf(lod_full_distance + 2.0, cull_dist)
	var mid_dist: float = lerpf(lod_full_distance, lod_cull_distance, 0.45)
	for store: Dictionary in [_chunk_multimeshes, _chunk_shadows]:
		for by_key_v: Variant in store.values():
			for mmi_v: Variant in (by_key_v as Dictionary).values():
				var mmi: MultiMeshInstance3D = mmi_v as MultiMeshInstance3D
				ViewScale.set_range(mmi, 0.0, _full_distance(mmi))
	for by_key_v: Variant in _chunk_mid_meshes.values():
		for mmi_v: Variant in (by_key_v as Dictionary).values():
			var mmi: MultiMeshInstance3D = mmi_v as MultiMeshInstance3D
			ViewScale.set_range(mmi, _full_distance(mmi), 0.0)
	for by_key_v: Variant in _chunk_lod_boxes.values():
		for mmi_v: Variant in (by_key_v as Dictionary).values():
			var mmi: MultiMeshInstance3D = mmi_v as MultiMeshInstance3D
			ViewScale.set_range(mmi, mid_dist, lod_cull_distance)


func get_lod_level_for_distance(distance_m: float) -> String:
	if distance_m < lod_full_distance:
		return "full"
	if distance_m < lod_cull_distance:
		return "box"
	return "culled"


func _mesh_params(b: Dictionary, chunk: Vector2i, dense: bool) -> Dictionary:
	var style_id: String = BuildingGenerator.pick_style_for_building(b)
	var bid: int = int(b.get("id", 0))
	var floors: int = BuildingGenerator.floors_for_building(b, style_id)
	var tier: int = int(b.get("tier", 1))
	var variant: int = bid % 8
	if dense:
		variant = ((bid / 6) % 2 + absi(chunk.x * 3 + chunk.y * 5) * 2) % 8
		tier = 2
		if floors > 5:
			floors = floors / 3 * 3
	var apartment: String = ""
	var owner_building: String = ""
	var abandoned: bool = bool(b.get("abandoned", false))
	var zone_cat: int = int(b.get("zone_cat", 0))
	var density: int = int(b.get("density", 1))
	var sz: Vector2i = b["size"] as Vector2i
	if not abandoned and zone_cat == Zones.Category.RESIDENTIAL and density >= 2 and (sz.x >= 3 or sz.y >= 3):
		# Keep storeys and doors close to authored proportions before fitting
		# the whole silhouette to the existing lot and far mesh.
		if floors >= 9:
			apartment = "buff"
		elif floors >= 7:
			apartment = "white" if floors == 8 and variant % 2 == 0 else "red"
		else:
			apartment = "brown"
	elif not abandoned and (zone_cat == Zones.Category.RESIDENTIAL or zone_cat == Zones.Category.COMMERCIAL):
		owner_building = _pick_owner_building(b, floors, variant, dense)
	return {"style": style_id, "size": b["size"], "floors": floors, "tier": tier, "variant": variant,
		"abandoned": abandoned, "apartment": apartment, "owner_building": owner_building}


func _pick_owner_building(b: Dictionary, floors: int, variant: int, dense: bool) -> String:
	var zone_cat: int = int(b.get("zone_cat", 0))
	var density: int = int(b.get("density", 1))
	var kind: String = str(b.get("kind", ""))
	if dense:
		if zone_cat == Zones.Category.RESIDENTIAL:
			return "Street_Row_01"
		return "Street_Row_05" if density >= 3 or kind == "offices" else "Street_Row_04"
	var corner: bool = _is_corner_lot(b)
	if corner:
		if zone_cat == Zones.Category.COMMERCIAL and (density >= 3 or kind == "offices" or floors >= 6):
			return "Street_Corner_02"
		if zone_cat == Zones.Category.COMMERCIAL or density >= 2:
			return "Street_Corner_03" if variant % 2 == 0 else "Street_Corner_01"
		return "Street_Corner_01"
	if zone_cat == Zones.Category.RESIDENTIAL:
		if density <= 1:
			return "Street_Row_01" if variant % 2 == 0 else "Street_Row_04"
		var mid_res: Array[String] = ["Street_Row_03", "Street_Row_02", "Street_Row_05"]
		return mid_res[posmod(variant, mid_res.size())]
	if kind == "offices" or density >= 3:
		return "Street_Row_05" if variant % 2 == 0 else "Street_Row_02"
	if density == 2:
		return "Street_Row_02" if variant % 2 == 0 else "Street_Row_03"
	return "Street_Row_04" if variant % 2 == 0 else "Street_Row_01"


func _is_corner_lot(b: Dictionary) -> bool:
	if sim_world == null:
		return false
	var origin: Vector2i = b["origin"] as Vector2i
	var sz: Vector2i = b["size"] as Vector2i
	var rg: RoadGraph = sim_world.road_graph
	var has_x: bool = false
	var has_z: bool = false
	for dx: int in range(sz.x):
		if rg.has_road(Vector2i(origin.x + dx, origin.y - 1)) or rg.has_road(Vector2i(origin.x + dx, origin.y + sz.y)):
			has_z = true
			break
	for dy: int in range(sz.y):
		if rg.has_road(Vector2i(origin.x - 1, origin.y + dy)) or rg.has_road(Vector2i(origin.x + sz.x, origin.y + dy)):
			has_x = true
			break
	return has_x and has_z


## What one building picks for itself: wall colour, roof, windows, and how far its walls may leave the model's own colour.
## This costs no extra draw calls, so it is how neighbours with the same model are told apart.
static func own_look(building_id: int, theme: String, use_kind: int = 0) -> Color:
	var free: float = float(OWN_COLOUR.get(theme.get_slice("_", 0), 0.0)) if not theme.is_empty() else 0.80
	# The shader colours roofs by use when seen from afar: twice the zone category rides along with the fourth number.
	if not theme.begins_with("mono"):
		free += 2.0 * float(use_kind)
	# Multiplying by three unrelated fractions spreads numbers that follow each other evenly over all choices.
	return Color(fposmod(float(building_id) * 0.61803, 1.0), fposmod(float(building_id) * 0.75488, 1.0), fposmod(float(building_id) * 0.56984 + 0.31, 1.0), free)


func _batch_key_for(p: Dictionary) -> String:
	var sz: Vector2i = p["size"] as Vector2i
	var owner_id: String = str(p.get("owner_building", ""))
	if not owner_id.is_empty():
		return "owner|%s|%d|%d" % [owner_id, sz.x, sz.y]
	return "%s|%d|%d|%d|%d|%d|%s|%s" % [p["style"], sz.x, sz.y, p["floors"], p["tier"], p["variant"],
		"ab" if bool(p["abandoned"]) else "ok", p["apartment"]]


func _on_building_added(building_id: int) -> void:
	if _initialized_live and sim_world != null and sim_world.buildings.size() <= DENSE_CITY_BUILDINGS:
		_construction_end_day[building_id] = sim_world.tick_count + CONSTRUCTION_DAYS
	_on_building_changed(building_id)


func _on_building_removed(building_id: int) -> void:
	_construction_end_day.erase(building_id)
	if not _last_positions.has(building_id):
		mark_all_dirty()
		return
	var pos: Vector3 = _last_positions[building_id] as Vector3
	_spawn_dust_puff(pos)
	_last_positions.erase(building_id)
	_mark_position_dirty(pos)


## Footprint centres can sit in the next chunk over, so the neighbours a building could have started in are included.
func _mark_position_dirty(pos: Vector3) -> void:
	var cs: int = sim_world.terrain.chunk_size
	var t: Vector2i = sim_world.terrain.world_to_tile(pos)
	for off: Vector2i in [Vector2i(0, 0), Vector2i(-2, 0), Vector2i(0, -2), Vector2i(-2, -2)]:
		var q: Vector2i = t + off
		if q.x >= 0 and q.y >= 0:
			_dirty_chunks[Vector2i(q.x / cs, q.y / cs)] = true


## The cheat menu: every building still under scaffolding is finished at once.
func finish_construction() -> void:
	if _construction_end_day.is_empty():
		return
	_construction_end_day.clear()
	_refresh_scaffolding()


func _on_tick_passed(tick_idx: int) -> void:
	if _construction_end_day.is_empty():
		return
	var done: Array[int] = []
	for bid_v: Variant in _construction_end_day.keys():
		if tick_idx >= int(_construction_end_day[bid_v]):
			done.append(int(bid_v))
	if not done.is_empty():
		for bid: int in done:
			_construction_end_day.erase(bid)
		_refresh_scaffolding()


func _on_building_changed(building_id: int) -> void:
	if sim_world == null:
		return
	var cs: int = sim_world.terrain.chunk_size
	if sim_world.buildings.has(building_id):
		var b: Dictionary = sim_world.buildings[building_id] as Dictionary
		var origin: Vector2i = b["origin"] as Vector2i
		var sz: Vector2i = b["size"] as Vector2i
		var ts: float = sim_world.terrain.tile_size
		_last_positions[building_id] = Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, sim_world.terrain.get_tile_height(origin.x, origin.y) + 2.0, (float(origin.y) + float(sz.y) * 0.5) * ts)
		_dirty_chunks[Vector2i(origin.x / cs, origin.y / cs)] = true
	else:
		mark_all_dirty()


func _cache_positions() -> void:
	if sim_world == null:
		return
	var ts: float = sim_world.terrain.tile_size
	for bid_v: Variant in sim_world.buildings.keys():
		var b: Dictionary = sim_world.buildings[bid_v] as Dictionary
		var origin: Vector2i = b["origin"] as Vector2i
		var sz: Vector2i = b["size"] as Vector2i
		_last_positions[int(bid_v)] = Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, sim_world.terrain.get_tile_height(origin.x, origin.y) + 2.0, (float(origin.y) + float(sz.y) * 0.5) * ts)


func _rebuild_chunk(chunk: Vector2i, by_key: Dictionary, dense: bool) -> void:
	var existing: Dictionary = _chunk_multimeshes.get(chunk, {}) as Dictionary
	var existing_mid: Dictionary = _chunk_mid_meshes.get(chunk, {}) as Dictionary
	var existing_shadow: Dictionary = _chunk_shadows.get(chunk, {}) as Dictionary
	_prune_chunk_dict(existing, by_key)
	_prune_chunk_dict(existing_shadow, by_key)
	_prune_chunk_dict(existing_mid, by_key)
	var far: Dictionary = {}

	var ts: float = sim_world.terrain.tile_size
	for b_key_v: Variant in by_key.keys():
		var b_key: String = str(b_key_v)
		var list: Array = by_key[b_key] as Array
		var sample: Dictionary = list[0] as Dictionary
		var is_abandoned: bool = bool(sample.get("abandoned", false))
		var mat: ShaderMaterial = _abandoned_material if is_abandoned else _facade_material
		var params: Dictionary = _mesh_params(sample, chunk, dense)
		var owner_id: String = str(params.get("owner_building", ""))
		var owner_pack: Dictionary = OwnerModels.street_building(owner_id) if not owner_id.is_empty() else {}
		var full_mesh: Mesh
		var mid_mesh: Mesh
		var far_mesh: Mesh
		var apartment: Dictionary = {}
		var near_mat: Material = mat
		var far_mat: Material = mat
		var close_distance: float = lod_full_distance
		var source_bounds := AABB()
		var owner_base: Vector3 = Vector3.ONE
		if not owner_pack.is_empty():
			full_mesh = owner_pack["near"] as Mesh
			mid_mesh = owner_pack["mid"] as Mesh
			far_mesh = owner_pack["far"] as Mesh
			owner_base = owner_pack["base_size"] as Vector3
			near_mat = null
			far_mat = null
			close_distance = minf(lod_full_distance, OWNER_CLOSE_DISTANCE)
		else:
			var pack: Dictionary = _mesh_pack_for(params, ts)
			full_mesh = pack["full"] as Mesh
			mid_mesh = pack["mid"] as Mesh
			far_mesh = pack["far"] as Mesh
			apartment = BlenderApartment.model_pair(params["apartment"])
			if not apartment.is_empty():
				full_mesh = apartment["close"] as Mesh
				mid_mesh = apartment["mid"] as Mesh
				source_bounds = full_mesh.get_aabb().merge(mid_mesh.get_aabb())
				if _apartment_material == null:
					_apartment_material = BlenderApartment.material(_apartment_maps)
				near_mat = _apartment_material
				close_distance = minf(lod_full_distance, APARTMENT_CLOSE_DISTANCE)
		var short_name: String = b_key.replace("|", "_").get_file().get_basename()

		var mmi: MultiMeshInstance3D = _get_or_create_mmi(existing, b_key, "Bld_%d_%d_%s" % [chunk.x, chunk.y, short_name], full_mesh, near_mat, 0.0, close_distance)
		var mmmi: MultiMeshInstance3D = _get_or_create_mmi(existing_mid, b_key, "BldMid_%d_%d_%s" % [chunk.x, chunk.y, short_name], mid_mesh, near_mat, close_distance, 0.0)
		if not apartment.is_empty():
			mmi.set_meta("blender_apartment", true)
			mmmi.set_meta("blender_apartment", true)
		elif not owner_pack.is_empty():
			mmi.set_meta("owner_building", true)
			mmmi.set_meta("owner_building", true)
		var smmi: MultiMeshInstance3D = _get_or_create_mmi(existing_shadow, b_key, "BldShadow_%d_%d_%s" % [chunk.x, chunk.y, short_name], far_mesh, mat, 0.0, lod_full_distance, true)

		var mm_ref: MultiMesh = mmi.multimesh
		var mmm_ref: MultiMesh = mmmi.multimesh
		# From far away the variants and tiers of one style and height look the same, so they share a batch.
		var far_key: String = b_key if not owner_pack.is_empty() else "%s|%d|%d|%d|%s" % [b_key.get_slice("|", 0), int(b_key.get_slice("|", 1)), int(b_key.get_slice("|", 2)), int(b_key.get_slice("|", 3)) / 3, b_key.get_slice("|", 6)]
		if not far.has(far_key):
			var xforms: Array[Transform3D] = []
			var owns: Array[Color] = []
			far[far_key] = {"mesh": far_mesh, "mat": far_mat, "xforms": xforms, "own": owns}
		var far_entry: Dictionary = far[far_key] as Dictionary
		mm_ref.instance_count = list.size()
		mmm_ref.instance_count = list.size()
		smmi.multimesh.instance_count = list.size()
		for i: int in range(list.size()):
			var b: Dictionary = list[i] as Dictionary
			var origin: Vector2i = b["origin"] as Vector2i
			var sz: Vector2i = b["size"] as Vector2i
			var cx: float = (float(origin.x) + float(sz.x) * 0.5) * ts
			var cz: float = (float(origin.y) + float(sz.y) * 0.5) * ts
			var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
			var yaw: float = _facing_yaw(b)
			var basis: Basis = Basis(Vector3.UP, yaw)
			var xf: Transform3D = Transform3D(basis, Vector3(cx, gy, cz))
			var near_transform: Transform3D = xf
			var far_transform: Transform3D = xf
			if not owner_pack.is_empty():
				var local_size: Vector2i = Vector2i(sz.y, sz.x) if absf(basis.z.x) > 0.5 else sz
				var sx: float = (float(local_size.x) * ts * 0.96) / maxf(0.1, owner_base.x)
				var sz_scale: float = (float(local_size.y) * ts * 0.96) / maxf(0.1, owner_base.z)
				var target_h: float = float(b.get("height_m", owner_base.y))
				var sy: float = clampf(target_h / maxf(0.1, owner_base.y), 0.55, 2.2)
				near_transform = xf.scaled_local(Vector3(sx, sy, sz_scale))
				far_transform = near_transform
			elif not apartment.is_empty():
				var local_size: Vector2i = Vector2i(sz.y, sz.x) if absf(basis.z.x) > 0.5 else sz
				var extent: Vector3 = source_bounds.position.abs().max(source_bounds.end.abs())
				var factor := Vector3(float(local_size.x) * ts / (2.0 * extent.x),
					far_mesh.get_aabb().size.y / source_bounds.size.y,
					float(local_size.y) * ts / (2.0 * extent.z))
				near_transform = xf.scaled_local(factor)
			mm_ref.set_instance_transform(i, near_transform)
			mmm_ref.set_instance_transform(i, near_transform)
			(far_entry["xforms"] as Array[Transform3D]).append(far_transform)
			smmi.multimesh.set_instance_transform(i, far_transform)
			var own: Color = own_look(int(b.get("id", 0)), str(b.get("theme", "")), int(b.get("zone_cat", 0)))
			mm_ref.set_instance_custom_data(i, own)
			mmm_ref.set_instance_custom_data(i, own)
			(far_entry["own"] as Array[Color]).append(own)

	_store_chunk_dict(_chunk_multimeshes, chunk, existing)
	_store_chunk_dict(_chunk_shadows, chunk, existing_shadow)
	_store_chunk_dict(_chunk_mid_meshes, chunk, existing_mid)
	_store_chunk_dict(_chunk_far, chunk, far)


## The far shapes of a block of chunks. Its full and middle models hang on it (visibility parent), so the block switches as one and no
## building is ever drawn twice or not at all.
func _rebuild_far_block(block: Vector2i) -> void:
	var merged: Dictionary = {}
	var chunks: Array[Vector2i] = []
	for dy: int in range(FAR_BLOCK_CHUNKS):
		for dx: int in range(FAR_BLOCK_CHUNKS):
			var chunk: Vector2i = block * FAR_BLOCK_CHUNKS + Vector2i(dx, dy)
			chunks.append(chunk)
			var far: Dictionary = _chunk_far.get(chunk, {}) as Dictionary
			for key: Variant in far.keys():
				var e: Dictionary = far[key] as Dictionary
				if not merged.has(key):
					var xforms: Array[Transform3D] = []
					var owns: Array[Color] = []
					merged[key] = {"mesh": e["mesh"], "mat": e["mat"], "xforms": xforms, "own": owns}
				((merged[key] as Dictionary)["xforms"] as Array[Transform3D]).append_array(e["xforms"] as Array[Transform3D])
				((merged[key] as Dictionary)["own"] as Array[Color]).append_array(e["own"] as Array[Color])

	var existing: Dictionary = _chunk_lod_boxes.get(block, {}) as Dictionary
	_prune_chunk_dict(existing, merged)
	var mid_dist: float = lerpf(lod_full_distance, lod_cull_distance, 0.45)
	var bounds: AABB = AABB()
	var nodes: Array[MultiMeshInstance3D] = []
	for key: Variant in merged.keys():
		var e: Dictionary = merged[key] as Dictionary
		var mmi: MultiMeshInstance3D = _get_or_create_mmi(existing, str(key), "BldFar_%d_%d_%d" % [block.x, block.y, nodes.size()], e["mesh"] as Mesh, e["mat"] as Material, mid_dist, lod_cull_distance)
		var xforms: Array[Transform3D] = e["xforms"] as Array[Transform3D]
		mmi.multimesh.mesh = e["mesh"] as Mesh
		mmi.multimesh.instance_count = xforms.size()
		for i: int in range(xforms.size()):
			mmi.multimesh.set_instance_transform(i, xforms[i])
			mmi.multimesh.set_instance_custom_data(i, (e["own"] as Array[Color])[i])
		mmi.custom_aabb = AABB()
		bounds = mmi.get_aabb() if nodes.is_empty() else bounds.merge(mmi.get_aabb())
		nodes.append(mmi)
	for mmi: MultiMeshInstance3D in nodes:
		mmi.custom_aabb = bounds
	_store_chunk_dict(_chunk_lod_boxes, block, existing)

	for chunk: Vector2i in chunks:
		for store: Dictionary in [_chunk_multimeshes, _chunk_mid_meshes]:
			for mmi_v: Variant in (store.get(chunk, {}) as Dictionary).values():
				var node: MultiMeshInstance3D = mmi_v as MultiMeshInstance3D
				node.visibility_parent = node.get_path_to(nodes[0]) if not nodes.is_empty() else NodePath()


func _prune_chunk_dict(existing: Dictionary, by_key: Dictionary) -> void:
	for old_key: Variant in existing.keys():
		if not by_key.has(old_key):
			(existing[old_key] as MultiMeshInstance3D).queue_free()
			existing.erase(old_key)


func _store_chunk_dict(store: Dictionary, chunk: Vector2i, existing: Dictionary) -> void:
	if existing.is_empty():
		store.erase(chunk)
	else:
		store[chunk] = existing


func _get_or_create_mmi(dict: Dictionary, key: String, node_name: String, mesh: Mesh, mat: Material, r_begin: float, r_end: float, shadow_only: bool = false) -> MultiMeshInstance3D:
	var mmi: MultiMeshInstance3D = dict.get(key) as MultiMeshInstance3D
	if mmi == null:
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = not shadow_only
		mm.mesh = mesh
		mmi = MultiMeshInstance3D.new()
		mmi.name = node_name
		mmi.multimesh = mm
		mmi.material_override = mat
		ViewScale.set_range(mmi, r_begin, r_end)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow_only else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		dict[key] = mmi
	else:
		mmi.material_override = mat
	return mmi


func _refresh_scaffolding() -> void:
	if _scaffolding_mmi == null or sim_world == null:
		return
	var active: Array[Transform3D] = []
	var ts: float = sim_world.terrain.tile_size
	for bid_v: Variant in _construction_end_day.keys():
		var bid: int = int(bid_v)
		if not sim_world.buildings.has(bid):
			continue
		var b: Dictionary = sim_world.buildings[bid] as Dictionary
		var origin: Vector2i = b["origin"] as Vector2i
		var sz: Vector2i = b["size"] as Vector2i
		var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
		var h: float = maxf(4.0, float(b.get("height_m", 6.0)))
		var xf: Transform3D = Transform3D(Basis.from_scale(Vector3(float(sz.x) * ts * 0.86, h, float(sz.y) * ts * 0.86)), Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, gy, (float(origin.y) + float(sz.y) * 0.5) * ts))
		active.append(xf)
	_scaffolding_mmi.multimesh.instance_count = active.size()
	for i: int in range(active.size()):
		_scaffolding_mmi.multimesh.set_instance_transform(i, active[i])


func _spawn_dust_puff(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 2.4
	sph.height = 3.2
	sph.radial_segments = 8
	sph.rings = 4
	mi.mesh = sph
	var dm: StandardMaterial3D = StandardMaterial3D.new()
	dm.albedo_color = Color(0.76, 0.72, 0.65, 0.55)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = dm
	mi.position = pos
	add_child(mi)
	_dust_puffs.append({"node": mi, "mat": dm, "age": 0.0, "life": 1.4})


func _update_dust_puffs(delta: float) -> void:
	for i: int in range(_dust_puffs.size() - 1, -1, -1):
		var d: Dictionary = _dust_puffs[i]
		var age: float = float(d["age"]) + delta
		var life: float = float(d["life"])
		d["age"] = age
		var mi: MeshInstance3D = d["node"] as MeshInstance3D
		if age >= life:
			mi.queue_free()
			_dust_puffs.remove_at(i)
		else:
			var t: float = age / life
			mi.scale = Vector3.ONE * (1.0 + t * 2.4)
			mi.position.y += delta * 2.8
			(d["mat"] as StandardMaterial3D).albedo_color.a = (1.0 - t) * 0.55


func _mesh_pack_for(p: Dictionary, ts: float) -> Dictionary:
	return _generator.get_or_build(str(p["style"]), p["size"] as Vector2i, ts, int(p["floors"]), int(p["tier"]), int(p["variant"]), bool(p["abandoned"]))


func _facing_yaw(b: Dictionary) -> float:
	var lid: int = int(b.get("lot_id", -1))
	var fdir: Vector2i = Vector2i(0, 1)
	if sim_world.lot_subdivider.lots.has(lid):
		fdir = sim_world.lot_subdivider.lots[lid].get("facing", Vector2i(0, 1)) as Vector2i
	if fdir == Vector2i(0, 1):
		return 0.0
	if fdir == Vector2i(1, 0):
		return PI * 0.5
	if fdir == Vector2i(0, -1):
		return PI
	if fdir == Vector2i(-1, 0):
		return -PI * 0.5
	return 0.0


func _ensure_shared_resources() -> void:
	if _generator == null:
		_generator = BuildingGenerator.new()
	if _facade_material == null:
		_facade_material = ShaderNoise.make_material("res://game/shaders/building_facade.gdshader")
		_facade_material.set_shader_parameter("abandoned_mode", 0.0)
	if _abandoned_material == null:
		_abandoned_material = _facade_material.duplicate() as ShaderMaterial
		_abandoned_material.set_shader_parameter("abandoned_mode", 1.0)
	if _scaffolding_mmi == null and is_inside_tree():
		_scaffolding_mesh = BuildingLotBuilder.build_scaffolding_mesh()
		var smm: MultiMesh = MultiMesh.new()
		smm.transform_format = MultiMesh.TRANSFORM_3D
		smm.mesh = _scaffolding_mesh
		_scaffolding_mmi = MultiMeshInstance3D.new()
		_scaffolding_mmi.name = "ConstructionScaffolding"
		_scaffolding_mmi.multimesh = smm
		_scaffolding_mmi.material_override = _facade_material
		add_child(_scaffolding_mmi)
