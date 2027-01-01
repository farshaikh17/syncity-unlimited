extends RefCounted
## The menu panels and building pop-up stay inside the two supported screens, in both looks.


static func run(check: Callable) -> void:
	var old_mode: float = UiTheme.dark_blend
	for dark: bool in [false, true]:
		UiTheme.set_dark_mode(dark)
		var menu: MainMenu = MainMenu.new()
		menu.setup(GameSettings.new())
		menu.city_name = func() -> String: return "Riverbend"
		menu.region_home = true
		for playing: bool in [false, true]:
			if playing:
				menu.close()
				menu.toggle_visible()
			else:
				menu.show_start(true)
			var need: Vector2 = menu._panel.get_combined_minimum_size()
			for screen: Vector2 in [Vector2(1366, 768), Vector2(1920, 1080)]:
				var outer: float = float(UiTheme.premium_metrics(screen)["outer"])
				check.call(need.y <= screen.y - 2.0 * outer and need.x <= screen.x / 3.0,
					"Menu card fits %s; dark=%s playing=%s needs %s" % [screen, dark, playing, need])
		menu.free()
		var world: SimWorld = SimWorld.new(42, 48, 48)
		var info: BuildingInfoPanel = BuildingInfoPanel.new()
		var controller: ToolController = ToolController.new()
		info.setup(world, controller)
		info._show_facts("Provides fire coverage\nMonthly upkeep: $180 per month\nStaff: 20 of 24")
		check.call(info._body_label.text == "Provides fire coverage" and info._facts.get_child_count() == 4,
			"Building pop-up lines up names and values; dark=%s" % dark)
		check.call(info._panel.get_combined_minimum_size().x <= 1366.0 / 3.0, "Building pop-up stays narrow at 1366x768")
		info.free()
		controller.free()
	UiTheme.set_dark_blend(old_mode)
