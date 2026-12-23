extends RefCounted


static func run(assert_fn: Callable) -> void:
	var city_name: String = "Recovery regression %d" % Time.get_ticks_usec()
	var player_named: SimWorld = SimWorld.new(42, 48, 48)
	player_named.city_name = city_name + " (before the debt)"
	player_named.funds = 12345
	var recovering: SimWorld = SimWorld.new(42, 48, 48)
	recovering.city_name = city_name
	recovering.funds = 54321
	SaveFiles.ensure_dir()
	var named_path: String = SaveFiles.path_for(player_named.city_name)
	var recovery_path: String = SaveFiles.rescue_path(city_name)
	assert_fn.call(SaveLoad.save_to_file(player_named, named_path), "Named city fixture saves")
	assert_fn.call(recovery_path != named_path, "Recovery cannot share a filename with a named city")
	assert_fn.call(SaveLoad.save_to_file(recovering, recovery_path), "Recovery fixture saves")
	var loaded_named: SimWorld = SaveLoad.load_from_file(named_path)
	assert_fn.call(loaded_named != null and loaded_named.funds == 12345, "Writing recovery preserves the similarly named city")
	var loaded_recovery: SimWorld = SaveLoad.load_from_file(recovery_path)
	assert_fn.call(loaded_recovery != null and loaded_recovery.funds == 54321, "Recovery copy remains loadable")
	assert_fn.call(SaveFiles.find_rescue_path(city_name) == recovery_path, "Debt letter locates the new recovery copy")
	assert_fn.call(SaveFiles.rescue_path(city_name + "/x") != SaveFiles.rescue_path(city_name + ":x"), "Recovery filenames preserve distinct full city names")
	var listed: bool = false
	for entry: Dictionary in SaveFiles.list():
		listed = listed or (str(entry["path"]) == recovery_path and str(entry["name"]).ends_with(" (before the debt)"))
	assert_fn.call(listed, "New recovery copies appear in Load City")
	DirAccess.remove_absolute(recovery_path)
	assert_fn.call(SaveFiles.find_rescue_path(city_name).is_empty(), "A player-named city is never mistaken for an old recovery")
	assert_fn.call(SaveLoad.save_to_file(recovering, named_path), "Legacy recovery fixture saves")
	assert_fn.call(SaveFiles.find_rescue_path(city_name) == named_path, "A real legacy recovery copy can still be opened")
	DirAccess.remove_absolute(named_path)
