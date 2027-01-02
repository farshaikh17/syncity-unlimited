class_name BuildingView
extends Node3D
## Renders procedural architectural buildings and designed lots rotating toward roads with 3-tier textured LOD.

const DEFAULT_LOD_FULL_DISTANCE: float = 340.0
const DEFAULT_LOD_CULL_DISTANCE: float = 1600.0
const APARTMENT_CLOSE_DISTANCE: float = 42.0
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
var _neighbours: OwnerNeighbours
var _neighbours_world: SimWorld
var lod_full_distance: float = DEFAULT_LOD_FULL_DISTANCE
var lod_cull_distance: float = DEFAULT_LOD_CULL_DISTANCE
var _chunk_multimeshes: Dictionary = {} # Vector2i -> Dictionary(batch_key -> MultiMeshInstance3D)
var _chunk_mid_meshes: Dictionary = {} # Vector2i -> Dictionary(batch_key -> MultiMeshInstance3D)
var _chunk_lod_boxes: Dictionary = {} # block Vector2i -> Dictionary(far_key -> MultiMeshInstance3D)
var _chunk_far: Dictionary = {} # chunk Vector2i -> Dictionary(far_key -> {"mesh", "mat", "xforms", "own"})
var _chunk_shadows: Dictionary = {} # Vector2i -> Dictionary(batch_key -> MultiMeshInstance3D), the plain shape that throws the shadow
var _dirty_chunks: Dictionary = {}
var _generator: BuildingGenerator
var _owner_layer: OwnerBuildingLayer
## False draws every building with the older generated models (used by tests of that path).
var use_owner_buildings: bool = true
## The approved building-stage models of a small home (construction_small_home, _s2, _s3, _s4): a new home under construction
## shows them one after the other instead of the finished house.
const HOME_STAGES: Array[String] = ["construction_small_home", "construction_small_home_s2", "construction_small_home_s3", "construction_small_home_s4"]
const DAMAGED_HOME: String = "damaged_home_cottage_sample"
var _stage_drawn: Dictionary = {} # building_id -> stage index being drawn
var _green_roofs: bool = false
var _facade_material: ShaderMaterial
var _abandoned_material: ShaderMaterial
var _apartment_material: ShaderMaterial
var _apartment_maps: bool = true
var _scaffolding_mesh: ArrayMesh
var _scaffolding_mmi: MultiMeshInstance3D
## Approved site machines (x7 excavator, loader, tipper, mixer) standing beside buildings under construction.
const SITE_MACHINES: Array[String] = [
	"vehicles/x7_tracked_excavator_yellow_near.glb", "vehicles/x7_wheel_loader_orange_near.glb",
	"vehicles/x7_tipper_dump_truck_orange_near.glb", "vehicles/x7_concrete_mixer_truck_amber_near.glb",
]
var _machine_mmis: Array[MultiMeshInstance3D] = []
var _model_mesh_cache: Dictionary = {}
var _initialized_live: bool = false
var _construction_end_day: Dictionary = {} # building_id -> int day when scaffolding comes down
var _turbine_construction_end_day: Dictionary = {} # utility IDs have their own namespace
var _known_turbines: Dictionary = {} # utility ID -> origin, for detecting new placements
var _last_positions: Dictionary = {} # building_id -> Vector3 for demolition dust
var _dust_puffs: Array[Dictionary] = []
var _last_sizes: Dictionary = {} # building_id -> Vector3(lot x, height, lot z) in metres, for the demolition
var _site_kit: SiteKit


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
	if sim_world != null and sim_world != p_world:
		if sim_world.utilities_changed.is_connected(_on_utility_construction_changed):
			sim_world.utilities_changed.disconnect(_on_utility_construction_changed)
		if sim_world.tick_passed.is_connected(_on_tick_passed):
			sim_world.tick_passed.disconnect(_on_tick_passed)
	sim_world = p_world
	OwnerBuildingTable.set_city_seed(p_world.seed_value)
	_initialized_live = false
	_construction_end_day.clear()
	_turbine_construction_end_day.clear()
	_stage_drawn.clear()
	_known_turbines = _turbines_now()
	_last_positions.clear()
	_last_sizes.clear()
	_ensure_shared_resources()
	_green_roofs = false
	RenderingServer.global_shader_parameter_set("city_green_roofs", 0.0)
	refresh_green_roofs()
	if not sim_world.building_added.is_connected(_on_building_added):
		sim_world.building_added.connect(_on_building_added)
	if not sim_world.building_removed.is_connected(_on_building_removed):
		sim_world.building_removed.connect(_on_building_removed)
	if not sim_world.building_state_changed.is_connected(_on_building_changed):
		sim_world.building_state_changed.connect(_on_building_changed)
	if not sim_world.tick_passed.is_connected(_on_tick_passed):
		sim_world.tick_passed.connect(_on_tick_passed)
	if not sim_world.utilities_changed.is_connected(_on_utility_construction_changed):
		sim_world.utilities_changed.connect(_on_utility_construction_changed)
	if _owner_layer != null:
		_owner_layer.clear_all()
	_cache_positions()
	mark_all_dirty()
	flush_dirty_chunks()
	_initialized_live = true


func _process(delta: float) -> void:
	refresh_green_roofs()
	if not _dirty_chunks.is_empty():
		flush_dirty_chunks(CHUNKS_PER_FRAME)
	if not _construction_end_day.is_empty():
		_refresh_scaffolding()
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
	if _owner_layer != null:
		_owner_layer.commit()
	_refresh_scaffolding()


func _bucket_building(b: Dictionary, chunk: Vector2i, chunk_buckets: Dictionary, dense: bool) -> void:
	if not chunk_buckets.has(chunk):
		return
	var by_key: Dictionary = chunk_buckets[chunk] as Dictionary
	var params: Dictionary = _mesh_params(b, chunk, dense)
	var batch_key: String = "@owner" if not str(params["owner_building"]).is_empty() else _batch_key_for(params)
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


## Buildings drawn with the new brick models (a plot with two houses counts once).
func get_owner_building_count() -> int:
	return _owner_layer.building_count() if _owner_layer != null else 0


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
	return minf(lod_full_distance, APARTMENT_CLOSE_DISTANCE) if instance.has_meta("blender_apartment") else lod_full_distance


func set_lod_distances(full_dist: float, cull_dist: float) -> void:
	lod_full_distance = maxf(1.0, full_dist)
	if _owner_layer != null:
		_owner_layer.quality_factor = clampf(lod_full_distance / 260.0, 0.55, 1.6)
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
	var abandoned: bool = bool(b.get("abandoned", false))
	var owner_building: String = _owner_model_for(b)
	if owner_building.is_empty() and not abandoned and int(b.get("zone_cat", 0)) == Zones.Category.RESIDENTIAL and int(b.get("density", 1)) >= 2:
		# Keep storeys and doors close to authored proportions before fitting
		# the whole silhouette to the existing lot and far mesh.
		if floors >= 9:
			apartment = "buff"
		elif floors >= 7:
			apartment = "white" if floors == 8 and variant % 2 == 0 else "red"
		else:
			apartment = "brown"
	return {"style": style_id, "size": b["size"], "floors": floors, "tier": tier, "variant": variant,
		"abandoned": abandoned, "apartment": apartment, "owner_building": owner_building}


## The new brick model a home, shop or office gets, or "" when it keeps its old model (other city looks, industry, services, abandoned).
func _owner_model_for(b: Dictionary) -> String:
	# A small home a disaster has damaged is drawn as the approved damaged cottage until somebody moves back in.
	if use_owner_buildings and bool(b.get("damaged", false)) and int(b.get("zone_cat", 0)) == Zones.Category.RESIDENTIAL and int(b.get("density", 1)) == 1 \
			and not OwnerModels.building_info(DAMAGED_HOME).is_empty():
		return DAMAGED_HOME
	if not use_owner_buildings or bool(b.get("abandoned", false)) or not OwnerBuildingTable.theme_allowed(str(b.get("theme", ""))):
		return ""
	var zone_cat: int = int(b.get("zone_cat", 0))
	if zone_cat != Zones.Category.RESIDENTIAL and zone_cat != Zones.Category.COMMERCIAL and zone_cat != Zones.Category.INDUSTRIAL:
		return ""
	var stage_id: String = construction_model_for(b)
	if not stage_id.is_empty():
		return stage_id
	return _neighbour_picker().model_for(b, _is_corner_lot(b))


## The picker that looks at neighbours (game/owner_neighbours.gd), made again when another city is opened.
func _neighbour_picker() -> OwnerNeighbours:
	if _neighbours == null or _neighbours_world != sim_world:
		_neighbours = OwnerNeighbours.new()
		_neighbours.setup(sim_world)
		_neighbours_world = sim_world
		_neighbours.prepare(_is_corner_lot)
	return _neighbours


## Which of the four building stages a new low-density home is in right now (0 to 3), or -1 when it is finished or is not a small home.
func construction_stage_of(b: Dictionary) -> int:
	var bid: int = int(b.get("id", -1))
	if sim_world == null or not _construction_end_day.has(bid):
		return -1
	if int(b.get("zone_cat", 0)) != Zones.Category.RESIDENTIAL or int(b.get("density", 1)) != 1:
		return -1
	var end_day: int = int(_construction_end_day[bid])
	var progress: float = clampf(float(sim_world.tick_count - (end_day - CONSTRUCTION_DAYS)) / float(CONSTRUCTION_DAYS), 0.0, 0.999)
	return int(progress * float(HOME_STAGES.size()))


## Share of its finished height that a big building shows in each of its four building steps, behind the scaffolding.
const RISE_STEPS: Array[float] = [0.25, 0.5, 0.75, 0.9]


## Which of the four building steps a big new building (towers, mid-rise blocks, big shops and factories) is in, 0 to 3, or -1 when it
## is finished, is not a big building, or is a small home, which shows its own four stage models instead.
func rising_stage_of(b: Dictionary) -> int:
	var bid: int = int(b.get("id", -1))
	if sim_world == null or not _construction_end_day.has(bid) or construction_stage_of(b) >= 0:
		return -1
	var cat: int = int(b.get("zone_cat", 0))
	if cat != Zones.Category.RESIDENTIAL and cat != Zones.Category.COMMERCIAL and cat != Zones.Category.INDUSTRIAL:
		return -1
	if int(b.get("density", 1)) < 2 and float(b.get("height_m", 0.0)) < 9.0:
		return -1
	var end_day: int = int(_construction_end_day[bid])
	var progress: float = clampf(float(sim_world.tick_count - (end_day - CONSTRUCTION_DAYS)) / float(CONSTRUCTION_DAYS), 0.0, 0.999)
	return int(progress * float(RISE_STEPS.size()))


## How much of its height a building is drawn with right now: a share while a big building is going up, otherwise all of it (1.0).
func rise_fraction(b: Dictionary) -> float:
	var stage: int = rising_stage_of(b)
	if stage < 0:
		return 1.0
	_stage_drawn[int(b.get("id", -1))] = stage
	return RISE_STEPS[stage]


## The stage of whichever kind of building step applies to this building, or -1.
func build_step_of(b: Dictionary) -> int:
	var home: int = construction_stage_of(b)
	return home if home >= 0 else rising_stage_of(b)


## The stage model to draw for a home still being built, or "" (draw the real building).
func construction_model_for(b: Dictionary) -> String:
	var stage: int = construction_stage_of(b)
	if stage < 0 or OwnerModels.building_info(HOME_STAGES[stage]).is_empty():
		return ""
	_stage_drawn[int(b.get("id", -1))] = stage
	return HOME_STAGES[stage]


static func _plot_tiles(b: Dictionary) -> int:
	var sz: Vector2i = b.get("size", Vector2i.ZERO) as Vector2i
	return mini(sz.x, sz.y)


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


## Where the new buildings of one plot stand: one or two side by side, fitted inside the plot, front to the street, flat on the ground.
## Returns [{"id", "xf", "col"}].
func owner_parts_for(b: Dictionary, model_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ts: float = sim_world.terrain.tile_size
	var origin: Vector2i = b["origin"] as Vector2i
	var sz: Vector2i = b["size"] as Vector2i
	var yaw: float = _facing_yaw(b)
	var basis: Basis = Basis(Vector3.UP, yaw)
	var turned: bool = absf(basis.z.x) > 0.5
	var width_m: float = float(sz.y if turned else sz.x) * ts
	var depth_m: float = float(sz.x if turned else sz.y) * ts
	var centre: Vector3 = Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level), (float(origin.y) + float(sz.y) * 0.5) * ts)
	var kind: String = str(b.get("kind", ""))
	var density: int = int(b.get("density", 1))
	var bid: int = int(b.get("id", 0))
	var slots: int = OwnerBuildingTable.slots_for(width_m, density, kind) if int(b.get("zone_cat", 1)) != Zones.Category.INDUSTRIAL else 1
	var slot_w: float = width_m / float(slots)
	var gap: float = float(OwnerBuildingTable.fit_cfg().get("front_gap_m", 0.5))
	var previous_id: String = ""
	for k: int in range(slots):
		var id: String = model_id
		if k > 0 and not HOME_STAGES.has(model_id) and model_id != DAMAGED_HOME:
			# The same model is never put twice side by side: pick again (a few tries) when it would be.
			for attempt: int in range(5):
				id = OwnerBuildingTable.pick_loadable(int(b.get("zone_cat", 1)), density, int(b.get("tier", 1)), kind, false, bid, k + 1 + attempt * 17, float(b.get("height_m", -1.0)), _plot_tiles(b))
				if not id.is_empty() and id != previous_id:
					break
			if id.is_empty():
				id = model_id
		var pack: Dictionary = OwnerModels.building_info(id)
		if pack.is_empty():
			continue
		var base: Vector3 = pack["base_size"] as Vector3
		var f: Dictionary = OwnerBuildingTable.fit(slot_w, depth_m, base, float(b.get("height_m", base.y)))
		var s: float = float(f["scale"])
		var local: Vector3 = Vector3(-width_m * 0.5 + slot_w * (float(k) + 0.5), 0.0, depth_m * 0.5 - gap - base.z * s * 0.5)
		var xf: Transform3D = Transform3D(basis * Basis.from_scale(Vector3(s, float(f["height_scale"]) * rise_fraction(b), s)), centre + basis * local)
		out.append({"id": id, "bid": bid, "xf": xf, "col": owner_tint(bid * 13 + k)})
		previous_id = id
	return out


## A clear colour difference per building: one of seven warm and cool tones and its own lightness, so two buildings
## with the same model standing side by side never look alike. Numbers that follow each other land on different tones.
const TINTS: Array[Color] = [Color(1.0, 1.0, 1.0), Color(1.10, 0.98, 0.86), Color(0.88, 0.97, 1.09), Color(1.06, 1.06, 0.84), Color(1.05, 0.88, 0.88), Color(0.88, 1.06, 0.90), Color(0.96, 0.90, 1.08)]


static func owner_tint(seed_id: int) -> Color:
	var a: float = fposmod(float(seed_id) * 0.61803398875, 1.0)
	var b: float = fposmod(float(seed_id) * 0.75487766625 + 0.2, 1.0)
	var base: Color = TINTS[int(a * float(TINTS.size())) % TINTS.size()]
	var v: float = 0.84 + b * 0.28
	return Color(base.r * v, base.g * v, base.b * v, 1.0)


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
	return "%s|%d|%d|%d|%d|%d|%s|%s" % [p["style"], sz.x, sz.y, p["floors"], p["tier"], p["variant"],
		"ab" if bool(p["abandoned"]) else "ok", p["apartment"]]


func _on_building_added(building_id: int) -> void:
	if _initialized_live and sim_world != null and sim_world.buildings.size() <= DENSE_CITY_BUILDINGS:
		_construction_end_day[building_id] = sim_world.tick_count + CONSTRUCTION_DAYS
	_on_building_changed(building_id)


func _on_building_removed(building_id: int) -> void:
	_construction_end_day.erase(building_id)
	_stage_drawn.erase(building_id)
	if not _last_positions.has(building_id):
		mark_all_dirty()
		return
	var pos: Vector3 = _last_positions[building_id] as Vector3
	var size: Vector3 = _last_sizes.get(building_id, Vector3.ZERO) as Vector3
	if _site_kit != null and size.y > 0.0:
		_site_kit.demolish(pos - Vector3(0.0, 2.0, 0.0), Vector2(size.x, size.z), size.y)
	else:
		_spawn_dust_puff(pos)
	_last_sizes.erase(building_id)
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


## Where scaffolding stands now.
func construction_origins() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for bid: int in _construction_end_day:
		if sim_world.buildings.has(bid):
			out.append((sim_world.buildings[bid] as Dictionary)["origin"] as Vector2i)
	return out
## Existing turbines in a loaded city are already built. Only newly placed
## turbines show the same temporary scaffold used for zoned buildings.
func _turbines_now() -> Dictionary:
	var turbines: Dictionary = {}
	for uid: int in sim_world.utilities.utility_buildings:
		var u: Dictionary = sim_world.utilities.utility_buildings[uid]
		if str(u.get("def_id", "")) == "wind_turbine":
			turbines[uid] = u["origin"]
	return turbines


func _on_utility_construction_changed() -> void:
	var current: Dictionary = _turbines_now()
	if current == _known_turbines:
		return # roads, upgrades and monthly utility updates don't restart it
	for uid: int in _known_turbines:
		if not current.has(uid) or current[uid] != _known_turbines[uid]:
			_turbine_construction_end_day.erase(uid)
	for uid: int in current:
		if not _known_turbines.has(uid) or current[uid] != _known_turbines[uid]:
			_turbine_construction_end_day[uid] = sim_world.tick_count + CONSTRUCTION_DAYS
	_known_turbines = current
	_refresh_scaffolding()


## The cheat menu: every building still under scaffolding is finished at once.
func finish_construction() -> void:
	if _construction_end_day.is_empty() and _turbine_construction_end_day.is_empty():
		return
	_construction_end_day.clear()
	_turbine_construction_end_day.clear()
	if not _stage_drawn.is_empty():
		_stage_drawn.clear()
		mark_all_dirty() # homes show their finished house at once
	_refresh_scaffolding()


## Planted roofs appear and go with the Roof Gardens policy. Looked at every frame, so it shows while the game is paused too.
func refresh_green_roofs() -> void:
	var on: bool = sim_world != null and sim_world.policies.is_active("roof_gardens")
	if on != _green_roofs:
		_green_roofs = on
		RenderingServer.global_shader_parameter_set("city_green_roofs", 1.0 if on else 0.0)


func _on_tick_passed(tick_idx: int) -> void:
	var changed: bool = false
	for deadlines: Dictionary in [_construction_end_day, _turbine_construction_end_day]:
		for id: int in deadlines.keys():
			if tick_idx >= int(deadlines[id]):
				deadlines.erase(id)
				if is_same(deadlines, _construction_end_day) and _stage_drawn.has(id):
					_stage_drawn.erase(id)
					_on_building_changed(id) # the finished house replaces the last stage
				changed = true
	for bid: int in _stage_drawn.keys():
		if sim_world != null and sim_world.buildings.has(bid) and build_step_of(sim_world.buildings[bid] as Dictionary) != int(_stage_drawn[bid]):
			_on_building_changed(bid) # the next stage model, or the next step of a big building
	if changed:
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
		_last_sizes[building_id] = Vector3(float(sz.x) * ts, float(b.get("height_m", 6.0)), float(sz.y) * ts)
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
		_last_sizes[int(bid_v)] = Vector3(float(sz.x) * ts, float(b.get("height_m", 6.0)), float(sz.y) * ts)


func _rebuild_chunk(chunk: Vector2i, by_key: Dictionary, dense: bool) -> void:
	var owner_parts: Array = []
	if by_key.has("@owner"):
		for ob: Dictionary in (by_key["@owner"] as Array):
			owner_parts.append_array(owner_parts_for(ob, _owner_model_for(ob)))
		by_key.erase("@owner")
	if _owner_layer != null:
		_owner_layer.set_chunk_parts(chunk, owner_parts)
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
		var pack: Dictionary = _mesh_pack_for(params, ts)
		var full_mesh: Mesh = pack["full"] as Mesh
		var mid_mesh: Mesh = pack["mid"] as Mesh
		var far_mesh: Mesh = pack["far"] as Mesh
		var apartment: Dictionary = BlenderApartment.model_pair(params["apartment"])
		var near_mat: ShaderMaterial = mat
		var close_distance: float = lod_full_distance
		var source_bounds := AABB()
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
		var smmi: MultiMeshInstance3D = _get_or_create_mmi(existing_shadow, b_key, "BldShadow_%d_%d_%s" % [chunk.x, chunk.y, short_name], far_mesh, mat, 0.0, lod_full_distance, true)

		var mm_ref: MultiMesh = mmi.multimesh
		var mmm_ref: MultiMesh = mmmi.multimesh
		# From far away the variants and tiers of one style and height look the same, so they share a batch.
		var far_key: String = "%s|%d|%d|%d|%s" % [b_key.get_slice("|", 0), int(b_key.get_slice("|", 1)), int(b_key.get_slice("|", 2)), int(b_key.get_slice("|", 3)) / 3, b_key.get_slice("|", 6)]
		if not far.has(far_key):
			var xforms: Array[Transform3D] = []
			var owns: Array[Color] = []
			far[far_key] = {"mesh": far_mesh, "mat": mat, "xforms": xforms, "own": owns}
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
			if not apartment.is_empty():
				var local_size: Vector2i = Vector2i(sz.y, sz.x) if absf(basis.z.x) > 0.5 else sz
				var extent: Vector3 = source_bounds.position.abs().max(source_bounds.end.abs())
				var factor := Vector3(float(local_size.x) * ts / (2.0 * extent.x),
					far_mesh.get_aabb().size.y / source_bounds.size.y,
					float(local_size.y) * ts / (2.0 * extent.z))
				near_transform = xf.scaled_local(factor)
			mm_ref.set_instance_transform(i, near_transform)
			mmm_ref.set_instance_transform(i, near_transform)
			(far_entry["xforms"] as Array[Transform3D]).append(xf)
			smmi.multimesh.set_instance_transform(i, xf)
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
		var mmi: MultiMeshInstance3D = _get_or_create_mmi(existing, str(key), "BldFar_%d_%d_%d" % [block.x, block.y, nodes.size()], e["mesh"] as Mesh, e["mat"] as ShaderMaterial, mid_dist, lod_cull_distance)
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


func _get_or_create_mmi(dict: Dictionary, key: String, node_name: String, mesh: Mesh, mat: ShaderMaterial, r_begin: float, r_end: float, shadow_only: bool = false) -> MultiMeshInstance3D:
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


## How much of the building's height the scaffolding has at this point of the work (0..1).
static func scaffold_share(progress: float) -> float:
	return progress / 0.75 if progress < 0.75 else (1.0 - progress) / 0.25


func _refresh_scaffolding() -> void:
	if _scaffolding_mmi == null or sim_world == null:
		return
	var active: Array[Transform3D] = []
	var machines: Array = [[], [], [], []]
	var sites: Array[Dictionary] = []
	var ts: float = sim_world.terrain.tile_size
	var now: int = sim_world.tick_count
	for bid_v: Variant in _construction_end_day.keys():
		var bid: int = int(bid_v)
		if not sim_world.buildings.has(bid):
			continue
		var b: Dictionary = sim_world.buildings[bid] as Dictionary
		var origin: Vector2i = b["origin"] as Vector2i
		var sz: Vector2i = b["size"] as Vector2i
		var gy: float = maxf(sim_world.terrain.get_tile_height(origin.x, origin.y), sim_world.terrain.sea_level)
		var h: float = maxf(4.0, float(b.get("height_m", 6.0)))
		# Construction progress: 0.0 when started, 1.0 when finished
		var end_day: int = int(_construction_end_day[bid])
		var start_day: int = end_day - CONSTRUCTION_DAYS
		var progress: float = clampf(float(now - start_day) / float(CONSTRUCTION_DAYS), 0.0, 1.0)
		# Scaffolding rises to the full building height, then comes down again before the site is handed over.
		var scaffold_h: float = maxf(1.0, h * scaffold_share(progress))
		# With the construction kit the site has its own hoarding, scaffolding, cranes, vehicles and workers.
		if _site_kit != null and sites.size() < SiteKit.MAX_SITES and construction_stage_of(b) < 0:
			var lot: Vector2 = Vector2(float(sz.x), float(sz.y)) * ts
			sites.append({"centre": Vector3(float(origin.x) * ts + lot.x * 0.5, gy, float(origin.y) * ts + lot.y * 0.5), "lot": lot, "height": h, "progress": progress})
			continue
		if construction_stage_of(b) < 0 or OwnerModels.building_info(HOME_STAGES[0]).is_empty():
			var xf: Transform3D = Transform3D(Basis.from_scale(Vector3(float(sz.x) * ts * 0.86, scaffold_h, float(sz.y) * ts * 0.86)), Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, gy, (float(origin.y) + float(sz.y) * 0.5) * ts))
			active.append(xf)
		# One machine on the front (south) edge of the lot, turned a little differently for each site
		var kind: int = bid % SITE_MACHINES.size()
		var mpos: Vector3 = Vector3((float(origin.x) + float(sz.x) * 0.5) * ts, gy, (float(origin.y) + float(sz.y)) * ts + 1.5)
		(machines[kind] as Array).append(Transform3D(Basis(Vector3.UP, float(bid % 7) * 0.45), mpos))
	for uid: int in _turbine_construction_end_day:
		if not sim_world.utilities.utility_buildings.has(uid):
			continue
		var u: Dictionary = sim_world.utilities.utility_buildings[uid]
		var origin: Vector2i = u["origin"]
		var sz: Vector2i = u["size"]
		var centre: Vector2 = (Vector2(origin) + Vector2(sz) * 0.5) * ts
		var gy: float = UtilityView.footprint_ground(sim_world, origin, sz)
		var dimensions := Vector3(float(sz.x) * ts * 0.86, LandmarkBuilder.TURBINE_HUB_HEIGHT - 2.0, float(sz.y) * ts * 0.86)
		active.append(Transform3D(Basis.from_scale(dimensions), Vector3(centre.x, gy, centre.y)))
	_scaffolding_mmi.multimesh.instance_count = active.size()
	for i: int in range(active.size()):
		_scaffolding_mmi.multimesh.set_instance_transform(i, active[i])
	if _site_kit != null:
		_site_kit.set_sites(sites)
	_ensure_machines()
	for k: int in range(_machine_mmis.size()):
		var list: Array = machines[k]
		var mm: MultiMesh = _machine_mmis[k].multimesh
		mm.instance_count = list.size()
		for j: int in range(list.size()):
			mm.set_instance_transform(j, list[j] as Transform3D)


func _ensure_machines() -> void:
	if not _machine_mmis.is_empty() or not is_inside_tree():
		return
	for k: int in range(SITE_MACHINES.size()):
		var mesh: ArrayMesh = OwnerModels.vehicle_mesh(SITE_MACHINES[k], 0.0, 0.0)
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "ConstructionMachines%d" % k
		mmi.multimesh = mm
		mmi.visibility_range_end = 400.0
		add_child(mmi)
		_machine_mmis.append(mmi)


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
	if _owner_layer == null:
		_owner_layer = OwnerBuildingLayer.new()
		_owner_layer.name = "OwnerBuildings"
		add_child(_owner_layer)
	if _generator == null:
		_generator = BuildingGenerator.new()
	if _facade_material == null:
		_facade_material = ShaderNoise.make_material("res://game/shaders/building_facade.gdshader")
		_facade_material.set_shader_parameter("abandoned_mode", 0.0)
		_facade_material.set_shader_parameter("shingle_tex", load("res://assets/textures/wood_shingle_01/color.png"))
		_facade_material.set_shader_parameter("timber_tex", load("res://assets/textures/timber_board_01/color.png"))
		_facade_material.set_shader_parameter("planted_tex", load("res://assets/textures/planted_roof_01/color.png"))
	if _abandoned_material == null:
		_abandoned_material = _facade_material.duplicate() as ShaderMaterial
		_abandoned_material.set_shader_parameter("abandoned_mode", 1.0)
	if _site_kit == null and is_inside_tree() and SiteKit.available():
		_site_kit = SiteKit.new()
		_site_kit.name = "SiteKit"
		add_child(_site_kit)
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
