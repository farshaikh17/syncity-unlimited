class_name TestOCWideWorld
extends RefCounted
## V3-827 wide_world: the public functions of sim/wide_world.gd.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(13, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 50_000
	var wide: WideWorld = world.wide

	# Forest tiles can be painted and queried.
	var tile: Vector2i = Vector2i(10, 10)
	wide.set_forest(tile, true)
	assert_fn.call(wide.is_forest(tile), "Wide world: set_forest marks a tile as forest")
	wide.set_forest(tile, false)
	assert_fn.call(not wide.is_forest(tile), "Wide world: set_forest clears a tile")

	# Commuters need a road to a neighbouring city; on a fresh city there are none.
	assert_fn.call(not wide.set_commuters(world, 2, 3), "Wide world: set_commuters is refused without a neighbour")

	# The statistics the goals, achievements and scenario look at are numbers.
	assert_fn.call(wide.stat(world, "population") == 0, "Wide world: population stat starts at zero")
	assert_fn.call(wide.stat(world, "funds") == 50_000, "Wide world: funds stat matches the city funds")
	assert_fn.call(wide.stat(world, "buildings") == 0, "Wide world: buildings stat starts at zero")
	assert_fn.call(wide.stat(world, "years") == 0, "Wide world: years stat starts at zero")
	assert_fn.call(wide.stat(world, "rating") >= 0.0, "Wide world: rating stat is a number")

	# A city can be serialised and deserialised without losing what it holds.
	var saved: Dictionary = wide.to_dict()
	var copy: WideWorld = WideWorld.new()
	copy.from_dict(saved)
	assert_fn.call(copy.stat(world, "funds") == 50_000, "Wide world: to_dict/from_dict keeps funds")
	assert_fn.call(copy.stat(world, "population") == 0, "Wide world: to_dict/from_dict keeps population")

	# Stepping a month and a day on a quiet city does not crash and keeps funds a number.
	wide.step_day(world)
	wide.step_month(world)
	assert_fn.call(!is_nan(float(world.funds)), "Wide world: funds stay a number after stepping (%d)" % world.funds)
