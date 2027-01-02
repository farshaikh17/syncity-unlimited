extends RefCounted


class TestGame:
	extends "res://scripts/main.gd"

	var saves: int = 0
	var recovery_saves: int = 0
	var quits: int = 0
	var failures: int = 0
	var save_succeeds: bool = true

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func save_city() -> bool:
		saves += 1
		return save_succeeds

	func _autosave(background: bool = true) -> bool:
		if background:
			return false
		recovery_saves += 1
		return true

	func _finish_quit() -> void:
		quits += 1

	func _show_save_failure(_action: Callable) -> void:
		failures += 1


static func run(check: Callable) -> void:
	var game: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.set_script(TestGame)
	var app: TestGame = game as TestGame
	(Engine.get_main_loop() as SceneTree).root.add_child(app)
	app._is_players_city = true
	app._quit_game()
	var first: ConfirmationDialog = app._quit_dialog
	check.call(first != null and first.ok_button_text == "Save and quit" and app.saves == 0, "Quitting asks before saving or exiting")
	app.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check.call(app._quit_dialog == first, "Window close reuses the same prompt")
	first.canceled.emit()
	check.call(app._quit_dialog == null and app.saves == 0 and app.quits == 0, "Cancel keeps the city open without saving")
	app.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	app._quit_dialog.custom_action.emit(&"discard")
	check.call(app.saves == 0 and app.recovery_saves == 0 and app.quits == 1, "Quit without saving skips the final save")
	app._quit_game()
	app._quit_dialog.confirmed.emit()
	check.call(app.saves == 1 and app.recovery_saves == 1 and app.quits == 2, "Confirm saves before quitting")
	app.save_succeeds = false
	app._quit_game()
	app._quit_dialog.confirmed.emit()
	check.call(app.saves == 2 and app.recovery_saves == 1 and app.quits == 2 and app.failures == 1, "A failed save keeps the game open")
	app._is_players_city = false
	app._quit_game()
	check.call(app._quit_dialog.ok_button_text == "Quit", "The title screen confirms exit without offering to save a sample city")
	app.free()
