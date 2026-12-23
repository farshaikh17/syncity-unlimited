class_name TestMovingOut
extends RefCounted
## High taxes empty part of the city and never all of it, people come back when taxes fall, and normal taxes change nothing.


static func run(assert_fn: Callable) -> void:
	_test_pressure(assert_fn)
	_test_town(assert_fn)


static func _test_pressure(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 32, 32)
	var homes: int = Zones.Category.RESIDENTIAL
	world.civics.rating = 55.0
	assert_fn.call(MovingOut.pressure(world, homes, 9.0) == 0.0 and MovingOut.pressure(world, homes, 10.0) == 0.0, "Normal taxes drive nobody away")
	assert_fn.call(MovingOut.pressure(world, homes, 20.0) > MovingOut.pressure(world, homes, 14.0) and MovingOut.pressure(world, homes, 14.0) > 0.0, "Higher taxes drive more people away")
	world.civics.rating = 0.0
	assert_fn.call(MovingOut.pressure(world, homes, 9.0) > 0.0, "A hated mayor drives people away")
	assert_fn.call(MovingOut.pressure(world, Zones.Category.INDUSTRIAL, 9.0) == 0.0, "Companies don't care about the mayor's popularity")
	assert_fn.call(MovingOut.pressure(world, homes, 20.0) <= 0.5, "At most half of the homes empty")
	world.demand_model.force_high = true
	assert_fn.call(MovingOut.pressure(world, homes, 20.0) == 0.0, "The endless demand cheat keeps everybody")
	var early: int = 0
	for y: int in range(100):
		for x: int in range(100):
			if MovingOut.patience(Vector2i(x, y)) < 0.3:
				early += 1
	assert_fn.call(absi(early - 3000) < 400, "Patience is spread evenly over the map (%d of 10000 below 0.3)" % early)


static func _set_all_taxes(world: SimWorld, pct: float) -> void:
	for cat: int in [Zones.Category.RESIDENTIAL, Zones.Category.COMMERCIAL, Zones.Category.INDUSTRIAL]:
		for tier: int in range(1, 4):
			world.command_bus.set_tax_rate(cat, tier, pct)


static func _test_town(assert_fn: Callable) -> void:
	var world: SimWorld = TestGrowthBalance._town()
	world.tick(30 * 24)
	var before: int = world.demand_model.pop_total
	_set_all_taxes(world, 20.0)
	world.tick(30 * 24)
	var taxed: int = world.demand_model.pop_total
	assert_fn.call(taxed < before * 85 / 100 and taxed > before * 40 / 100, "20%% taxes empty part of the town, not all of it (%d, then %d)" % [before, taxed])
	_set_all_taxes(world, 9.0)
	world.tick(30 * 24)
	var after: int = world.demand_model.pop_total
	assert_fn.call(after > before * 90 / 100, "People come back when taxes are normal again (%d)" % after)
