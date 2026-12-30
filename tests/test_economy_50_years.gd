class_name TestEconomy50Years
extends RefCounted
## Tests for Job 12: Economy balance across 50 game years on three sample cities (docs/ANTIGRAVITY-LIST-A.md).
## Simulates 50 game years (600 game months) on three distinct sample cities:
## 1. Alder Vale ("residential", region plot sample)
## 2. Riverdale Valley ("valley", inland river valley sample)
## 3. Port Haven ("coast", coastal harbor sample)
##
## Verifies that:
## - Treasury remains solvent, positive, and sane without bankruptcy or runaway infinite accumulation.
## - Population maintains active workforce and balanced multi-generation demographics without collapsing or exploding.
## - Road networks and utility infrastructure remain functional over half a century.
## - 50-year-old cities save to disk and reload without state loss or corruption.

const Builder = preload("res://tools/sample_city.gd")

const SAMPLE_MAP_TYPES: Array[String] = [
	"residential",
	"valley",
	"coast",
]


static func run(assert_fn: Callable) -> void:
	print("--- TestEconomy50Years ---")
	var tested_cities: int = 0
	var passed_cities: int = 0

	for type_key: String in SAMPLE_MAP_TYPES:
		assert_fn.call(Builder.SAMPLE_CITIES.has(type_key), "Builder registers sample type: " + type_key)
		var world: SimWorld = Builder.build_for_type(type_key)
		assert_fn.call(world != null, "Sample city builder succeeds for: " + type_key)
		if world == null:
			continue

		var city_name: String = world.city_name
		var initial_funds: int = world.funds
		var initial_pop: int = world.demand_model.pop_total
		var initial_month: int = world.month_count

		assert_fn.call(initial_pop > 0, "%s starts with positive population (%d people)" % [city_name, initial_pop])
		assert_fn.call(initial_funds > 0 and not world.budget.bankruptcy_triggered,
			"%s starts solvent ($%d)" % [city_name, initial_funds])

		var econ_cfg: Dictionary = world.tuning.get("economy", {}) as Dictionary
		var bankruptcy_limit: int = int(econ_cfg.get("bankruptcy_limit", -100000))

		var min_funds: int = world.funds
		var max_funds: int = world.funds
		var min_pop: int = initial_pop
		var max_pop: int = initial_pop
		var solvent: bool = true
		var populated: bool = true

		# Advance 49 additional game years (from Year 1 / Month 12 to Year 50 / Month 600).
		for year: int in range(2, 51):
			world.tick(360) # 12 months = 360 ticks per game year

			var current_funds: int = world.funds
			var current_pop: int = world.demand_model.pop_total

			min_funds = mini(min_funds, current_funds)
			max_funds = maxi(max_funds, current_funds)
			min_pop = mini(min_pop, current_pop)
			max_pop = maxi(max_pop, current_pop)

			if current_funds <= bankruptcy_limit or world.budget.bankruptcy_triggered:
				solvent = false
			if current_pop <= 0:
				populated = false

			# Check intermediate 10-year milestones
			if year in [10, 25, 40, 50]:
				var adults: int = world.aging.total_adults()
				var workers: int = world.traffic.total_workers
				assert_fn.call(current_funds > bankruptcy_limit and not world.budget.bankruptcy_triggered,
					"%s is solvent at Year %d ($%d funds)" % [city_name, year, current_funds])
				assert_fn.call(current_pop > 0,
					"%s is populated at Year %d (%d people, min=%d, max=%d)" % [city_name, year, current_pop, min_pop, max_pop])
				assert_fn.call(adults > 0 or workers > 0,
					"%s has active adult workforce at Year %d (%d adults, %d workers)" % [city_name, year, adults, workers])
				assert_fn.call(world.is_economy_sane(),
					"%s passes economy sanity validation at Year %d" % [city_name, year])

		tested_cities += 1

		# 50-year final checks
		assert_fn.call(world.month_count >= 600,
			"%s reached 50 game years (%d months elapsed)" % [city_name, world.month_count])
		assert_fn.call(solvent and world.funds > 0,
			"%s stayed solvent across all 50 years (ending funds: $%d, min: $%d, max: $%d)" % [city_name, world.funds, min_funds, max_funds])
		assert_fn.call(world.funds < 50000000,
			"%s avoided runaway money accumulation ($%d < $50,000,000)" % [city_name, world.funds])
		assert_fn.call(populated and world.demand_model.pop_total >= 30,
			"%s maintained active living population across 50 years (ending pop: %d, min: %d, max: %d)" % [city_name, world.demand_model.pop_total, min_pop, max_pop])
		assert_fn.call(world.demand_model.pop_total < 50000,
			"%s avoided impossible population explosion (%d < 50,000)" % [city_name, world.demand_model.pop_total])

		var summary: Dictionary = world.get_economy_summary()
		assert_fn.call(not bool(summary["bankrupt"]), "%s summary confirms not bankrupt" % city_name)

		var final_mix: Dictionary = world.aging.city_mix()
		assert_fn.call(int(final_mix["adults"]) > 0,
			"%s has active working generation after 50 years (%d adults)" % [city_name, int(final_mix["adults"])])
		assert_fn.call(not world.road_graph.road_tiles.is_empty(),
			"%s preserves functioning road network after 50 years" % city_name)
		assert_fn.call(not world.utilities.utility_buildings.is_empty(),
			"%s preserves utility infrastructure after 50 years" % city_name)

		# Verify save and reload round-trip on the 50-year-old city
		var save_path: String = "user://test_economy_50y_%s_%d.city" % [type_key, OS.get_process_id()]
		var saved: bool = SaveLoad.save_to_file(world, save_path)
		assert_fn.call(saved, "%s saves successfully after 50 game years" % city_name)

		if saved:
			var loaded: SimWorld = SaveLoad.load_from_file(save_path)
			DirAccess.remove_absolute(save_path)
			assert_fn.call(loaded != null, "%s reloads successfully after 50 game years" % city_name)
			if loaded != null:
				assert_fn.call(loaded.city_name == world.city_name,
					"%s preserves city identity after reload" % city_name)
				assert_fn.call(loaded.month_count == world.month_count,
					"%s preserves 50-year timeline after reload (%d months)" % [city_name, loaded.month_count])
				assert_fn.call(loaded.funds == world.funds,
					"%s preserves funds after reload ($%d)" % [city_name, loaded.funds])
				assert_fn.call(loaded.demand_model.pop_total == world.demand_model.pop_total,
					"%s preserves population after reload (%d people)" % [city_name, loaded.demand_model.pop_total])

		if solvent and populated and world.funds > 0 and world.demand_model.pop_total > 0:
			passed_cities += 1

	assert_fn.call(tested_cities == 3, "Tested exactly 3 sample cities over 50 game years")
	assert_fn.call(passed_cities == 3, "All 3 sample cities maintained economy and population balance for 50 game years")
