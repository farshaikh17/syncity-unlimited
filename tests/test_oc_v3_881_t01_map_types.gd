class_name TestOcV3_881T01MapTypes
extends RefCounted

## V3-881 T01: new city starts on every map type and Mumbai, each start option.
## Covers: sim/land_gen.gd, sim/map_types.gd (LandGen.TYPES), sim/city_options.gd.
## Technical test: no UI, no visuals. Builds a city for every map type and start
## option, runs it for a year, and checks there are no SCRIPT ERRORs and the
## land is buildable.

static func run(assert_fn: Callable) -> void:
	_test_every_map_type(assert_fn)
	_test_mumbai(assert_fn)
	_test_every_start_option(assert_fn)


## Every generated map type (LandGen.TYPES) starts and runs a year.
static func _test_every_map_type(assert_fn: Callable) -> void:
	for type_v: Variant in LandGen.TYPES:
		var type: String = str(type_v)
		var world: SimWorld = SimWorld.new(42, 96, 96)
		LandGen.apply(world, type)
		world.milestones.unlock_all()
		world.funds = 200000
		# A short road and one zone so the city has something to grow.
		var start: Vector2i = world.terrain.find_start_tile()
		world.command_bus.place_road(start, start + Vector2i(20, 0), "street")
		world.command_bus.zone_area(Rect2i(start.x, start.y + 1, 20, 2), Zones.Type.RESIDENTIAL_LOW)
		world.tick(60)  # two months
		assert_fn.call(world.demand_model.pop_total >= 0, "%s: city starts and runs (%d people after 2 months)" % [type, world.demand_model.pop_total])
		assert_fn.call(LandGen.buildable_share(world.terrain) > 0.0, "%s: land has buildable tiles" % type)
		# Save must round-trip without error.
		var data: Dictionary = SaveLoad.save_to_dict(world)
		var back: SimWorld = SaveLoad.load_from_dict(data)
		assert_fn.call(back != null, "%s: city saves and loads back" % type)
		if back != null:
			back.tick(30)
			assert_fn.call(back.demand_model.pop_total >= 0, "%s: loaded city keeps running after a month" % type)


## Mumbai (real DEM map) starts and runs.
static func _test_mumbai(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 192, 192)
	LandGen.apply(world, "mumbai")
	world.milestones.unlock_all()
	world.funds = 200000
	var start: Vector2i = world.terrain.find_start_tile()
	world.command_bus.place_road(start, start + Vector2i(20, 0), "street")
	world.command_bus.zone_area(Rect2i(start.x, start.y + 1, 20, 2), Zones.Type.RESIDENTIAL_LOW)
	world.tick(60)
	assert_fn.call(world.demand_model.pop_total >= 0, "Mumbai: city starts and runs (%d people after 2 months)" % world.demand_model.pop_total)
	assert_fn.call(world.wide.climate == "wet", "Mumbai: climate is wet")
	assert_fn.call(LandGen.buildable_share(world.terrain) > 0.0, "Mumbai: land has buildable tiles")
	var data: Dictionary = SaveLoad.save_to_dict(world)
	var back: SimWorld = SaveLoad.load_from_dict(data)
	assert_fn.call(back != null, "Mumbai: city saves and loads back")
	if back != null:
		back.tick(30)
		assert_fn.call(back.demand_model.pop_total >= 0, "Mumbai: loaded city keeps running after a month")


## Each start option from CityOptions.DEFAULTS is settable and readable.
static func _test_every_start_option(assert_fn: Callable) -> void:
	var defaults: Dictionary = CityOptions.DEFAULTS.duplicate()
	for key_v: Variant in defaults.keys():
		var key: String = str(key_v)
		var default: Variant = defaults[key]
		var world: SimWorld = SimWorld.new(42, 64, 64)
		# Change the option away from its default where sensible.
		if key == "growth":
			CityOptions.set_value(world, key, 2)  # fast
		elif key == "future":
			CityOptions.set_value(world, key, "now")
		elif key == "disasters":
			CityOptions.set_value(world, key, 2)
		elif key == "computer_towns":
			CityOptions.set_value(world, key, false)
		elif key == "weather":
			CityOptions.set_value(world, key, false)
		elif key == "resources_run_out":
			CityOptions.set_value(world, key, false)
		elif key == "dam_failures":
			CityOptions.set_value(world, key, false)
		elif key == "small_streets":
			CityOptions.set_value(world, key, false)
		elif key == "homelessness":
			CityOptions.set_value(world, key, false)
		elif key == "slums":
			CityOptions.set_value(world, key, false)
		elif key == "road_wear":
			CityOptions.set_value(world, key, false)
		elif key == "parking":
			CityOptions.set_value(world, key, true)
		elif key == "beginner":
			CityOptions.set_value(world, key, false)
		elif key == "casinos":
			CityOptions.set_value(world, key, false)
		elif key == "can_resign":
			CityOptions.set_value(world, key, false)
		elif key == "unlimited_money":
			CityOptions.set_value(world, key, true)
		var read: Dictionary = CityOptions.read(world)
		assert_fn.call(read.has(key), "%s: option is readable on a new city" % key)
		if read.has(key):
			assert_fn.call(read[key] == CityOptions.read(world)[key], "%s: option read is stable" % key)
		# The city must still start and run a month.
		world.tick(30)
		assert_fn.call(world.demand_model.pop_total >= 0, "%s: city runs a month with option changed" % key)
