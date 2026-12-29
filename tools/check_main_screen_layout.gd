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
	var demand: DemandPanel = DemandPanel.new()
	viewport.add_child(demand)
	demand.setup(world)
	demand.set_anchor(top._demand_button)
	var fits: bool = true
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		viewport.size = screen
		for i: int in range(3):
			await process_frame
		var header: Rect2 = (top.get_child(0) as Control).get_global_rect()
		var dock: Rect2 = toolbar._dock_panel.get_global_rect()
		print("Header: ", header, " Dock: ", dock, " at ", screen)
		fits = fits and header.position.x >= 0 and header.end.x <= screen.x + 1 and header.end.y <= UiTheme.TOP_HEIGHT + 1
		fits = fits and dock.position.x >= 0 and dock.end.x <= screen.x and dock.position.y >= header.end.y and dock.end.y <= screen.y
		for button: Button in toolbar._category_buttons.values():
			var label: Label = button.get_child(0).get_child(1) as Label
			fits = fits and label.get_combined_minimum_size().x <= button.size.x - 2.0
		demand.toggle_visible()
		await process_frame
		await process_frame
		for expanded: bool in [false, true]:
			if expanded:
				demand._details_button.pressed.emit()
				await process_frame
				await process_frame
			var panel: Rect2 = demand._panel.get_global_rect()
			var anchor: Rect2 = top._demand_button.get_global_rect()
			var inside: bool = panel.position.x >= 0 and panel.end.x <= screen.x + 1 and panel.position.y >= anchor.end.y and panel.end.y <= screen.y
			print("Demand panel ", expanded, " at ",screen,": ",panel, " anchor ",anchor," fits ",inside)
			fits = fits and inside
		demand._details_button.pressed.emit()
		demand.close()
	print("Main screen geometry fits: ", fits)
	viewport.free()
	quit(0 if fits else 1)
