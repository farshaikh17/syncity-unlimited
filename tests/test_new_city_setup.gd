extends RefCounted

static func run(check: Callable) -> void:
	var menu: MainMenu = MainMenu.new()
	menu.setup(GameSettings.new())
	menu._open("new")
	var profiles: OptionButton = menu.find_child("StartProfile", true, false) as OptionButton
	var funds: SpinBox = menu.find_child("StartMoney", true, false) as SpinBox
	var climate: OptionButton = menu.find_child("StartClimate", true, false) as OptionButton
	var difficulty: OptionButton = menu.find_child("StartDifficulty", true, false) as OptionButton
	var picture: TextureRect = menu.find_child("StartMapPicture", true, false) as TextureRect
	var name_edit: LineEdit = menu.find_child("CityName", true, false) as LineEdit
	var data: Array[Dictionary] = StartingCities.all()
	check.call(profiles.item_count == 13 and data.size() == 12, "All twelve ready-made city starts are available alongside Custom")
	for i: int in data.size():
		var profile: Dictionary = data[i]
		profiles.select(i + 1)
		profiles.item_selected.emit(i + 1)
		check.call(name_edit.text == str(profile["name"]) and int(funds.value) == int(profile["starting_money"]) and MainMenu.new_city_funds == int(profile["starting_money"]), "Profile %s really fills in name and starting money" % profile["name"])
		check.call(LandGen.TYPES.has(MainMenu.new_city_land) and StartingCities.CLIMATE_IDS.has(MainMenu.new_city_climate) and MainMenu.new_city_plot == -1 and picture.texture != null, "Profile uses supported map and climate, and regenerates its map picture")
		check.call(MainMenu.new_city_climate == StartingCities.climate_id(profile) and MainMenu.new_city_land == StartingCities.land_type(profile) and difficulty.get_item_text(difficulty.selected).to_lower() == str(profile["difficulty"]), "Ready-made climate, approximate terrain and difficulty are reflected in selection")
	difficulty.select(3)
	difficulty.item_selected.emit(3)
	check.call(profiles.selected == 0 and MainMenu.new_city_funds == StartingCities.challenge_funds("hard"), "Difficulty uses actual profile funds and changes to Custom")
	funds.value = 64000
	funds.value_changed.emit(funds.value)
	check.call(difficulty.selected == 0 and MainMenu.new_city_funds == 64000, "Manual treasury is editable without an artificial difficulty rule")
	climate.select(2)
	climate.item_selected.emit(2)
	var w: SimWorld = SimWorld.new(42, 32, 32)
	StartingCities.apply_setup(w, MainMenu.new_city_climate, MainMenu.new_city_funds)
	check.call(w.funds == 64000 and w.wide.climate == "cold" and w.wide.weather.climate == "cold" and w.road_graph.edges.is_empty(), "New world gets selected funds and climate without creating roads or rail")
	var reloaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(reloaded.funds == 64000 and reloaded.wide.climate == "cold" and reloaded.wide.weather.climate == "cold", "Selected funds and climate survive saved city reload")
	var plain: SimWorld = SimWorld.new(42, 32, 32)
	var before: int = plain.funds
	StartingCities.apply_setup(plain, "", -1)
	check.call(plain.funds == before and plain.wide.climate == "temperate", "Default start retains prior treasury and climate")
	MainMenu.new_city_climate = ""
	MainMenu.new_city_funds = -1
	MainMenu.new_city_land = ""
	menu.free()
