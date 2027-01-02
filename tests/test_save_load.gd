class_name TestSaveLoad
extends RefCounted
## Unit tests for SaveLoad round-trip verifying exact state_hash() preservation across save -> load -> tick (§13).


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 6), Vector2i(26, 6), "road")
	world.command_bus.place_service(Vector2i(2, 9), "coal_plant")
	world.command_bus.place_service(Vector2i(4, 9), "water_tower")
	world.command_bus.place_service(Vector2i(6, 9), "police_station")
	world.command_bus.zone_area(Rect2i(2, 7, 20, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(2, 4, 20, 2), Zones.Type.INDUSTRIAL_LOW)
	world.command_bus.place_service(Vector2i(10, 6), "power_line")
	world.command_bus.set_tax_rate(Zones.Category.RESIDENTIAL, 1, 11.0)
	world.tick(90)

	var hash_before: String = world.state_hash()
	var path: String = "user://test_city_save.json"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveLoad saves city to a file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveLoad loads city from a file")
	if loaded != null:
		assert_fn.call(loaded.state_hash() == hash_before, "Loaded city preserves exact state_hash()")
		world.tick(30)
		loaded.tick(30)
		assert_fn.call(loaded.state_hash() == world.state_hash(), "Loaded city remains deterministic and matches after further ticks")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_test_remember_played_temp_cleanup(assert_fn, world)

	_test_every_day_of_the_month(assert_fn)
	_test_headers_and_old_saves(assert_fn)
	_test_old_half_done_traffic(assert_fn)
	_test_autosave(assert_fn)
	_test_checkpoints(assert_fn)
	_test_old_v1_save(assert_fn)
	_test_waterfront_and_new_features_roundtrip(assert_fn)


## Saving part-way through a month must not change what happens next (the monthly work is spread over many days).
static func _test_every_day_of_the_month(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(40, 10), "road")
	world.command_bus.place_road(Vector2i(20, 4), Vector2i(20, 30), "street")
	world.command_bus.place_service(Vector2i(4, 12), "coal_plant")
	world.command_bus.place_service(Vector2i(6, 12), "water_tower")
	world.command_bus.zone_area(Rect2i(8, 11, 12, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(21, 11, 12, 2), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.zone_area(Rect2i(8, 8, 12, 2), Zones.Type.INDUSTRIAL_LOW)
	world.command_bus.place_service(Vector2i(34, 11), "police_station")
	world.command_bus.place_service(Vector2i(36, 11), "park")
	world.tick(60)
	# The live city is the real reference: save it each day, then compare all saves with it after they catch up.
	var saves: Array[Dictionary] = []
	for _day: int in range(30):
		saves.append(SaveLoad.save_to_dict(world))
		world.tick(1)
	world.tick(45)
	var wrong: Array[int] = []
	for day: int in range(saves.size()):
		var loaded: SimWorld = SaveLoad.load_from_dict(saves[day])
		loaded.tick(75 - day)
		if loaded.state_hash() != world.state_hash():
			wrong.append(day)
	assert_fn.call(wrong.is_empty(), "A city saved on any day of the month plays on exactly like the original (differs on days: %s)" % str(wrong))


static func _test_headers_and_old_saves(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 24, 24)
	world.city_name = "Harbour Test"
	world.tick(40)
	var path: String = "user://test_header_save.city"
	SaveLoad.save_in_background(world, path)
	SaveLoad.wait_for_write()
	var header: Dictionary = SaveLoad.read_header(path)
	assert_fn.call(str(header.get("name", "")) == "Harbour Test" and int(header.get("funds", 0)) == world.funds, "A save shows its city name and funds without loading it")
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null and loaded.city_name == "Harbour Test" and loaded.state_hash() == world.state_hash(), "A city saved in the background loads back unchanged")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var broken: String = "user://test_broken_save.city"
	var file: FileAccess = FileAccess.open(broken, FileAccess.WRITE)
	file.store_string("this is not a city")
	file.close()
	assert_fn.call(SaveLoad.load_from_file(broken) == null and SaveLoad.read_header(broken).is_empty(), "A damaged save is refused instead of crashing")
	file = FileAccess.open(broken, FileAccess.WRITE)
	file.store_string(JSON.stringify({"width": 32, "height": 32, "layers": {"terrain": Marshalls.raw_to_base64(PackedFloat32Array([12.0]).to_byte_array())}}))
	file.close()
	assert_fn.call(SaveLoad.load_from_file(broken) == null, "A truncated map layer is refused instead of entering the simulation")
	file = FileAccess.open(broken, FileAccess.WRITE)
	file.store_string(JSON.stringify({"width": MapGrowth.MAX_TILES_NATURAL + 1, "height": 32}))
	file.close()
	assert_fn.call(SaveLoad.load_from_file(broken) == null, "An unsupported map size is refused before allocation")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(broken))


## Older versions saved a half-finished month of traffic without the shares each street sets off in.
static func _test_old_half_done_traffic(assert_fn: Callable) -> void:
	var world: SimWorld = TestTraffic._two_roads(400, true)
	world.traffic.dirty = true
	for d: int in range(30):
		world.tick(1)
		if world.traffic.is_stepping():
			break
	assert_fn.call(world.traffic.is_stepping(), "The city is saved in the middle of its traffic")
	var data: Dictionary = SaveLoad.save_to_dict(world)
	((data["runtime"] as Dictionary)["traffic"] as Dictionary).erase("_slice_shares")
	var loaded: SimWorld = SaveLoad.load_from_dict(data)
	loaded.tick(30)
	assert_fn.call(TestTraffic._journey(loaded) < INF and not loaded.traffic.edge_volumes.is_empty(), "A month after loading it, people have a journey to work again")
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(loaded))
	var same: bool = not loaded.traffic.node_volumes.is_empty()
	for node_v: Variant in loaded.traffic.node_volumes:
		same = same and absf(float(again.traffic.node_volumes.get(node_v, 0.0)) - float(loaded.traffic.node_volumes[node_v])) < 0.01
	assert_fn.call(same, "The worst junctions are known straight after loading")


## Autosave: writing to the .auto.city path must load back unchanged.
static func _test_autosave(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 24, 24)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(20, 10), "road")
	world.command_bus.place_service(Vector2i(6, 12), "coal_plant")
	world.command_bus.place_service(Vector2i(8, 12), "water_tower")
	world.tick(60)

	var hash_before: String = world.state_hash()
	var auto_path: String = SaveFiles.auto_path("Autosave Test City")
	assert_fn.call(SaveLoad.save_to_file(world, auto_path), "SaveLoad writes an autosave file")

	var loaded: SimWorld = SaveLoad.load_from_file(auto_path)
	assert_fn.call(loaded != null, "SaveLoad loads an autosave file")
	if loaded != null:
		assert_fn.call(loaded.state_hash() == hash_before, "Loaded autosave preserves exact state_hash()")
		loaded.tick(30)
		world.tick(30)
		assert_fn.call(loaded.state_hash() == world.state_hash(), "Autosave remains deterministic after ticks")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(auto_path))


## Checkpoints: named checkpoints are listed, trimmed, and loaded back unchanged.
static func _test_checkpoints(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 24, 24)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 8), Vector2i(22, 8), "road")
	world.command_bus.place_service(Vector2i(4, 10), "coal_plant")
	world.tick(50)

	var hash_before: String = world.state_hash()
	var city_name: String = "Checkpoint Test City"

	var path_a: String = SaveFiles.new_checkpoint_path(city_name, false)
	assert_fn.call(SaveLoad.save_to_file(world, path_a), "Save writes a named checkpoint")
	world.tick(10)
	var hash_after_tick: String = world.state_hash()
	var path_b: String = SaveFiles.new_checkpoint_path(city_name, false)
	assert_fn.call(SaveLoad.save_to_file(world, path_b), "Save writes a second named checkpoint")

	var listed: Array[Dictionary] = SaveFiles.checkpoints(city_name)
	assert_fn.call(listed.size() >= 2, "Checkpoints lists at least two entries (%d)" % listed.size())

	var loaded_a: SimWorld = SaveLoad.load_from_file(path_a)
	assert_fn.call(loaded_a != null, "Checkpoint A loads")
	if loaded_a != null:
		assert_fn.call(loaded_a.state_hash() == hash_before, "Checkpoint A preserves the earlier state_hash()")

	var loaded_b: SimWorld = SaveLoad.load_from_file(path_b)
	assert_fn.call(loaded_b != null, "Checkpoint B loads")
	if loaded_b != null:
		assert_fn.call(loaded_b.state_hash() == hash_after_tick, "Checkpoint B preserves the later state_hash()")

	SaveFiles.trim_history(city_name)
	var still_listed: Array[Dictionary] = SaveFiles.checkpoints(city_name)
	assert_fn.call(still_listed.size() >= 2, "trim_history keeps existing checkpoints (%d remain)" % still_listed.size())

	for entry: Dictionary in SaveFiles.checkpoints(city_name):
		DirAccess.remove_absolute(str(entry["path"]))


## Old v1 JSON saves still load cleanly.
static func _test_old_v1_save(assert_fn: Callable) -> void:
	var old_json: String = """{
		\"version\": 1,
		\"seed\": 3,
		\"city_name\": \"Old Town\",
		\"width\": 16,
		\"height\": 16,
		\"tick\": 100,
		\"start_tick\": 0,
		\"month\": 2,
		\"funds\": 50000,
		\"rng_state\": \"\",
		\"layers\": {},
		\"lots\": {},
		\"next_lot_id\": 1,
		\"buildings\": {},
		\"next_building_id\": 1,
		\"utility_buildings\": {},
		\"next_utility_id\": 1,
		\"service_buildings\": {},
		\"next_service_id\": 1,
		\"taxes\": {},
		\"budget\": {
			\"last_tax_income\": 0,
			\"last_road_upkeep\": 0,
			\"last_utility_upkeep\": 0,
			\"last_service_upkeep\": 0,
			\"last_net\": 0,
			\"months_in_bankruptcy\": 0,
			\"bankruptcy_enabled\": true,
			\"bankruptcy_triggered\": false
		},
		\"milestones\": {
			\"unlocked_milestones\": [],
			\"enforce_unlocks\": true,
			\"current_name\": \"Hamlet\"
		},
		\"research\": {
			\"current_branch\": \"\",
			\"months_left\": 0,
			\"researched\": {}
		},
		\"runtime\": {
			\"grids\": {},
			\"park_tiles\": [],
			\"traffic\": {},
			\"services\": {},
			\"utilities\": {},
			\"demand\": {},
			\"budget\": {},
			\"policies\": {},
			\"neighbours\": {},
			\"deposits\": {},
			\"civics\": {},
			\"housing\": {},
			\"slums\": {},
			\"lending\": {},
			\"goals\": {},
			\"missions\": {},
			\"events\": {},
			\"specialisations\": {},
			\"fires\": {},
			\"road_wear\": {},
			\"history\": {},
			\"road_extras\": {},
			\"transit\": {},
			\"cheats\": {},
			\"options\": {},
			\"wide\": {}
		}
	}"""

	var path: String = "user://test_old_v1_save.city"
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(old_json)
	file.close()

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Old v1 JSON save loads")
	if loaded != null:
		assert_fn.call(loaded.city_name == "Old Town", "Old save preserves city name")
		assert_fn.call(loaded.funds == 50000, "Old save preserves funds")
		assert_fn.call(loaded.month_count == 2, "Old save preserves month count")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Waterfront, nature sanctuaries, goods deliveries, and parking demand all survive saving and loading.
static func _test_waterfront_and_new_features_roundtrip(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(12, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	# Make columns 0 and 1 water so column 2 is shore land.
	for cy in range(33):
		world.terrain.heights[cy * 33 + 0] = -1.0
		world.terrain.heights[cy * 33 + 1] = -1.0
		world.terrain.heights[cy * 33 + 2] = -1.0

	var shore_beach: Vector2i = Vector2i(2, 10)
	var shore_promenade: Vector2i = Vector2i(2, 12)
	var shore_marina: Vector2i = Vector2i(2, 14)

	assert_fn.call(world.command_bus.place_waterfront(shore_beach, WaterfrontSystem.BEACH), "Place beach on shore")
	assert_fn.call(world.command_bus.place_waterfront(shore_promenade, WaterfrontSystem.PROMENADE), "Place promenade on shore")
	assert_fn.call(world.command_bus.place_waterfront(shore_marina, WaterfrontSystem.MARINA), "Place marina on shore")

	world.sanctuary.paint(world, Rect2i(10, 10, 4, 4), true)
	assert_fn.call(world.sanctuary_layer.get_value(10, 10) > 0.0, "Sanctuary painted")

	world.command_bus.place_road(Vector2i(5, 5), Vector2i(25, 5), "road")
	world.command_bus.place_road(Vector2i(15, 6), Vector2i(15, 25), "road")
	world.command_bus.place_service(Vector2i(5, 8), "coal_plant")
	world.command_bus.place_service(Vector2i(7, 8), "water_tower")
	world.command_bus.zone_area(Rect2i(6, 6, 8, 2), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.zone_area(Rect2i(16, 6, 8, 2), Zones.Type.INDUSTRIAL_LOW)
	world.options.parking = true
	world.tick(60)

	var hash_before: String = world.state_hash()
	var path: String = "user://test_waterfront_features_roundtrip.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "Save city with waterfront and features")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Load city with waterfront and features")
	if loaded != null:
		assert_fn.call(loaded.state_hash() == hash_before, "State hash matches exactly after loading waterfront/sanctuary")
		assert_fn.call(loaded.waterfront.is_waterfront(shore_beach), "Loaded city preserves beach")
		assert_fn.call(loaded.waterfront.is_waterfront(shore_promenade), "Loaded city preserves promenade")
		assert_fn.call(loaded.waterfront.is_waterfront(shore_marina), "Loaded city preserves marina")
		assert_fn.call(loaded.waterfront.upkeep_per_month == world.waterfront.upkeep_per_month, "Loaded city preserves waterfront upkeep")
		assert_fn.call(loaded.waterfront.visitors == world.waterfront.visitors, "Loaded city preserves waterfront visitors")
		assert_fn.call(loaded.sanctuary_layer.get_value(10, 10) > 0.0, "Loaded city preserves sanctuary")

		world.tick(30)
		loaded.tick(30)
		assert_fn.call(loaded.state_hash() == world.state_hash(), "City with waterfront and sanctuary ticks deterministically after loading")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))



static func _test_remember_played_temp_cleanup(assert_fn: Callable, world: SimWorld) -> void:
	var city_path: String = "user://test_remember_played.city"
	var marker: String = "user://test_remember_played_marker"
	assert_fn.call(SaveLoad.save_to_file(world, city_path), "remember_played setup writes a city")
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(marker))
	var ok: bool = SaveFiles.remember_played(world, city_path, marker)
	assert_fn.call(not ok, "remember_played refuses an occupied marker path")
	assert_fn.call(not FileAccess.file_exists(marker + ".tmp"), "remember_played removes the temporary marker after rename failure")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(marker))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(city_path))
