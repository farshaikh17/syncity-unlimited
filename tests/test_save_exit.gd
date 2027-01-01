extends RefCounted
## Simulate a failed disk write without deleting or modifying any real player save.

class ExitHarness extends "res://scripts/main.gd":
	var save_ok: bool = false
	var save_calls: int = 0
	var auto_calls: int = 0
	var auto_ok: bool = true
	var pending_exit: Callable
	var quit_finished: bool = false

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func save_city() -> bool:
		save_calls += 1
		return save_ok

	func _autosave(_background: bool = true) -> bool:
		auto_calls += 1
		return auto_ok

	func _show_save_failure(action: Callable) -> void:
		pending_exit = action

	func _finish_quit() -> void:
		quit_finished = true


static func run(assert_fn: Callable) -> void:
	var scene: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	scene.set_script(ExitHarness)
	var main: ExitHarness = scene as ExitHarness
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	main.remove_child(main.main_menu)
	main.main_menu.setup(GameSettings.new())
	main.sim_world = SimWorld.new(42, 48, 48)
	main._is_players_city = true
	main._unsaved_seconds = 10.0
	main._leave_city()
	assert_fn.call(main._is_players_city and main._unsaved_seconds == 10.0, "A failed save must not leave the city or clear unsaved progress")
	assert_fn.call(main.pending_exit.is_valid(), "A failed leave offers recovery choices")
	main.pending_exit = Callable()
	main._quit_game()
	assert_fn.call(main._quit_dialog != null and not main.pending_exit.is_valid(), "The menu waits for confirmation before it attempts to save")
	main._quit_dialog.confirmed.emit()
	assert_fn.call(not main.quit_finished and main._is_players_city and main.pending_exit.is_valid(), "A failed Save and Quit offers recovery choices without closing")
	main.pending_exit = Callable()
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_fn.call(main._quit_dialog != null and not main.pending_exit.is_valid(), "Window close also waits for the player to confirm")
	main._quit_dialog.confirmed.emit()
	assert_fn.call(not main.quit_finished and main.pending_exit.is_valid(), "Closing the window also waits for recovery choices")
	var old_name: String = main.sim_world.city_name
	assert_fn.call(not main._save_city_under_name("Another test name") and main.sim_world.city_name == old_name, "A failed Save As retains the existing city name")
	main.save_ok = true
	assert_fn.call(main._save_city_under_name("Another test name") and main.sim_world.city_name == "Another test name", "Successful Save As uses the new city name")
	main._quit_game()
	main._quit_dialog.confirmed.emit()
	assert_fn.call(main.quit_finished and main.auto_calls == 1, "A successful Save and Quit keeps both the named save and automatic recovery")
	main.quit_finished = false
	main.auto_ok = false
	main._quit_game()
	main._quit_dialog.confirmed.emit()
	assert_fn.call(not main.quit_finished and main.auto_calls == 2, "A failed quit recovery offers retry instead of closing")
	main.auto_ok = true
	main._last_auto_month = 10
	main.sim_world.month_count = 12
	main._unsaved_seconds = 1.0
	assert_fn.call(not main._autosave_due(), "Two game months do not yet trigger an autosave")
	main.sim_world.month_count = 13
	assert_fn.call(main._autosave_due(), "Three game months trigger an autosave even at fast speed")
	main._last_auto_month = 13
	main._unsaved_seconds = main.AUTOSAVE_SECONDS
	assert_fn.call(main._autosave_due(), "The existing wall-clock autosave still works while paused")
	main._leave_city()
	assert_fn.call(not main._is_players_city, "A successful save allows leaving the city")
	# Explicit save must not replace an existing named file until confirmed.
	main.sim_world.city_name = "Overwrite test " + str(Time.get_ticks_usec())
	SaveFiles.ensure_dir()
	var path: String = SaveFiles.path_for(main.sim_world.city_name)
	SaveLoad.save_to_file(main.sim_world, path)
	var calls: int = main.save_calls
	main._request_manual_save(true)
	assert_fn.call(main._overwrite_dialog != null and main.save_calls == calls, "Manual save waits before overwriting")
	main._overwrite_dialog.canceled.emit()
	assert_fn.call(main.save_calls == calls, "Cancel overwrite does not save")
	main._overwrite_dialog.free()
	main._request_manual_save(true)
	main._overwrite_dialog.confirmed.emit()
	assert_fn.call(main.save_calls == calls + 1, "Confirm overwrite triggers exactly one save")
	main._overwrite_dialog.free()
	var slot: String = main.sim_world.city_name
	var named_path: String = SaveFiles.named_path(slot)
	main.sim_world.funds = 13579
	main._request_manual_save(true, slot)
	var copy: SimWorld = SaveLoad.load_from_file(named_path)
	assert_fn.call(copy != null and copy.city_name == slot and copy.funds == 13579, "Named copy keeps both the city identity and its saved funds")
	assert_fn.call(named_path != path and SaveLoad.read_header(named_path).has("thumbnail"), "Named copy has its own path and stores the map thumbnail")
	main.sim_world.funds = 24680
	main._request_manual_save(true, slot)
	assert_fn.call(main._overwrite_dialog != null and int(SaveLoad.read_header(named_path).get("funds", 0)) == 13579, "Replacing a named copy waits for confirmation")
	main._overwrite_dialog.canceled.emit()
	main._overwrite_dialog.free()
	assert_fn.call(int(SaveLoad.read_header(named_path).get("funds", 0)) == 13579, "Cancel leaves the named copy intact")
	main._request_manual_save(true, slot)
	main._overwrite_dialog.confirmed.emit()
	assert_fn.call(int(SaveLoad.read_header(named_path).get("funds", 0)) == 24680, "Confirm updates the selected named copy")
	assert_fn.call(int(SaveLoad.read_header(path).get("funds", 0)) != 24680, "Named overwrite leaves the regular city save alone")
	DirAccess.remove_absolute(named_path)
	DirAccess.remove_absolute(path)

	main._is_players_city = false
	main.top_bar.setup(main.sim_world)
	var original: String = main.sim_world.city_name
	var renamed: String = "Renamed city " + str(Time.get_ticks_usec())
	main.save_ok = false
	assert_fn.call(main._rename_city(renamed).contains("Could not save") and main.sim_world.city_name == original, "Failed rename retains the old city name")
	main.save_ok = true
	assert_fn.call(main._rename_city(renamed).contains("City renamed") and main.sim_world.city_name == renamed, "Confirmed city rename saves the new name")
	assert_fn.call(main._rename_city("  ").contains("Enter") and main.sim_world.city_name == renamed, "Blank city name is refused")
	main.main_menu.free()
	main.free()
