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
	_test_every_day_of_the_month(assert_fn)
	_test_headers_and_old_saves(assert_fn)
	_test_old_half_done_traffic(assert_fn)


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
