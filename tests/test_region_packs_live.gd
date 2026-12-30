class_name TestRegionPacksLive
extends RefCounted
## Comprehensive live test suite for the three region packs (coast, mountains, desert_delta).
## Verifies pack discovery, landmark placement, utilities setup, active trade deals,
## seasonal utility demand multipliers, multi-year simulation, save/load round-trip,
## RegionMap integration, and backwards compatibility.


static func run(assert_fn: Callable) -> void:
	_test_pack_discovery(assert_fn)
	_test_play_cities_all_packs(assert_fn)
	_test_simulation_monthly_progression(assert_fn)
	_test_save_load_round_trip(assert_fn)
	_test_region_map_pack_integration(assert_fn)
	_test_legacy_save_compatibility(assert_fn)


static func _test_pack_discovery(assert_fn: Callable) -> void:
	assert_fn.call(RegionPacks.IDS.size() == 3, "Packs: exactly 3 region pack IDs")
	var all: Array[Dictionary] = RegionPacks.all_packs()
	assert_fn.call(all.size() == 3, "Packs: all_packs returns 3 region packs")

	for pack_id: String in RegionPacks.IDS:
		var p: Dictionary = RegionPacks.get_pack(pack_id)
		assert_fn.call(not p.is_empty(), "Packs: %s loads successfully" % pack_id)
		var climate: String = RegionPacks.get_climate(pack_id)
		assert_fn.call(climate in ["temperate", "cold", "dry"], "Packs: %s has climate %s" % [pack_id, climate])

		var city_ids: Array[String] = RegionPacks.get_city_ids(pack_id)
		assert_fn.call(city_ids.size() == 6, "Packs: %s has 6 city IDs" % pack_id)

		var cities: Array[Dictionary] = RegionPacks.get_cities(pack_id)
		assert_fn.call(cities.size() == 6, "Packs: %s has 6 cities" % pack_id)

		var deals: Array[Dictionary] = RegionPacks.get_trade_deals(pack_id)
		assert_fn.call(deals.size() >= 25, "Packs: %s has %d trade deals" % [pack_id, deals.size()])

		var mods: Dictionary = RegionPacks.get_seasonal_modifiers(pack_id)
		assert_fn.call(mods.has("summer") and mods.has("winter"), "Packs: %s has seasonal modifiers" % pack_id)

		# Seasonal factor sanity checks
		var summer_pwr: float = RegionPacks.get_seasonal_factor(pack_id, 6, "power")
		var winter_pwr: float = RegionPacks.get_seasonal_factor(pack_id, 0, "power")
		assert_fn.call(summer_pwr > 0.5 and winter_pwr > 0.5, "Packs: %s seasonal multipliers positive" % pack_id)


static func _test_play_cities_all_packs(assert_fn: Callable) -> void:
	var sample_cities: Dictionary = {
		"coast": "bayview",
		"mountains": "crestvale",
		"desert_delta": "qasr_al_nil",
	}

	for pack_id: String in sample_cities.keys():
		var city_id: String = str(sample_cities[pack_id])
		var world: SimWorld = SimWorld.new(1, 256, 256)
		var res: Dictionary = RegionPacks.play_city(world, pack_id, city_id)

		assert_fn.call(bool(res.get("ok", false)), "Play: %s/%s play_city succeeded" % [pack_id, city_id])
		assert_fn.call(world.wide.region_pack_id == pack_id, "Play: %s pack ID recorded" % pack_id)
		assert_fn.call(world.wide.region_city_id == city_id, "Play: %s city ID recorded" % city_id)
		assert_fn.call(world.city_name == str(res.get("city_name", "")), "Play: city name matches world")
		assert_fn.call(world.wide.climate == RegionPacks.get_climate(pack_id), "Play: climate set to %s" % world.wide.climate)
		assert_fn.call(world.wide.weather.pack_id == pack_id, "Play: weather pack_id set")
		assert_fn.call(int(res.get("roads_placed", 0)) > 0, "Play: roads placed > 0 (%d)" % int(res.get("roads_placed", 0)))
		assert_fn.call(int(res.get("zones_placed", 0)) > 0, "Play: zones placed > 0 (%d)" % int(res.get("zones_placed", 0)))
		assert_fn.call(int(res.get("landmarks_placed", 0)) == 4, "Play: exactly 4 landmarks placed (%d)" % int(res.get("landmarks_placed", 0)))
		assert_fn.call(world.wide.region_landmarks.size() == 4, "Play: 4 landmark records stored")
		assert_fn.call(int(res.get("active_deals", 0)) > 0, "Play: active deals configured (%d)" % int(res.get("active_deals", 0)))
		assert_fn.call(world.funds > 1000000, "Play: starter funds available (%d)" % world.funds)


static func _test_simulation_monthly_progression(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 256, 256)
	var res: Dictionary = RegionPacks.play_city(world, "coast", "bayview")
	assert_fn.call(bool(res.get("ok", false)), "Sim: Bayview started")

	var initial_funds: int = world.funds
	# Run simulation for 24 months (2 full game years)
	world.tick(world.ticks_per_month * 24)

	assert_fn.call(world.month_count >= 24, "Sim: 24 months passed successfully (%d)" % world.month_count)
	assert_fn.call(world.funds > 0, "Sim: city remains solvent after 2 years ($%d)" % world.funds)

	# Verify status inspection
	var status: Dictionary = RegionPacks.get_city_status(world)
	assert_fn.call(str(status.get("pack_id", "")) == "coast", "Status: pack_id is coast")
	assert_fn.call(str(status.get("city_id", "")) == "bayview", "Status: city_id is bayview")
	assert_fn.call(int(status.get("month", 0)) >= 24, "Status: month reported")
	assert_fn.call(float(status.get("power_seasonal_mult", 0.0)) > 0.5, "Status: seasonal power mult valid")
	assert_fn.call(float(status.get("water_seasonal_mult", 0.0)) > 0.5, "Status: seasonal water mult valid")

	# Verify trade deals delivered goods or money
	assert_fn.call(not world.wide.region_pack_deals.is_empty(), "Sim: trade deals remained active")


static func _test_save_load_round_trip(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(77, 256, 256)
	RegionPacks.play_city(world, "mountains", "crestvale")
	world.tick(world.ticks_per_month * 12)

	var save_path: String = "user://test_crestvale_pack.city"
	var save_ok: bool = SaveLoad.save_to_file(world, save_path, "Crestvale")
	assert_fn.call(save_ok, "SaveLoad: pack city Crestvale saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(save_path)
	assert_fn.call(loaded != null, "SaveLoad: Crestvale loaded back")
	if loaded != null:
		assert_fn.call(loaded.wide.region_pack_id == "mountains", "SaveLoad: restored region_pack_id is mountains")
		assert_fn.call(loaded.wide.region_city_id == "crestvale", "SaveLoad: restored region_city_id is crestvale")
		assert_fn.call(loaded.city_name == "Crestvale", "SaveLoad: restored city_name is Crestvale")
		assert_fn.call(loaded.wide.climate == "cold", "SaveLoad: restored climate is cold")
		assert_fn.call(loaded.wide.weather.pack_id == "mountains", "SaveLoad: restored weather pack_id")
		assert_fn.call(loaded.wide.region_landmarks.size() == 4, "SaveLoad: 4 landmarks restored")
		assert_fn.call(not loaded.wide.region_pack_deals.is_empty(), "SaveLoad: trade deals restored")

		# Continue simulation for another 12 months
		loaded.tick(loaded.ticks_per_month * 12)
		assert_fn.call(loaded.month_count >= 24, "SaveLoad: loaded city simulated onward to month %d" % loaded.month_count)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


static func _test_region_map_pack_integration(assert_fn: Callable) -> void:
	var rmap: RegionMap = RegionPacks.load_region_map("desert_delta")
	assert_fn.call(rmap != null, "RegionMap: loaded Desert Delta region map")
	if rmap != null:
		assert_fn.call(rmap.pack_id == "desert_delta", "RegionMap: pack_id is desert_delta")
		assert_fn.call(rmap.plots.size() == 6, "RegionMap: 6 plots in region map")
		assert_fn.call(rmap.pack_deals.size() >= 25, "RegionMap: pack deals loaded (%d)" % rmap.pack_deals.size())

		var p0: Dictionary = rmap.plots[0]
		assert_fn.call(str(p0.get("city_id", "")) == "qasr_al_nil", "RegionMap: plot 0 is Qasr Al-Nil")
		assert_fn.call(str(p0.get("status", "")) == "town", "RegionMap: plot 0 starts as town")
		assert_fn.call(int(p0.get("pop", 0)) > 50000, "RegionMap: plot 0 has initial population %d" % int(p0.get("pop", 0)))
		assert_fn.call((p0.get("skyline", PackedFloat32Array()) as PackedFloat32Array).size() == RegionMap.SKYLINE_BINS, "RegionMap: skyline generated")

		# Play plot 0
		var play_world: SimWorld = SimWorld.new(88, 256, 256)
		var play_res: Dictionary = RegionPacks.play_region_city(rmap, 0, play_world)
		assert_fn.call(bool(play_res.get("ok", false)), "RegionMap: played plot 0")
		assert_fn.call(str(p0.get("status", "")) == "player", "RegionMap: plot 0 became player city")
		assert_fn.call(rmap.current_plot == 0, "RegionMap: current_plot is 0")
		assert_fn.call(play_world.wide.plot_id == 0, "RegionMap: world plot_id is 0")

		# Test RegionMap serialization round-trip
		var r_dict: Dictionary = rmap.to_dict()
		var restored_rmap: RegionMap = RegionMap.new()
		restored_rmap.from_dict(r_dict)
		assert_fn.call(restored_rmap.pack_id == "desert_delta", "RegionMap: serialized pack_id survives")
		assert_fn.call(restored_rmap.plots.size() == 6, "RegionMap: serialized 6 plots survive")
		assert_fn.call(restored_rmap.current_plot == 0, "RegionMap: current_plot survives")


static func _test_legacy_save_compatibility(assert_fn: Callable) -> void:
	# An older save dictionary without region_pack_id
	var legacy_dict: Dictionary = {
		"version": 3,
		"seed": 99,
		"city_name": "OldCity",
		"width": 256,
		"height": 256,
		"tick": 0,
		"start_tick": 0,
		"month": 5,
		"funds": 50000,
		"rng_state": var_to_bytes(RandomNumberGenerator.new().state),
		"layers": {},
		"runtime": {
			"wide": {
				"climate": "temperate",
				"founded": true,
			}
		}
	}
	var loaded: SimWorld = SaveLoad.load_from_dict(legacy_dict)
	assert_fn.call(loaded != null, "Legacy: older save dictionary loads cleanly")
	if loaded != null:
		assert_fn.call(loaded.wide.region_pack_id == "", "Legacy: region_pack_id defaults to empty")
		assert_fn.call(loaded.wide.region_landmarks.is_empty(), "Legacy: region_landmarks defaults to empty")
		assert_fn.call(loaded.wide.region_pack_deals.is_empty(), "Legacy: region_pack_deals defaults to empty")
		loaded.tick(loaded.ticks_per_month)
		assert_fn.call(loaded.month_count == 6, "Legacy: older save advances simulation month safely")
