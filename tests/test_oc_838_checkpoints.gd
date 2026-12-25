class_name TestOc838Checkpoints
extends RefCounted
## V3-838: the automatic copy and named checkpoints load back the same city.
## A city's named save, its automatic copy and its named/automatic checkpoints
## all restore the city exactly as it was when saved.

static func _city(funds: int) -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = funds
	world.city_name = "Checkpoint test %d" % Time.get_ticks_usec()
	return world


static func run(assert_fn: Callable) -> void:
	_save_and_load(assert_fn)


static func _save_and_load(assert_fn: Callable) -> void:
	var world: SimWorld = _city(5000)
	SaveFiles.ensure_dir()
	var city: String = world.city_name
	var funds_before: int = world.funds
	var paths: Array[String] = [
		SaveFiles.path_for(city),
		SaveFiles.auto_path(city),
		SaveFiles.new_checkpoint_path(city, false),
		SaveFiles.new_checkpoint_path(city, true),
	]
	# Save the same city state into every slot. save_to_dict calls finish_day
	# which changes state, so hash must be taken after saving.
	for path: String in paths:
		assert_fn.call(SaveLoad.save_to_file(world, path), "V3-838: %s saves" % path)
	var hash_before: String = world.state_hash()
	# Mutate the live city so a reload must not return it.
	world.funds = 99999
	for path: String in paths:
		var back: SimWorld = SaveLoad.load_from_file(path)
		assert_fn.call(back != null, "V3-838: %s loads" % path)
		if back != null:
			assert_fn.call(back.state_hash() == hash_before, "V3-838: %s loads back the same city state" % path)
			assert_fn.call(back.funds == funds_before, "V3-838: %s funds restored" % path)
			assert_fn.call(back.city_name == city, "V3-838: %s loads back the same city name" % path)
	# Clean up every file the test created.
	for path: String in paths:
		DirAccess.remove_absolute(path)
	var dir: String = SaveFiles.checkpoint_dir(city)
	if DirAccess.dir_exists_absolute(dir):
		for entry: Dictionary in SaveFiles.checkpoints(city):
			DirAccess.remove_absolute(str(entry["path"]))
