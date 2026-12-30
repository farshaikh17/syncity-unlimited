class_name TestConstructionAnimation
extends RefCounted
## Construction animation: scaffolding rises as a building is built, then
## comes down when construction finishes and the finished building is there.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 256, 256)
	world.terrain.heights.fill(2.0)
	world.funds = 1_000_000
	world.milestones.unlock_all()
	var view: BuildingView = BuildingView.new()
	view.setup(world)

	# Manually register a building under construction at a known tick
	var bid: int = 42
	world.buildings[bid] = {
		"id": bid,
		"origin": Vector2i(10, 10),
		"size": Vector2i(2, 2),
		"height_m": 12.0,
		"zone_cat": Zones.Category.RESIDENTIAL,
	}
	world.tile_to_building[10 * 256 + 10] = bid
	world.tile_to_building[10 * 256 + 11] = bid
	world.tile_to_building[11 * 256 + 10] = bid
	world.tile_to_building[11 * 256 + 11] = bid
	world.building_added.emit(bid)

	# Building should be registered for construction
	assert_fn.call(view._construction_end_day.has(bid), "Building starts under construction")
	var end_day: int = int(view._construction_end_day[bid])
	assert_fn.call(end_day > world.tick_count, "Construction end day is in the future")
	var start_day: int = end_day - BuildingView.CONSTRUCTION_DAYS
	assert_fn.call(start_day <= world.tick_count, "Construction started no later than now")

	# Scaffolding is present through the construction period
	world.tick_count = start_day
	view._on_tick_passed(world.tick_count)
	assert_fn.call(view._construction_end_day.has(bid), "Building under construction at start of construction")

	world.tick_count = start_day + BuildingView.CONSTRUCTION_DAYS / 2
	view._on_tick_passed(world.tick_count)
	assert_fn.call(view._construction_end_day.has(bid), "Scaffolding present halfway through construction")

	# Advance to one tick before completion: scaffolding should still be up
	world.tick_count = end_day - 1
	view._on_tick_passed(world.tick_count)
	assert_fn.call(view._construction_end_day.has(bid), "Scaffolding still present one tick before completion")

	# Advance to completion: scaffolding comes down and the finished building is there
	world.tick_count = end_day
	view._on_tick_passed(world.tick_count)
	assert_fn.call(not view._construction_end_day.has(bid), "Scaffolding removed when construction finishes")
	view.free()
