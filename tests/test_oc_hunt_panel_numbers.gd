class_name TestOcHuntPanelNumbers
extends RefCounted
## Fault hunt: numbers shown in panels match the city's real numbers.
## The stats used by panels must equal the underlying simulation state.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 40000
	world.milestones.unlock_all()
	var mid: int = 32
	world.command_bus.place_road(Vector2i(mid - 10, mid), Vector2i(mid + 10, mid), "road")
	world.command_bus.zone_area(Rect2i(mid - 8, mid + 1, 16, 3), Zones.Type.RESIDENTIAL_LOW)
	world.tick(30)

	assert_fn.call(world.wide.stat(world, "population") == world.demand_model.pop_total, "HuntPanelNumbers: population stat matches pop_total")
	assert_fn.call(world.wide.stat(world, "funds") == world.funds, "HuntPanelNumbers: funds stat matches world.funds")
	assert_fn.call(world.wide.stat(world, "buildings") == world.buildings.size(), "HuntPanelNumbers: buildings stat matches building count")
	assert_fn.call(world.wide.stat(world, "years") == world.month_count / 12, "HuntPanelNumbers: years stat matches month_count")
