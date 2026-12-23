extends RefCounted
## Checkpoints, their rolling history, and travelling back to a city that was left by loading another save.


static func run(assert_fn: Callable) -> void:
	var city: String = "Checkpoint test %d" % Time.get_ticks_usec()
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.city_name = city
	SaveFiles.ensure_dir()
	for i: int in SaveFiles.HISTORY_KEPT + 3:
		world.funds = 1000 + i
		SaveLoad.save_to_file(world, SaveFiles.new_checkpoint_path(city, true), "auto %d" % i)
	var mine: String = SaveFiles.new_checkpoint_path(city, false)
	SaveLoad.save_to_file(world, mine, "Before the highway")
	SaveFiles.trim_history(city)
	var kept: Array[Dictionary] = SaveFiles.checkpoints(city)
	var autos: Array[Dictionary] = kept.filter(func(e: Dictionary) -> bool: return bool(e["is_auto"]))
	assert_fn.call(autos.size() == SaveFiles.HISTORY_KEPT and str(autos[0]["name"]) == "auto %d" % (SaveFiles.HISTORY_KEPT + 2), "Only the newest of the game's own checkpoints are kept")
	assert_fn.call(kept.size() == SaveFiles.HISTORY_KEPT + 1 and str(kept[0]["name"]) == "Before the highway", "The player's own checkpoint is never rolled off")
	var back: SimWorld = SaveLoad.load_from_file(mine)
	assert_fn.call(back != null and back.city_name == city, "A named checkpoint opens as the same city")

	var main_save: String = SaveFiles.path_for(city)
	world.funds = 5000
	SaveLoad.save_to_file(world, main_save)
	OS.delay_msec(5)
	world.funds = 9000
	var left: String = SaveFiles.before_load_path(city, main_save)
	SaveLoad.save_to_file(world, left, city + SaveFiles.BEFORE_LOAD_NOTE)
	var travelled: SimWorld = SaveFiles.load_newest(main_save)
	assert_fn.call(travelled != null and travelled.funds == 9000, "Travelling back brings the progress that was unsaved when another save was loaded")
	var other: SimWorld = SimWorld.new(42, 48, 48)
	other.city_name = city + " 2"
	other.funds = 1
	var other_left: String = SaveFiles.before_load_path(other.city_name, main_save)
	OS.delay_msec(5)
	SaveLoad.save_to_file(other, other_left, other.city_name + SaveFiles.BEFORE_LOAD_NOTE)
	travelled = SaveFiles.load_newest(main_save)
	assert_fn.call(travelled != null and travelled.funds == 9000, "Another city's kept progress is never taken for this one")

	for entry: Dictionary in SaveFiles.checkpoints(city):
		DirAccess.remove_absolute(str(entry["path"]))
	DirAccess.remove_absolute(SaveFiles.checkpoint_dir(city))
	for path: String in [main_save, left, other_left]:
		DirAccess.remove_absolute(path)
