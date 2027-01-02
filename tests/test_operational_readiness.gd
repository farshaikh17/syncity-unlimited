extends RefCounted
## BUG HUNT 5, 7, 17, 24: operate only after construction and while undamaged.

static func run(check: Callable) -> void:
	_test_air_readiness(check)
	_test_noise_readiness(check)
	var tile := Vector2i(12, 12)
	for state: String in ["unfinished", "broken", "finished"]:
		var w := SimWorld.new(42, 32, 32)
		w.terrain.heights.fill(2.0)
		var ready: bool = state == "finished"
		CrimeSystem.step_month(w)
		var base: float = w.crime_layer.get_value(tile.x, tile.y)
		for id: String in ["fire_station", "fire_hq", "casino", "council_homes", "landfill", "crown_tower"]:
			var s: Dictionary = {"def_id": id, "origin": tile, "size": Vector2i(2, 2), "category": "fire" if id.begins_with("fire_") else "landmark"}
			if not ready:
				s[state] = true
			w.services.service_buildings[w.services.service_buildings.size() + 1] = s
		check.call(w.fires.engines(w) == (7 if ready else 0), state + ": only healthy finished stations supply fire engines")
		CrimeSystem.step_month(w)
		var crime: float = w.crime_layer.get_value(tile.x, tile.y)
		check.call(crime > base if ready else is_equal_approx(crime, base), state + ": only operational casino raises crime")
		check.call(HousingSystem.council_near(w, tile) == ready, state + ": only operational council housing prevents displacement")
		w.civics._step_dirty_water(w, 0.0)
		check.call((w.civics.water_pollution_at(tile.x, tile.y) > 0.0) == ready, state + ": only operational landfill emits dirty water")
		check.call(MegaProjects.wonders(w).size() == (1 if ready else 0), state + ": only operational wonders increase visitor capacity")
		var farm: Dictionary = {"id": 1, "def_id": "farm_estate", "kind": "resource", "origin": tile, "size": Vector2i(3, 3)}
		if not ready:
			farm[state] = true
		w.utilities.utility_buildings[1] = farm
		w.month_count = 7
		check.call((LivingFarms.monthly_income(w) > 0) == ready, state + ": only operational farm earns monthly income")
		check.call((LivingFarms.shop_bonus_at(w, tile.x, tile.y) > 0.0) == ready, state + ": only operational farm boosts nearby shops")
		check.call((LivingFarms.collect_farms(w).size() == 1) == ready, state + ": only operational farm participates in crop seasons")


static func _test_air_readiness(check: Callable) -> void:
	for state: String in ["unfinished", "broken", "finished"]:
		var w := SimWorld.new(42, 32, 32)
		var u: Dictionary = {"origin": Vector2i(4, 4), "pollution": 20.0}
		var s: Dictionary = {"origin": Vector2i(8, 8), "def_id": "landfill"}
		if state != "finished":
			u[state] = true
			s[state] = true
		w.utilities.utility_buildings[1] = u
		w.services.service_buildings[1] = s
		var coarse: GridLayer = PollutionSystem.begin_step(w)
		check.call((coarse.get_value(1, 1) > 0.0) == (state == "finished"), state + ": air pollution from plant only when operational")
		check.call((coarse.get_value(2, 2) > 0.0) == (state == "finished"), state + ": air pollution from landfill only when operational")


static func _test_noise_readiness(check: Callable) -> void:
	for state: String in ["unfinished", "broken", "finished"]:
		var w := SimWorld.new(42, 32, 32)
		var ids: Array[String] = ["airport", "seaport", "stadium", "theme_park"]
		for i: int in range(ids.size()):
			var s: Dictionary = {"origin": Vector2i(4 + i * 4, 4), "def_id": ids[i]}
			if state != "finished":
				s[state] = true
			w.services.service_buildings[i + 1] = s
		var coarse: GridLayer = NoiseSystem.begin_step(w)
		for i: int in range(ids.size()):
			check.call((coarse.get_value(i + 1, 1) > 0.0) == (state == "finished"), state + ": " + ids[i] + " emits noise only when operational")
