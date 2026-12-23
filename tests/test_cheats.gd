class_name TestCheats
extends RefCounted
## The cheat menu changes only what it says, saves with the city, and is off in a new one.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	assert_fn.call(not w.cheats.any_on() and not w.cheats.used, "A new city has no cheat on")
	w.funds = 1000
	w.cheats.add_money(w, 250_000)
	assert_fn.call(w.funds == 251_000 and w.cheats.used, "Adding money adds exactly that")
	w.cheats.set_flag(w, "unlimited_money", true)
	w.funds = 5
	w.tick(w.ticks_per_month)
	assert_fn.call(w.funds >= Cheats.RICH, "Unlimited money keeps the city rich (%d)" % w.funds)
	w.cheats.set_flag(w, "unlimited_money", false)
	w.funds = 10
	w.tick(1)
	assert_fn.call(w.funds < 100_000, "Switching it off stops the top-up")
	assert_fn.call(w.utilities.get_balance(w, "power_plant")["supply"] < 1_000_000, "Power is short before the cheat")
	w.cheats.set_flag(w, "unlimited_power", true)
	assert_fn.call(int(w.utilities.get_balance(w, "power_plant")["supply"]) >= 1_000_000_000, "Power never runs short with the cheat")
	assert_fn.call(int(w.utilities.get_balance(w, "water_source")["supply"]) < 1_000_000, "Water is not changed by the power cheat")
	w.cheats.set_flag(w, "high_demand", true)
	assert_fn.call(w.demand_model.bar_r == 1.0 and w.demand_model.bar_c == 1.0 and w.demand_model.bar_i == 1.0 and w.demand_model.held_back.is_empty(), "High demand fills every bar")
	w.cheats.set_flag(w, "high_demand", false)
	assert_fn.call(w.demand_model.bar_r < 1.0 or w.demand_model.bar_c < 1.0, "High demand switches off again")
	assert_fn.call(not w.cheats.set_flag(w, "nonsense", true), "An unknown cheat is refused")
	w.cheats.unlock_everything(w)
	assert_fn.call(w.milestones.is_unlocked("anything_at_all"), "Unlock everything unlocks everything")
	w.cheats.set_disasters(w, true)
	assert_fn.call(w.wide.disasters.enabled, "Disasters can be switched on")
	w.cheats.set_disasters(w, false)
	assert_fn.call(not w.wide.disasters.enabled, "Disasters can be switched off")
	var saved: Dictionary = SaveLoad.save_to_dict(w)
	var back: SimWorld = SaveLoad.load_from_dict(saved)
	assert_fn.call(back.cheats.unlimited_power and back.cheats.used and not back.cheats.unlimited_money, "Cheats are saved with the city")
	var panel: CheatPanel = CheatPanel.new()
	panel.setup(w, null, null)
	panel.toggle_visible()
	assert_fn.call(panel.is_open() and panel.has_deposits(), "The panel opens and offers the resource brush")
	var spot: Vector2i = Vector2i(-1, -1)
	for i: int in range(w.width * w.height):
		if not w.terrain.is_water_tile(i % w.width, i / w.width):
			spot = Vector2i(i % w.width, i / w.width)
			break
	var before: float = w.deposits.amount("coal", spot)
	assert_fn.call(w.deposits.paint("coal", spot, 1, 50.0) and w.deposits.amount("coal", spot) > before, "The brush puts coal in the ground")
	panel.free()
	_unlimited_without_a_plant(assert_fn)
	_weather_and_plants(assert_fn)


static func _unlimited_without_a_plant(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	w.terrain.heights.fill(2.0)
	w.command_bus.place_road(Vector2i(5, 20), Vector2i(50, 20), "road")
	w.command_bus.zone_area(Rect2i(5, 21, 40, 3), Zones.Type.RESIDENTIAL_LOW, false)
	w.tick(120)
	assert_fn.call(w.demand_model.pop_total == 0, "No power, water or cheat: nobody moves in")
	w.cheats.set_flag(w, "unlimited_power", true)
	w.cheats.set_flag(w, "unlimited_water", true)
	assert_fn.call(w.utilities.power_layer.get_value(5, 21) > 0.0, "Unlimited power reaches everywhere at once, with no plant")
	w.tick(120)
	assert_fn.call(w.demand_model.pop_total > 0, "With both cheats and no plant the town grows (%d)" % w.demand_model.pop_total)
	var back: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	assert_fn.call(back.utilities.power_layer.get_value(5, 21) > 0.0, "And still has power after loading")
	w.cheats.set_flag(w, "unlimited_power", false)
	assert_fn.call(is_zero_approx(w.utilities.power_layer.get_value(5, 21)), "Switching it off takes the power away")


static func _weather_and_plants(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	w.terrain.heights.fill(2.0)
	w.funds = 500000
	w.milestones.unlock_all()
	w.command_bus.place_road(Vector2i(5, 20), Vector2i(50, 20), "road")
	for id: String in ["solar_farm", "coal_plant"]:
		assert_fn.call(w.command_bus.place_service(Vector2i(10 if id == "solar_farm" else 20, 21), id), "Weather: %s placed" % id)
	var solar: Dictionary = {}
	var coal: Dictionary = {}
	for u_v: Variant in w.utilities.utility_buildings.values():
		if str((u_v as Dictionary)["def_id"]) == "solar_farm":
			solar = u_v as Dictionary
		else:
			coal = u_v as Dictionary
	w.wide.weather.state = WeatherSystem.State.CLEAR
	var bright: int = w.utilities.plant_output(solar, w)
	var burning: int = w.utilities.plant_output(coal, w)
	w.wide.weather.state = WeatherSystem.State.RAIN
	assert_fn.call(w.utilities.plant_output(solar, w) < bright and w.utilities.plant_output(coal, w) == burning, "Weather: rain cuts solar power, not coal")
	w.wide.weather.enabled = false
	assert_fn.call(w.utilities.plant_output(solar, w) == int(solar["capacity"]), "Weather switched off: solar makes what its card says")
	w.wide.weather.enabled = true
	# Three years of weather: the average stays close to the number on the card.
	var sun: float = 0.0
	var breeze: float = 0.0
	for day: int in range(1080):
		w.tick(1)
		sun += w.wide.weather.solar_factor() / 1080.0
		breeze += w.wide.weather.wind_factor() / 1080.0
	assert_fn.call(absf(sun - 0.95) < 0.07 and absf(breeze - 1.0) < 0.07, "Weather evens out over the years (sun %.2f, wind %.2f)" % [sun, breeze])
