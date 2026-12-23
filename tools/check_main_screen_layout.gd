extends SceneTree
## A real Godot container-layout smoke check (no graphics device required).
## godot --headless --path . --script res://tools/check_main_screen_layout.gd

func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.city_name = "A very long city name at the edge of the region"
	world.funds = 987654321012345
	var top: TopBar = TopBar.new()
	viewport.add_child(top)
	top.setup(world)
	top.set_weather("Late winter: heavy snowfall and very strong winds across the city", "")
	var toolbar: BottomToolbar = BottomToolbar.new()
	viewport.add_child(toolbar)
	toolbar._build_ui()
	toolbar.open_category("select")
	# Control minimum sizes and container sorting are deferred.
	await process_frame
	await process_frame
	var header: Rect2 = (top.get_child(0) as Control).get_global_rect()
	var dock: Rect2 = (toolbar.get_child(1).get_child(0) as Control).get_global_rect()
	print("Header: ", header, " Dock: ", dock)
	var fits: bool = header.position.x >= 0 and header.end.x <= viewport.size.x and header.end.y <= UiTheme.TOP_HEIGHT
	fits = fits and dock.position.x >= BottomToolbar.LEFT_ROOM and dock.end.x <= viewport.size.x - BottomToolbar.RIGHT_ROOM
	for button: Button in toolbar._category_buttons.values():
		var label: Label = button.get_child(0).get_child(1) as Label
		fits = fits and label.get_combined_minimum_size().x <= button.size.x - 2.0
	print("Main screen geometry fits: ", fits)
	viewport.free()
	quit(0 if fits else 1)
