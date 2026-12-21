class_name TestSimWorld
extends RefCounted
## Unit tests for Tuning, Zones, CommandBus, SimWorld ticks, and 360-tick determinism.


static func run(assert_fn: Callable) -> void:
	_test_tuning_and_zones(assert_fn)
	_test_command_bus(assert_fn)
	_test_determinism_360_ticks(assert_fn)


static func _test_tuning_and_zones(assert_fn: Callable) -> void:
	var cfg: Dictionary = Tuning.load_from_file()
	assert_fn.call(not cfg.is_empty(), "Tuning loads data/tuning.json")
	var map_cfg: Dictionary = cfg.get("map", {}) as Dictionary
	assert_fn.call(int(map_cfg.get("default_width", 0)) == 256, "Tuning default_width is 256")
	assert_fn.call(Zones.category_of(Zones.Type.COMMERCIAL_HIGH) == Zones.Category.COMMERCIAL, "Zones category_of resolves commercial")
	assert_fn.call(Zones.density_of(Zones.Type.INDUSTRIAL_MEDIUM) == Zones.Density.MEDIUM, "Zones density_of resolves medium")


static func _test_command_bus(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 16, 16)
	var dispatched_count: Array[int] = [0]
	world.command_bus.command_dispatched.connect(func(_cmd: Dictionary) -> void: dispatched_count[0] += 1)
	var ok_zone: bool = world.command_bus.zone_area(Rect2i(2, 2, 3, 2), Zones.Type.RESIDENTIAL_LOW)
	assert_fn.call(ok_zone, "CommandBus.zone_area succeeds on valid rect")
	assert_fn.call(int(world.zone_layer.get_value(4, 3)) == Zones.Type.RESIDENTIAL_LOW, "zone_area updates zone_layer")
	var ok_bulldoze: bool = world.command_bus.bulldoze(Rect2i(2, 2, 1, 1))
	assert_fn.call(ok_bulldoze and int(world.zone_layer.get_value(2, 2)) == Zones.Type.NONE, "CommandBus.bulldoze clears tile")
	assert_fn.call(dispatched_count[0] == 2, "CommandBus records and emits dispatched commands")


static func _test_determinism_360_ticks(assert_fn: Callable) -> void:
	var world_a: SimWorld = SimWorld.new(42, 32, 32)
	var world_b: SimWorld = SimWorld.new(42, 32, 32)
	var world_diff_seed: SimWorld = SimWorld.new(99, 32, 32)

	var months_a: Array[int] = []
	world_a.month_passed.connect(func(m: int, _t: int) -> void: months_a.append(m))

	world_a.command_bus.zone_area(Rect2i(1, 1, 4, 4), Zones.Type.INDUSTRIAL_LOW)
	world_b.command_bus.zone_area(Rect2i(1, 1, 4, 4), Zones.Type.INDUSTRIAL_LOW)
	world_diff_seed.command_bus.zone_area(Rect2i(1, 1, 4, 4), Zones.Type.INDUSTRIAL_LOW)

	world_a.tick(360)
	world_b.tick(360)
	world_diff_seed.tick(360)

	assert_fn.call(months_a.size() == 12, "360 ticks emits 12 month_passed signals")
	assert_fn.call(world_a.state_hash() == world_b.state_hash(), "Determinism: 360 ticks x2 with same seed gives identical state_hash")
	assert_fn.call(world_a.state_hash() != world_diff_seed.state_hash(), "Different seed produces different state_hash")
