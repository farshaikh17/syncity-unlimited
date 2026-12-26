class_name TestV3_882SampleCities
extends RefCounted
## Tests for V3-882: Sample cities on every map type and Mumbai (brief 47).
## Verifies that sample cities build, load, advance 12 months, stay solvent, and maintain growth.

const Builder = preload("res://tools/sample_city.gd")


static func run(assert_fn: Callable) -> void:
	var expected_types: Array[String] = [
		"residential",
		"valley",
		"coast",
		"islands",
		"mountains",
		"lakes",
		"plains",
		"mumbai",
	]

	for type_key: String in expected_types:
		assert_fn.call(Builder.SAMPLE_CITIES.has(type_key), "Builder registers sample map type: " + type_key)

	for type_key: String in expected_types:
		var world: SimWorld = Builder.build_for_type(type_key)
		assert_fn.call(world != null, "The sample builder completes for: " + type_key)
		if world == null:
			continue

		var expected_name: String = str(Builder.SAMPLE_CITIES[type_key]["name"])
		assert_fn.call(world.city_name == expected_name,
			"Sample city %s has city_name '%s'" % [type_key, expected_name])
		assert_fn.call(not world.road_graph.road_tiles.is_empty(),
			"Sample city %s has road network" % type_key)
		assert_fn.call(world.demand_model.pop_total > 0,
			"Sample city %s has positive population (%d)" % [type_key, world.demand_model.pop_total])
		assert_fn.call(world.funds > 0 and not world.budget.bankruptcy_triggered,
			"Sample city %s is solvent ($%d)" % [type_key, world.funds])

		# Save to disk and load back
		var path: String = "user://v3-882-%s-%d-%d.city" % [type_key, OS.get_process_id(), Time.get_ticks_usec()]
		var saved: bool = SaveLoad.save_to_file(world, path)
		assert_fn.call(saved, "Sample city %s saves through SaveLoad" % type_key)
		if not saved:
			continue

		var loaded: SimWorld = SaveLoad.load_from_file(path)
		DirAccess.remove_absolute(path)
		assert_fn.call(loaded != null, "Sample city %s loads back from disk" % type_key)
		if loaded == null:
			continue

		assert_fn.call(loaded.city_name == world.city_name
			and loaded.demand_model.pop_total == world.demand_model.pop_total
			and loaded.terrain.heights == world.terrain.heights,
			"Loaded sample city %s preserves identity, population and terrain" % type_key)

		# Advance through 12 months (360 ticks)
		var orig_month: int = loaded.month_count
		var initial_pop: int = loaded.demand_model.pop_total
		loaded.tick(360)

		assert_fn.call(loaded.month_count == orig_month + 12,
			"Sample city %s advances exactly 12 months" % type_key)
		assert_fn.call(loaded.demand_model.pop_total > 0 and loaded.funds > 0 and not loaded.budget.bankruptcy_triggered,
			"Sample city %s remains populated (%d people) and solvent ($%d) after a year" % [type_key, loaded.demand_model.pop_total, loaded.funds])
		assert_fn.call(loaded.demand_model.pop_total >= initial_pop or loaded.demand_model.pop_total > 50,
			"Sample city %s grows or maintains active population (%d -> %d)" % [type_key, initial_pop, loaded.demand_model.pop_total])
