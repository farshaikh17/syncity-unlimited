extends RefCounted
## Simulate a failed disk write without deleting or modifying any real player save.

class ExitHarness extends "res://scripts/main.gd":
	var save_ok: bool = false
	var pending_exit: Callable
	var quit_finished: bool = false

	func save_city() -> bool:
		return save_ok

	func _show_save_failure(action: Callable) -> void:
		pending_exit = action

	func _finish_quit() -> void:
		quit_finished = true


static func run(assert_fn: Callable) -> void:
	var main: ExitHarness = ExitHarness.new()
	main.main_menu = MainMenu.new()
	main.main_menu.setup(GameSettings.new())
	main.sim_world = SimWorld.new(42, 48, 48)
	main._is_players_city = true
	main._unsaved_seconds = 10.0
	main._leave_city()
	assert_fn.call(main._is_players_city and main._unsaved_seconds == 10.0, "A failed save must not leave the city or clear unsaved progress")
	assert_fn.call(main.pending_exit.is_valid(), "A failed leave offers recovery choices")
	main.pending_exit = Callable()
	main._quit_game()
	assert_fn.call(not main.quit_finished and main._is_players_city and main.pending_exit.is_valid(), "A failed Save and Quit offers recovery choices without closing")
	main.pending_exit = Callable()
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_fn.call(not main.quit_finished and main.pending_exit.is_valid(), "Closing the window also waits for recovery choices")
	var old_name: String = main.sim_world.city_name
	assert_fn.call(not main._save_city_under_name("Another test name") and main.sim_world.city_name == old_name, "A failed Save As retains the existing city name")
	main.save_ok = true
	assert_fn.call(main._save_city_under_name("Another test name") and main.sim_world.city_name == "Another test name", "Successful Save As uses the new city name")
	main._quit_game()
	assert_fn.call(main.quit_finished, "A successful Save and Quit closes normally")
	main._leave_city()
	assert_fn.call(not main._is_players_city, "A successful save allows leaving the city")
	main.main_menu.free()
	main.free()
