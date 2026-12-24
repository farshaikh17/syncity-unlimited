class_name TestOcV3_801SampleCity
extends RefCounted

const Builder = preload("res://tools/sample_city.gd")


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = Builder.build()
	assert_fn.call(world != null, "The residential sample builder completes")
	if world == null:
		return
	var region: RegionMap = RegionMap.new()
	region.generate(Builder.REGION_SEED)
	var plot: int = world.wide.plot_id
	assert_fn.call(world.wide.land_from_region and world.wide.region_seed == Builder.REGION_SEED
		and Vector2i(world.width, world.height) == region.plot_dims(plot),
		"The residential city occupies a real region plot")
	var path: String = "user://v3-801-%d-%d.city" % [OS.get_process_id(), Time.get_ticks_usec()]
	var saved: bool = SaveLoad.save_to_file(world, path)
	assert_fn.call(saved, "The sample city saves through the normal save format")
	if not saved:
		return
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	assert_fn.call(loaded != null, "The sample city loads from disk")
	if loaded == null:
		return
	assert_fn.call(loaded.city_name == Builder.CITY_NAME and loaded.demand_model.pop_total == world.demand_model.pop_total
		and loaded.terrain.heights == world.terrain.heights and loaded.wide.plot_id == plot,
		"Loading preserves the name, population, terrain and plot")
	loaded.tick(360)
	assert_fn.call(loaded.month_count == world.month_count + 12 and loaded.demand_model.pop_total > 0
		and loaded.funds > 0 and not loaded.budget.bankruptcy_triggered,
		"The loaded sample advances one year with %d people and $%d" % [loaded.demand_model.pop_total, loaded.funds])
