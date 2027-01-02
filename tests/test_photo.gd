extends RefCounted
## Photos are named after the city and never replace one another.


static func run(assert_fn: Callable) -> void:
	var dir: String = ProjectSettings.globalize_path("user://test_photos")
	var image: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	image.fill(Color(0.2, 0.4, 0.6))
	var first: String = Photo.save(image, "Oak: haven?", dir)
	var second: String = Photo.save(image, "Oak: haven?", dir)
	assert_fn.call(FileAccess.file_exists(first) and FileAccess.file_exists(second) and first != second, "Two photos give two files (%s, %s)" % [first.get_file(), second.get_file()])
	assert_fn.call(first.get_file().begins_with("Oak") and first.ends_with(".png"), "A photo is named after the city")
	var loaded: Image = Image.load_from_file(first)
	assert_fn.call(loaded != null and loaded.get_size() == Vector2i(4, 4) and loaded.get_pixel(0, 0).is_equal_approx(image.get_pixel(0, 0)), "Saved PNG preserves the actual image")
	assert_fn.call(Photo.save(null, "Empty", dir).is_empty(), "An empty capture does not create a photo")
	DirAccess.remove_absolute(first)
	DirAccess.remove_absolute(second)
	DirAccess.remove_absolute(dir)
	_test_photo_mode(assert_fn)

class PhotoHarness extends "res://scripts/main.gd":
	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass


static func _test_photo_mode(check: Callable) -> void:
	var app: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	app.set_script(PhotoHarness)
	var main: PhotoHarness = app as PhotoHarness
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	main.add_child(main.windows)
	main.main_menu.setup(GameSettings.new())
	main.tool_controller.sim_world = SimWorld.new(42, 32, 32)
	main.toolbar.setup(main.tool_controller)
	main.toolbar.open_category("roads")
	main.tool_controller.tool_state.begin_drag(Vector2i(5, 5))
	main.tool_controller.set_process_unhandled_input(true)
	main.camera_rig.set_city_view(true)
	main.problem_icons.visible = true
	main.zone_overlay.visible = true
	main.info_view_overlay.visible = false
	var h := InputEventKey.new()
	h.keycode = KEY_H
	h.pressed = true
	main._unhandled_key_input(h)
	check.call(main.is_ui_hidden() and not main.toolbar.visible and not main.problem_icons.visible and not main.zone_overlay.visible, "H hides HUD and world guides")
	check.call(not main.camera_rig.city_view and main.camera_rig.input_enabled, "Photo mode temporarily enables the free camera")
	check.call(not main.tool_controller.is_processing_unhandled_input() and not main.tool_controller.tool_state.is_dragging and main.tool_controller.tool_state.mode == ToolState.Mode.ROAD, "Photo mode suspends the selected tool and cancels a held drag")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	main._unhandled_key_input(escape)
	check.call(not main.is_ui_hidden() and main.toolbar.visible and main.problem_icons.visible and main.zone_overlay.visible and not main.info_view_overlay.visible, "Escape restores only previously visible HUD and overlays")
	check.call(main.camera_rig.city_view and main.tool_controller.is_processing_unhandled_input(), "Escape restores the original lens and tool input")
	check.call(not main.main_menu.is_open(), "Escape exits photo mode before opening the pause menu")
	main.set_ui_hidden(true, false)
	check.call(main.camera_rig.city_view, "One-shot photo retains the original lens")
	main.set_ui_hidden(false)
	main.world_host = WorldHost.new()
	main.add_child(main.world_host)
	main.world_host.tools = WorldTools.new()
	main.add_child(main.world_host.tools)
	main.world_host.tools.setup(main.tool_controller.sim_world, null)
	main.world_host.tools.use_sanctuary(true)
	main.set_ui_hidden(true)
	check.call(not main.world_host.tools.is_active() and not main.world_host.tools.is_processing_unhandled_input(), "Photo mode puts away an active landscape brush")
	main.set_ui_hidden(false)
	main.sim_world = main.tool_controller.sim_world
	main.get_parent().remove_child(main)
	main.take_photo()
	check.call(not main._taking_photo, "Detached city cannot start a photo capture")
	main._taking_photo = true
	main._cancel_detached_photo(false)
	check.call(not main._taking_photo and not main.is_ui_hidden(), "Scene transition cancels capture and restores HUD state")
	main.free()
