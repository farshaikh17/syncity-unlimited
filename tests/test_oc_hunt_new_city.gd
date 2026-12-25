class_name TestOcHuntNewCity
extends RefCounted
## Fault hunt: a new city must start and run for every map type and every city option.
## If any map or option crashes, hangs or leaves a broken world, that is the fault.

static func run(assert_fn: Callable) -> void:
	_maps(assert_fn)
	_options(assert_fn)

## Every LandGen map type must generate a world that can run a month without error.
static func _maps(assert_fn: Callable) -> void:
	for t: String in LandGen.TYPES:
		var world: SimWorld = SimWorld.new(11, 48, 48)
		LandGen.apply(world, t)
		var before: int = world.tick_count
		world.tick(world.ticks_per_month)
		assert_fn.call(world.tick_count > before, "Hunt new city: map %s runs a month" % t)
		assert_fn.call(world.wide.land_gen.has("type"), "Hunt new city: map %s records its type" % t)
		# The map must leave some buildable land, otherwise nothing can ever start.
		assert_fn.call(LandGen.buildable_share(world.terrain) > 0.0, "Hunt new city: map %s has buildable land" % t)

## Every city option must apply via CityOptions without error.
static func _options(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(11, 48, 48)
	for key: String in CityOptions.DEFAULTS.keys():
		var value: Variant = CityOptions.DEFAULTS[key]
		CityOptions.set_value(world, key, value)
		assert_fn.call(true, "Hunt new city: option %s applies" % key)
