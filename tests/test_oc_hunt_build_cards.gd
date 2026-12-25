class_name TestOcHuntBuildCards
extends RefCounted
## Fault hunt: every build card can be unlocked and placed.
## With milestones unlocked, basic build cards (road, zone, power, water) can be placed.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(4, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 200000
	world.milestones.unlock_all()

	var mid: int = 32
	# Road card can be placed.
	assert_fn.call(world.command_bus.place_road(Vector2i(mid - 10, mid), Vector2i(mid + 10, mid), "street"), "HuntBuildCards: street road card placed")
	# Zone card can be placed.
	assert_fn.call(world.command_bus.zone_area(Rect2i(mid - 8, mid + 1, 16, 3), Zones.Type.RESIDENTIAL_LOW), "HuntBuildCards: residential zone card placed")
	# Power card can be placed.
	assert_fn.call(world.command_bus.place_service(Vector2i(mid - 8, mid + 8), "coal_plant"), "HuntBuildCards: coal plant card placed")
	# Water card can be placed.
	assert_fn.call(world.command_bus.place_service(Vector2i(mid + 2, mid + 8), "water_tower"), "HuntBuildCards: water tower card placed")
