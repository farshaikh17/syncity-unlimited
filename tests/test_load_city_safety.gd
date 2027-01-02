extends RefCounted
## Exercise the actual load action without rebuilding the rendered city in a headless test.

class LoadHarness extends "res://scripts/main.gd":
	var loading_completed: bool = false
	var loading_finished: bool = false

	func _finish_loading(success: bool = true) -> void:
		loading_finished = true
		loading_completed = success

	func _show_wait(_text: String) -> void:
		loading_finished = false
		loading_completed = false

	func bind_world(world: SimWorld) -> void:
		sim_world = world
		_unsaved_seconds = 0.0


static func run(assert_fn: Callable) -> void:
	var controller: LoadHarness = LoadHarness.new()
	controller.main_menu = MainMenu.new()
	controller.main_menu.setup(GameSettings.new())
	var city_name: String = "Load safety test %d" % Time.get_ticks_usec()
	controller._last_played_marker = "user://%s.cfg" % city_name
	var earlier: SimWorld = SimWorld.new(42, 48, 48)
	earlier.city_name = city_name
	earlier.funds = 12345
	var current: SimWorld = SimWorld.new(42, 48, 48)
	current.city_name = city_name
	current.funds = 67890
	SaveFiles.ensure_dir()
	var target: String = SaveFiles.auto_path(city_name)
	assert_fn.call(SaveLoad.save_to_file(earlier, target), "Load regression fixture saves")
	controller.sim_world = current
	controller._is_players_city = true
	controller._unsaved_seconds = 1.0

	controller._load_city(target)
	SaveLoad.wait_for_write()
	assert_fn.call(controller.loading_finished and controller.loading_completed, "Successful city load releases its progress cover")
	assert_fn.call(controller.sim_world.funds == 12345, "Loading an older autosave opens the selected state")
	var unchanged: SimWorld = SaveLoad.load_from_file(target)
	assert_fn.call(unchanged != null and unchanged.funds == 12345, "Loading preserves the selected autosave on disk")
	var recovery_paths: Array[String] = []
	for entry: Dictionary in SaveFiles.list():
		var path: String = str(entry["path"])
		if path != target and str(entry.get("name", "")).begins_with(city_name):
			recovery_paths.append(path)
	var recovered: bool = false
	for path: String in recovery_paths:
		var copy: SimWorld = SaveLoad.load_from_file(path)
		recovered = recovered or (copy != null and copy.funds == 67890)
	assert_fn.call(recovered, "The city being left is available from a separate recovery save")
	var next_start: SimWorld = controller._load_last_city()
	assert_fn.call(next_start != null and next_start.funds == 12345, "Title opens the selected last-played snapshot, not its newer recovery copy")

	# A corrupt selected autosave is not repaired over or replaced by the current city.
	var file: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	file.store_buffer(SaveLoad.FILE_MAGIC.to_ascii_buffer())
	file.store_var({})
	file.store_64(0)
	file.close()
	var corrupt: PackedByteArray = FileAccess.get_file_as_bytes(target)
	controller.sim_world = current
	controller._unsaved_seconds = 1.0
	controller._load_city(target)
	SaveLoad.wait_for_write()
	assert_fn.call(controller.loading_finished and not controller.loading_completed, "Damaged target releases its progress cover without success")
	assert_fn.call(controller.sim_world == current and controller._is_players_city, "A damaged target leaves the current city playable")
	assert_fn.call(FileAccess.get_file_as_bytes(target) == corrupt, "A damaged target is left untouched")

	# Bundled medium and large examples are immutable templates. Loading one
	# twice creates two separate writable cities, not an edit to a previous save.
	controller._is_players_city = false
	controller.world_host = WorldHost.new()
	var template: String = SaveFiles.SAMPLE_CITIES["Medium"]
	var original: PackedByteArray = FileAccess.get_file_as_bytes(template)
	controller._load_city(template)
	var copy_name: String = controller.sim_world.city_name
	var copy_path: String = SaveFiles.path_for(copy_name)
	assert_fn.call(FileAccess.file_exists(copy_path) and controller._is_players_city, "Opening the sample creates a playable personal save")
	controller._load_city(template)
	var second_path: String = SaveFiles.path_for(controller.sim_world.city_name)
	assert_fn.call(copy_path != second_path and FileAccess.file_exists(second_path), "Opening the sample twice makes distinct saved copies")
	assert_fn.call(FileAccess.get_file_as_bytes(template) == original, "The shipped example stays unchanged")
	DirAccess.remove_absolute(copy_path)
	DirAccess.remove_absolute(second_path)
	controller.world_host.free()

	# Remove only files made by this test, never a player save.
	for path: String in recovery_paths:
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(target)
	DirAccess.remove_absolute(controller._last_played_marker)
	controller.main_menu.free()
	controller.free()
	_test_last_region(assert_fn)


## Marker and all test saves live in isolated temporary paths.
static func _test_last_region(assert_fn: Callable) -> void:
	var dir: String = "user://test_last_region_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir)
	var marker: String = dir.path_join("last_played.cfg")
	var selected_path: String = dir.path_join("Selected.city")
	var old_path: String = dir.path_join("Other.city")
	var auto: String = dir.path_join("Selected.auto.city")
	var collision: String = dir.path_join("WrongRegion.city")
	var selected: SimWorld = SimWorld.new(7, 32, 32)
	selected.city_name = "Selected"
	selected.wide.region_seed = RegionLand.MUMBAI_SEED
	selected.wide.plot_id = 1
	selected.funds = 500
	var old: SimWorld = SimWorld.new(8, 32, 32)
	old.city_name = "Other"
	old.wide.region_seed = 333
	old.wide.plot_id = 2
	old.funds = 999
	assert_fn.call(SaveLoad.save_to_file(selected, selected_path) and SaveFiles.remember_played(selected, selected_path, marker), "Last-played marker records selected city on disk")
	# An unrelated autosave, recovery, or normal save can be newer than
	# the one the player chose. It must not take over the startup region.
	assert_fn.call(SaveLoad.save_to_file(old, old_path), "Unrelated newer city saves")
	var loaded: SimWorld = SaveFiles.load_last_played(marker, dir)
	assert_fn.call(loaded != null and loaded.wide.region_seed == RegionLand.MUMBAI_SEED and loaded.funds == 500, "Title uses the chosen region even when another save is newer")
	selected.funds = 750
	assert_fn.call(SaveLoad.save_to_file(selected, auto), "Later autosave of selected city writes")
	loaded = SaveFiles.load_last_played(marker, dir)
	assert_fn.call(loaded != null and loaded.funds == 750, "A newer autosave of the actually played city is restored")
	old.city_name = "Selected"
	assert_fn.call(SaveLoad.save_to_file(old, collision), "Same-name city on another region saves")
	loaded = SaveFiles.load_last_played(marker, dir)
	assert_fn.call(loaded != null and loaded.wide.region_seed == RegionLand.MUMBAI_SEED and loaded.funds == 750, "Same-name city in another region cannot replace the selected city")
	# Opening the original save again must not immediately undo the rollback
	# just because an autosave from the previous session is newer on disk.
	selected.funds = 500
	assert_fn.call(SaveFiles.remember_played(selected, selected_path, marker), "Selecting an older snapshot updates the marker")
	loaded = SaveFiles.load_last_played(marker, dir)
	assert_fn.call(loaded != null and loaded.funds == 500, "An earlier-session autosave cannot undo the selected rollback")
	DirAccess.remove_absolute(marker)
	loaded = SaveFiles.load_last_played(marker, dir)
	assert_fn.call(loaded != null and loaded.wide.region_seed == 333, "Old installs without a marker still use the newest readable save")
	for path: String in [selected_path, old_path, auto, collision]:
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
