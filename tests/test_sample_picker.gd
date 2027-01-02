extends RefCounted
## The ready-built city picker uses the same safe load signal as Load City.

static func run(check: Callable) -> void:
	var menu := MainMenu.new()
	menu.setup(GameSettings.new())
	menu._open("new")
	var picker: Button = menu.find_child("SampleCities", true, false) as Button
	check.call(picker != null, "New City exposes the ready-built samples")
	if picker == null:
		menu.free()
		return
	picker.pressed.emit()
	check.call(menu._page == "samples", "The actual New City button opens the sample picker")
	var result: Array[String] = []
	menu.load_city_requested.connect(func(path: String) -> void: result.append(path))
	var previous_population: int = 0
	for tier: String in SaveFiles.SAMPLE_CITIES:
		var path: String = SaveFiles.SAMPLE_CITIES[tier]
		var choice: Button = menu.find_child("Sample" + tier, true, false) as Button
		check.call(choice != null, tier + " shipped sample is selectable")
		if choice == null:
			continue
		choice.pressed.emit()
		check.call(not result.is_empty() and result.back() == path, tier + " button requests the exact bundled save")
		var meta: Dictionary = SaveLoad.read_header(path)
		var world: SimWorld = SaveLoad.load_from_file(path)
		check.call(world != null, tier + " opens with the regular save loader")
		if world == null:
			continue
		check.call(world.demand_model.pop_total > previous_population and world.demand_model.pop_total == int(meta.get("population", -1)), tier + " has a larger real population, matching the picker header")
		previous_population = world.demand_model.pop_total
		check.call(world.funds > 0 and not world.budget.bankruptcy_triggered and not world.buildings.is_empty(), tier + " is populated and solvent")
	menu.free()
