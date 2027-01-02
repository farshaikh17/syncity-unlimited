class_name SaveLoad
extends RefCounted
## City saves: compressed binary (v2 onwards) holding the full simulation state, including work spread over the days of a month, so a
## loaded city carries on exactly like the original (§13). JSON v1 saves still load.

const SAVE_VERSION: int = 3
const FILE_MAGIC: String = "SYNCITY2"
## A damaged size field must not request a multi-gigabyte allocation.
const MAX_SAVE_BYTES: int = 1024 * 1024 * 1024
## Caches that are rebuilt from scratch, and settings read from data files.
const RUNTIME_SKIP: Array[String] = ["aging", "defs", "cfg", "_active_clashes", "_last_conflict_error", "width", "height", "utility_buildings", "service_buildings", "tile_to_utility", "tile_to_service",
	"_visited_stamp", "_access_cache", "_planner", "_seen_roads", "_cost", "_acc_journeys", "_acc", "node_volumes", "_dist_arr", "_stamp_id", "_bfs_queue", "_reach", "_seen_bid_stamp", "_seen_lid_stamp", "response",
	"_cov_lots", "_cov_lot_d", "_cov_direct", "_cov_direct_d", "_cov_lut",
	"power_lines", "water_pipes", "power_layer", "water_layer", "_next_uid", "_next_sid", "tax_rates",
	"layer", "_area", "_roads", "_keys", "_here", "_gate", "_shop", "_factory", "_st_edge_to_jobs"]
const WORLD_GRIDS: Array[String] = ["coverage_police_layer", "coverage_fire_layer", "coverage_health_layer", "coverage_education_layer",
	"park_layer", "traffic_layer", "water_bonus_layer", "_poll_coarse", "_lv_coarse"]

static var _write_task: int = -1
## False when the last save could not be written. Read it after wait_for_write().
static var last_write_ok: bool = true


static func save_to_dict(world: SimWorld) -> Dictionary:
	world.finish_day()
	var layers: Dictionary = {
		"zone": world.zone_layer.to_bytes(),
		"land_value": world.land_value_layer.to_bytes(),
		"pollution_air": world.pollution_air_layer.to_bytes(),
		"sanctuary": world.sanctuary_layer.to_bytes(),
		"noise": world.noise_layer.to_bytes(),
		"crime": world.crime_layer.to_bytes(),
		"desirability_r": world.desirability_r_layer.to_bytes(),
		"desirability_c": world.desirability_c_layer.to_bytes(),
		"desirability_i": world.desirability_i_layer.to_bytes(),
		"terrain": world.terrain.to_bytes(),
		"roads": world.road_graph.tile_layer.to_bytes(),
		"lots_grid": world.lot_subdivider.to_bytes(),
		"buildings_grid": world.tile_to_building.to_byte_array(),
		"power_lines": world.utilities.power_lines.to_bytes(),
		"water_pipes": world.utilities.water_pipes.to_bytes(),
		"power": world.utilities.power_layer.to_bytes(),
		"water": world.utilities.water_layer.to_bytes(),
		"utilities_grid": world.utilities.tile_to_utility.to_byte_array(),
		"services_grid": world.services.tile_to_service.to_byte_array(),
		"waterfront": world.waterfront.layer.to_bytes() if world.waterfront != null and world.waterfront.layer != null else PackedByteArray(),
	}

	var taxes: Dictionary = {}
	for cat_v: Variant in world.demand_model.tax_rates.keys():
		taxes[str(cat_v)] = (world.demand_model.tax_rates[cat_v] as Array).duplicate()

	return {
		"version": SAVE_VERSION,
		"seed": world.seed_value,
		"city_name": world.city_name,
		"street_names": world.street_names.duplicate(),
		"width": world.width,
		"height": world.height,
		"tick": world.tick_count,
		"start_tick": world.start_tick,
		"month": world.month_count,
		"funds": world.funds,
		"rng_state": var_to_bytes(world.rng.state),
		"layers": layers,
		"lots": _copy_items(world.lot_subdivider.lots),
		"next_lot_id": world.lot_subdivider.get_next_id(),
		"buildings": _copy_items(world.buildings),
		# Saves without this were made before towers could decline (see tower_grace in growth.gd).
		"tower_rules": 1,
		"next_building_id": world.get_next_building_id(),
		"utility_buildings": _copy_items(world.utilities.utility_buildings),
		"next_utility_id": world.utilities.get_next_id(),
		"service_buildings": _copy_items(world.services.service_buildings),
		"next_service_id": world.services.get_next_id(),
		"taxes": taxes,
		"budget": {
			"last_tax_income": world.budget.last_tax_income,
			"last_road_upkeep": world.budget.last_road_upkeep,
			"last_utility_upkeep": world.budget.last_utility_upkeep,
			"last_service_upkeep": world.budget.last_service_upkeep,
			"last_freight_income": world.budget.last_freight_income,
			"last_net": world.budget.last_net,
			"months_in_bankruptcy": world.budget.months_in_bankruptcy,
			"bankruptcy_enabled": world.budget.bankruptcy_enabled,
			"bankruptcy_triggered": world.budget.bankruptcy_triggered,
		},
		"milestones": {
			"unlocked_milestones": world.milestones.unlocked_milestones.duplicate(),
			"enforce_unlocks": world.milestones.enforce_unlocks,
			"current_name": world.milestones.current_name,
		},
		"advisers": _dump_advisers(world.advisors),
		"research": {
			"current_branch": world.research.current_branch,
			"months_left": world.research.research_months_left,
			"researched": world.research.researched.duplicate(),
		},
		"runtime": _dump_runtime(world),
	}


static func load_from_dict(data: Dictionary) -> SimWorld:
	var p_seed: int = int(data.get("seed", 1))
	var w: int = int(data.get("width", 256))
	var h: int = int(data.get("height", 256))
	var world: SimWorld = SimWorld.new(p_seed, w, h)
	world.tick_count = int(data.get("tick", 0))
	world.start_tick = int(data.get("start_tick", 0))
	world.month_count = int(data.get("month", 0))
	world.funds = int(data.get("funds", 0))
	world.city_name = str(data.get("city_name", world.city_name))

	var rng_bytes: PackedByteArray = _bytes(data.get("rng_state", data.get("rng_state_b64")))
	if not rng_bytes.is_empty():
		world.rng.state = int(bytes_to_var(rng_bytes))

	var layers: Dictionary = data.get("layers", {}) as Dictionary
	world.zone_layer.from_bytes(_bytes(layers.get("zone")))
	world.land_value_layer.from_bytes(_bytes(layers.get("land_value")))
	world.pollution_air_layer.from_bytes(_bytes(layers.get("pollution_air")))
	world.sanctuary_layer.from_bytes(_bytes(layers.get("sanctuary")))
	world.noise_layer.from_bytes(_bytes(layers.get("noise")))
	world.crime_layer.from_bytes(_bytes(layers.get("crime")))
	world.desirability_r_layer.from_bytes(_bytes(layers.get("desirability_r")))
	world.desirability_c_layer.from_bytes(_bytes(layers.get("desirability_c")))
	world.desirability_i_layer.from_bytes(_bytes(layers.get("desirability_i")))

	var t_bytes: PackedByteArray = _bytes(layers.get("terrain"))
	if not t_bytes.is_empty():
		world.terrain.heights = t_bytes.to_float32_array()

	var r_bytes: PackedByteArray = _bytes(layers.get("roads"))
	if not r_bytes.is_empty():
		world.road_graph.load_from_bytes(r_bytes)
	var names: Variant = data.get("street_names", {})
	if names is Dictionary:
		for tile: Variant in names:
			if tile is Vector2i and world.road_graph.has_road(tile):
				world.street_names[tile] = str(names[tile]).left(48)

	var lot_bytes: PackedByteArray = _bytes(layers.get("lots_grid"))
	if not lot_bytes.is_empty():
		world.lot_subdivider.tile_to_lot = lot_bytes.to_int32_array()
	world.lot_subdivider.lots = _restore_items(data.get("lots", {}) as Dictionary)
	world.lot_subdivider.set_next_id(int(data.get("next_lot_id", 1)))
	world.lot_subdivider.update_yards(Rect2i(0, 0, world.width, world.height), world.zone_layer, world.road_graph, world.terrain)

	var b_bytes: PackedByteArray = _bytes(layers.get("buildings_grid"))
	if not b_bytes.is_empty():
		world.tile_to_building = b_bytes.to_int32_array()
	world.buildings = _restore_items(data.get("buildings", {}) as Dictionary)
	if not data.has("tower_rules"):
		for b_v: Variant in world.buildings.values():
			var old: Dictionary = b_v as Dictionary
			if int(old.get("density", 1)) >= 3:
				old["tower_grace"] = true
	world.set_next_building_id(int(data.get("next_building_id", 1)))

	world.utilities.power_lines.from_bytes(_bytes(layers.get("power_lines")))
	world.utilities.water_pipes.from_bytes(_bytes(layers.get("water_pipes")))
	world.utilities.power_layer.from_bytes(_bytes(layers.get("power")))
	world.utilities.water_layer.from_bytes(_bytes(layers.get("water")))
	var u_bytes: PackedByteArray = _bytes(layers.get("utilities_grid"))
	if not u_bytes.is_empty():
		world.utilities.tile_to_utility = u_bytes.to_int32_array()
	world.utilities.utility_buildings = _restore_items(data.get("utility_buildings", {}) as Dictionary)
	world.utilities.set_next_id(int(data.get("next_utility_id", 1)))

	var s_bytes: PackedByteArray = _bytes(layers.get("services_grid"))
	if not s_bytes.is_empty():
		world.services.tile_to_service = s_bytes.to_int32_array()
	world.services.service_buildings = _restore_items(data.get("service_buildings", {}) as Dictionary)
	world.services.set_next_id(int(data.get("next_service_id", 1)))

	if layers.has("waterfront") and world.waterfront != null and world.waterfront.layer != null:
		var wf_bytes: PackedByteArray = _bytes(layers.get("waterfront"))
		if not wf_bytes.is_empty():
			world.waterfront.layer.from_bytes(wf_bytes)

	var taxes: Dictionary = data.get("taxes", {}) as Dictionary
	for cat_str: Variant in taxes.keys():
		var cat: int = int(str(cat_str))
		var arr: Array = taxes[cat_str] as Array
		for i: int in range(mini(3, arr.size())):
			world.demand_model.set_tax_rate(cat, i + 1, float(arr[i]))
	world.demand_model.recompute(world.buildings, world.tuning)

	var b_data: Dictionary = data.get("budget", {}) as Dictionary
	world.budget.last_tax_income = int(b_data.get("last_tax_income", 0))
	world.budget.last_road_upkeep = int(b_data.get("last_road_upkeep", 0))
	world.budget.last_utility_upkeep = int(b_data.get("last_utility_upkeep", 0))
	world.budget.last_service_upkeep = int(b_data.get("last_service_upkeep", 0))
	world.budget.last_freight_income = int(b_data.get("last_freight_income", 0))
	world.budget.last_net = int(b_data.get("last_net", 0))
	world.budget.months_in_bankruptcy = int(b_data.get("months_in_bankruptcy", 0))
	world.budget.bankruptcy_enabled = bool(b_data.get("bankruptcy_enabled", true))
	world.budget.bankruptcy_triggered = bool(b_data.get("bankruptcy_triggered", false))

	var m_data: Dictionary = data.get("milestones", {}) as Dictionary
	# Nothing is locked any more, so an old save that still says "enforce" opens everything too.
	world.milestones.enforce_unlocks = false
	world.milestones.unlocked_milestones.clear()
	world.milestones.unlocked_keys.clear()
	for mid_v: Variant in (m_data.get("unlocked_milestones", []) as Array):
		var mid: String = str(mid_v)
		world.milestones.unlocked_milestones.append(mid)
		for m: Dictionary in world.milestones.milestones:
			if str(m.get("id", "")) == mid:
				for k_v: Variant in (m.get("unlocks", []) as Array):
					world.milestones.unlocked_keys[str(k_v)] = true
	world.milestones.current_name = str(m_data.get("current_name", "Hamlet"))
	_restore_advisers(world, data.get("advisers", {}) as Dictionary)
	var r_data: Dictionary = data.get("research", {}) as Dictionary
	world.research.current_branch = str(r_data.get("current_branch", ""))
	world.research.research_months_left = int(r_data.get("months_left", 0))
	world.research.researched.clear()
	for r_v: Variant in (r_data.get("researched", {}) as Dictionary).keys():
		world.research.researched[str(r_v)] = true
	if data.has("runtime"):
		_restore_runtime(world, data["runtime"] as Dictionary)
	var runtime: Dictionary = data.get("runtime", {}) as Dictionary
	world.aging.restore_homes(world.buildings, runtime.get("ages", {}), world.building_registry)
	if int(data.get("version", 1)) < SAVE_VERSION or not runtime.has("ages"):
		world.demand_model.recompute(world.buildings, world.tuning)
		world.traffic.dirty = true
	world.wide.districts.update_areas(world)
	world.apply_land_rules()
	if world.terrain.max_build_rise < INF:
		world.lot_subdivider.update_yards(Rect2i(0, 0, world.width, world.height), world.zone_layer, world.road_graph, world.terrain)
	WalkPaths.refresh_front(world)
	world.transit.mark_stops(world)
	return world


static func save_to_file(world: SimWorld, path: String, city_name: String = "", thumbnail: PackedByteArray = PackedByteArray()) -> bool:
	wait_for_write()
	return _write_file(make_header(world, city_name, thumbnail), save_to_dict(world), path)


## Takes the snapshot now but compresses and writes it on a worker thread, so autosaves don't freeze the picture.
static func save_in_background(world: SimWorld, path: String, city_name: String = "", thumbnail: PackedByteArray = PackedByteArray()) -> void:
	wait_for_write()
	_write_task = WorkerThreadPool.add_task(_write_file.bind(make_header(world, city_name, thumbnail), save_to_dict(world), path))


## Keep the most recent three automatic saves, without rotating the player's
## named file or checkpoints. Compression and file copies stay off the UI thread.
static func save_rotating_auto(world: SimWorld, path: String, thumbnail: PackedByteArray = PackedByteArray(), background: bool = true) -> bool:
	wait_for_write()
	var header: Dictionary = make_header(world, "", thumbnail)
	var data: Dictionary = save_to_dict(world)
	if background:
		_write_task = WorkerThreadPool.add_task(_write_rotating_auto.bind(header, data, path))
		return true
	return _write_rotating_auto(header, data, path)


static func _write_rotating_auto(header: Dictionary, data: Dictionary, path: String) -> bool:
	var archive: Dictionary = SaveFiles.archive_auto(path)
	if not bool(archive["ok"]):
		last_write_ok = false
		return false
	if not _write_file(header, data, path):
		var backup: String = str(archive["path"])
		if not backup.is_empty():
			DirAccess.remove_absolute(backup)
		return false
	SaveFiles.trim_auto_history(path)
	return true


static func wait_for_write() -> void:
	if _write_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_write_task)
		_write_task = -1


static func make_header(world: SimWorld, city_name: String = "", thumbnail: PackedByteArray = PackedByteArray()) -> Dictionary:
	var header: Dictionary = {
		"name": city_name if not city_name.is_empty() else world.city_name,
		"population": world.demand_model.pop_total,
		"funds": world.funds,
		"month": world.month_count,
		"saved_at": Time.get_unix_time_from_system(),
	}
	if not thumbnail.is_empty():
		header["thumbnail"] = thumbnail
	return header


## Name, population, funds, date of a save without loading the city. Empty when the file is not a v2 save.
static func read_header(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 16 or file.get_buffer(FILE_MAGIC.length()).get_string_from_ascii() != FILE_MAGIC:
		return {}
	var header: Variant = file.get_var()
	return header as Dictionary if header is Dictionary else {}


## Written next to the target first and then swapped in, so a crash mid-save can't destroy the previous save.
static func _write_file(header: Dictionary, data: Dictionary, path: String) -> bool:
	last_write_ok = _write_and_swap(header, data, path)
	return last_write_ok


static func _write_and_swap(header: Dictionary, data: Dictionary, path: String) -> bool:
	var temp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	var raw: PackedByteArray = var_to_bytes(data)
	file.store_buffer(FILE_MAGIC.to_ascii_buffer())
	file.store_var(header)
	file.store_64(raw.size())
	var ok: bool = file.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))
	file.close()
	if not ok:
		DirAccess.remove_absolute(temp_path)
		return false
	return DirAccess.rename_absolute(temp_path, path) == OK


static func load_from_file(path: String) -> SimWorld:
	var data: Dictionary = read_city_data(path)
	if data.is_empty() or not _has_valid_map(data):
		return null
	return load_from_dict(data)


## A damaged on-disk snapshot must not allocate a city or pass undersized
## tile arrays to the simulation. Older saves can omit the layers entirely.
static func _has_valid_map(data: Dictionary) -> bool:
	var w: Variant = data.get("width", 256)
	var h: Variant = data.get("height", 256)
	for size: Variant in [w, h]:
		if not (size is int or size is float):
			return false
		if float(size) < 1.0 or float(size) > MapGrowth.MAX_TILES_NATURAL or float(size) != floorf(float(size)):
			return false
	var layers: Variant = data.get("layers", {})
	if not layers is Dictionary:
		return false
	var tile_bytes: int = int(w) * int(h) * 4
	var vertex_bytes: int = (int(w) + 1) * (int(h) + 1) * 4
	for key: String in ["terrain", "lots_grid", "buildings_grid", "utilities_grid", "services_grid"]:
		var layer: Variant = layers.get(key)
		if layer == null:
			continue
		if not (layer is String or layer is PackedByteArray):
			return false
		var unpacked: PackedByteArray = _bytes(layer)
		var expected: int = vertex_bytes if key == "terrain" else tile_bytes
		if not unpacked.is_empty() and unpacked.size() != expected:
			return false
	return true


## Read the stored snapshot without creating a simulation. Also supports JSON v1.
static func read_city_data(path: String) -> Dictionary:
	wait_for_write()
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = null
	if file.get_length() > 16 and file.get_buffer(FILE_MAGIC.length()).get_string_from_ascii() == FILE_MAGIC:
		var _header: Variant = file.get_var()
		var raw_size: int = file.get_64()
		if raw_size <= 0 or raw_size > MAX_SAVE_BYTES or file.get_position() >= file.get_length():
			return {}
		var raw: PackedByteArray = file.get_buffer(file.get_length() - file.get_position()).decompress(raw_size, FileAccess.COMPRESSION_ZSTD)
		if raw.size() != raw_size:
			return {}
		parsed = bytes_to_var(raw)
	else:
		file.seek(0)
		parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


static func _bytes(value: Variant) -> PackedByteArray:
	if value is PackedByteArray:
		return value as PackedByteArray
	return Marshalls.base64_to_raw(str(value)) if value is String else PackedByteArray()


static func _dump_runtime(world: SimWorld) -> Dictionary:
	var grids: Dictionary = {}
	for grid_name: String in WORLD_GRIDS:
		grids[grid_name] = _pack_value(world.get(grid_name))
	return {
		"grids": grids,
		"park_tiles": world.park_tiles.duplicate(),
		"traffic": _dump_object(world.traffic),
		"services": _dump_object(world.services),
		"utilities": _dump_object(world.utilities),
		"demand": _dump_object(world.demand_model),
		"budget": _dump_object(world.budget),
		"policies": _dump_object(world.policies),
		"neighbours": _dump_object(world.neighbours),
		"deposits": world.deposits.to_dict(),
		"farm_storage": world.farm_storage.duplicate(true),
		"civics": _dump_object(world.civics),
		"housing": _dump_object(world.housing),
		"slums": _dump_object(world.slums),
		"lending": _dump_object(world.lending),
		"goals": _dump_object(world.goals),
		"missions": _dump_object(world.missions),
		"events": _dump_object(world.events),
		"specialisations": _dump_object(world.specialisations),
		"fires": _dump_object(world.fires),
		"road_wear": _dump_object(world.road_wear),
		"history": _dump_object(world.history),
		"road_extras": _dump_object(world.road_graph.extras),
		"transit": _dump_object(world.transit),
		"cheats": _dump_object(world.cheats),
		"options": _dump_object(world.options),
		"wide": world.wide.to_dict(),
		"heritage": world.heritage.to_dict(),
		"waterfront": _dump_object(world.waterfront) if world.waterfront != null else {},
		"goods": _dump_object(world.goods) if world.goods != null else {},
		"parking": _dump_object(world.parking) if world.parking != null else {},
		"ages": world.aging.ages.duplicate(true),
		"age_deaths_last": world.aging.deaths_last,
		"hospital_growth": world.hospital_growth.to_dict(),
	}


static func _restore_runtime(world: SimWorld, runtime: Dictionary) -> void:
	var grids: Dictionary = runtime.get("grids", {}) as Dictionary
	for grid_name: String in WORLD_GRIDS:
		if grids.has(grid_name):
			world.set(grid_name, _unpack_value(grids[grid_name]))
	world.park_tiles.assign(runtime.get("park_tiles", []) as Array)
	_restore_object(world.traffic, runtime.get("traffic", {}) as Dictionary)
	world.traffic.after_load()
	world.road_graph.node_volumes = world.traffic._st_node_volumes if world.traffic.is_stepping() else {}
	_restore_object(world.services, runtime.get("services", {}) as Dictionary)
	_restore_object(world.utilities, runtime.get("utilities", {}) as Dictionary)
	_restore_object(world.demand_model, runtime.get("demand", {}) as Dictionary)
	_restore_object(world.budget, runtime.get("budget", {}) as Dictionary)
	_restore_object(world.policies, runtime.get("policies", {}) as Dictionary)
	world.policies.after_load()
	_restore_object(world.neighbours, runtime.get("neighbours", {}) as Dictionary)
	world.deposits.from_dict(runtime.get("deposits", {}) as Dictionary)
	world.farm_storage = LivingFarms.restore_storage_state(runtime.get("farm_storage"))
	_restore_object(world.civics, runtime.get("civics", {}) as Dictionary)
	_restore_object(world.housing, runtime.get("housing", {}) as Dictionary)
	_restore_object(world.slums, runtime.get("slums", {}) as Dictionary)
	_restore_object(world.lending, runtime.get("lending", {}) as Dictionary)
	_restore_object(world.goals, runtime.get("goals", {}) as Dictionary)
	_restore_object(world.missions, runtime.get("missions", {}) as Dictionary)
	_restore_object(world.events, runtime.get("events", {}) as Dictionary)
	_restore_object(world.specialisations, runtime.get("specialisations", {}) as Dictionary)
	_restore_object(world.fires, runtime.get("fires", {}) as Dictionary)
	_restore_object(world.history, runtime.get("history", {}) as Dictionary)
	_restore_object(world.road_wear, runtime.get("road_wear", {}) as Dictionary)
	_restore_object(world.transit, runtime.get("transit", {}) as Dictionary)
	_restore_object(world.cheats, runtime.get("cheats", {}) as Dictionary)
	world.cheats.used = world.cheats.has_used()
	_restore_object(world.options, runtime.get("options", {}) as Dictionary)
	# Levels and unlocking are gone: older saves that waited for people, or hid tools, now open everything.
	world.options.beginner = false
	if world.options.future == "later":
		world.options.future = "now"
	if world.waterfront != null:
		_restore_object(world.waterfront, runtime.get("waterfront", {}) as Dictionary)
		if world.waterfront.layer != null and not runtime.has("waterfront"):
			world.waterfront.upkeep_per_month = 0
			for y in range(world.height):
				for x in range(world.width):
					var k: int = int(world.waterfront.layer.get_value(x, y))
					if k != WaterfrontSystem.NONE and WaterfrontSystem.UPKEEP.has(k):
						world.waterfront.upkeep_per_month += int(WaterfrontSystem.UPKEEP[k])
	if world.goods != null:
		_restore_object(world.goods, runtime.get("goods", {}) as Dictionary)
	if world.parking != null:
		_restore_object(world.parking, runtime.get("parking", {}) as Dictionary)
	_restore_object(world.road_graph.extras, runtime.get("road_extras", {}) as Dictionary)
	world.aging.deaths_last = int(runtime.get("age_deaths_last", 0))
	if not world.road_graph.extras.is_empty():
		world.road_graph.rebuild_graph()
	world.traffic.recount_junctions(world.road_graph)
	world.heritage = HeritageRules.from_dict(runtime.get("heritage", {}) as Dictionary)
	if runtime.has("wide"):
		world.wide.from_dict(runtime["wide"] as Dictionary)
	world.policies.refresh_totals()
	world.road_graph.set_lights_mult(world.policies.factor("junction_capacity"))
	if not (runtime.get("neighbours", {}) as Dictionary).has("roads_out"):
		world.neighbours.refresh_connections(world)
	if runtime.has("hospital_growth"):
		world.hospital_growth = HospitalGrowthSystem.from_dict(runtime["hospital_growth"] as Dictionary, world)
	else:
		world.hospital_growth.restore_from_services(world.services, world)
	# Old saves don't have hot_ground data: compute it from terrain without changing terrain.
	world.compute_hot_ground()


## Every script variable of a system except caches; new variables are saved without having to be listed here.
static func _dump_object(source: RefCounted) -> Dictionary:
	var out: Dictionary = {}
	for prop: Dictionary in source.get_property_list():
		var prop_name: String = str(prop["name"])
		if (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or RUNTIME_SKIP.has(prop_name):
			continue
		out[prop_name] = _pack_value(source.get(prop_name))
	return out


static func _restore_object(target: RefCounted, values: Dictionary) -> void:
	for name_v: Variant in values.keys():
		var prop_name: String = str(name_v)
		if prop_name == "aging": # Older draft saves could include a null DemandModel reference.
			continue
		var current: Variant = target.get(prop_name)
		var value: Variant = _unpack_value(values[name_v])
		if current is Array:
			(current as Array).assign(value as Array)
		else:
			target.set(prop_name, value)


static func _pack_value(value: Variant) -> Variant:
	if value is GridLayer:
		var grid: GridLayer = value as GridLayer
		return {"__grid": [grid.width, grid.height, int(grid.data_type)], "bytes": grid.to_bytes()}
	if value is Array:
		return (value as Array).duplicate(true)
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return null if value is Object else value


static func _unpack_value(value: Variant) -> Variant:
	if value is Dictionary and (value as Dictionary).has("__grid"):
		var info: Array = (value as Dictionary)["__grid"] as Array
		var grid: GridLayer = GridLayer.new(int(info[0]), int(info[1]), int(info[2]) as GridLayer.DataType)
		grid.from_bytes((value as Dictionary)["bytes"] as PackedByteArray)
		return grid
	return value


static func _copy_items(src: Dictionary) -> Dictionary:
	return src.duplicate(true)

## Adviser state is plain data (no rendering), so it serializes as dictionaries and
## survives saving and loading. An old save has no "advisers" key, so advisers start
## fresh with no problems: no nagging storm.
static func _dump_advisers(a: Advisors) -> Dictionary:
	var states: Array = []
	for s: AdvisorState in a.states:
		var problems: Array = []
		for p: Problem in s.problems:
			problems.append({
				"id": p.id,
				"text": p.text,
				"severity": int(p.severity),
				"months": int(p.months),
				"tile": p.tile,
				"tool": p.tool,
			})
		states.append({
			"advisor": int(s.advisor),
			"loyalty": float(s.loyalty),
			"dismissed": bool(s.dismissed),
			"proposals_enabled": bool(s.proposals_enabled),
			"last_proposal_month": int(s.last_proposal_month),
			"proposal": s.proposal.duplicate(true),
			"problems": problems,
		})
	return {"states": states, "tip_seen": a.tip_seen.duplicate(), "tips_silenced": a.tips_silenced}

static func _restore_advisers(world: SimWorld, data: Dictionary) -> void:
	world.advisors.tip_seen = (data.get("tip_seen", {}) as Dictionary).duplicate()
	world.advisors.tips_silenced = bool(data.get("tips_silenced", false))
	var states: Array = data.get("states", []) as Array
	for st_v: Variant in states:
		var st: Dictionary = st_v as Dictionary
		var sid: int = int(st.get("advisor", 0))
		var s: AdvisorState = world.advisors.advisor_state(sid)
		if s == null:
			continue
		s.loyalty = float(st.get("loyalty", 70.0))
		s.dismissed = bool(st.get("dismissed", false))
		s.proposals_enabled = bool(st.get("proposals_enabled", true))
		s.last_proposal_month = int(st.get("last_proposal_month", 0))
		s.proposal = st.get("proposal", {}) as Dictionary
		s.problems.clear()
		for pr_v: Variant in (st.get("problems", []) as Array):
			var pr: Dictionary = pr_v as Dictionary
			var np: Problem = Problem.new()
			np.id = str(pr.get("id", ""))
			np.text = str(pr.get("text", ""))
			np.severity = int(pr.get("severity", 0))
			np.months = int(pr.get("months", 0))
			np.tile = pr.get("tile", Advisors.NO_PLACE) as Vector2i
			np.tool = str(pr.get("tool", ""))
			s.problems.append(np)


## Ids come back in ascending order, the order they were created in, because some results depend on it.
static func _restore_items(src: Dictionary) -> Dictionary:
	var keys_by_id: Dictionary = {}
	for k_v: Variant in src.keys():
		keys_by_id[int(str(k_v))] = k_v
	var ids: Array = keys_by_id.keys()
	ids.sort()
	var out: Dictionary = {}
	for id_v: Variant in ids:
		var item: Dictionary = (src[keys_by_id[id_v]] as Dictionary).duplicate(true)
		for fk_v: Variant in item.keys():
			var val: Variant = item[fk_v]
			if typeof(val) == TYPE_DICTIONARY and (val as Dictionary).has("__v2i"):
				var arr: Array = (val as Dictionary)["__v2i"] as Array
				item[fk_v] = Vector2i(int(arr[0]), int(arr[1]))
			elif typeof(val) == TYPE_FLOAT and String(fk_v) in ["id", "lot_id", "zone_type", "building_id", "zone_cat", "density", "tier", "residents", "resident_capacity", "jobs", "power_use", "water_use", "fail_months", "unemployed_months", "fed_up_months", "built_month", "recovery_months", "capacity", "upkeep", "radius_tiles"]:
				item[fk_v] = int(val)
		out[int(id_v)] = item
	return out
