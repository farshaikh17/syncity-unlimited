class_name TestZoneNoRoadHint
extends RefCounted
## A new player who zones before building a road is told to build a road, not a power plant.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	assert_fn.call(world.command_bus.zone_area(Rect2i(10, 10, 6, 2), Zones.Type.RESIDENTIAL_LOW), "Homes can be zoned before any road exists")
	var none: Vector2i = world.count_unpowered_zoned_tiles_without_road()
	assert_fn.call(none.x == 12 and none.y == 12, "All 12 zoned tiles are counted as having no road (%s)" % str(none))
	var bar: TopBar = TopBar.new()
	bar.setup(world)
	bar._refresh_power_warning()
	assert_fn.call(bar._power_warning_label.text.contains("no road"), "The warning asks for a road first (%s)" % bar._power_warning_label.text)
	world.command_bus.place_road(Vector2i(8, 12), Vector2i(20, 12), "street")
	var some: Vector2i = world.count_unpowered_zoned_tiles_without_road()
	assert_fn.call(some.y == 0, "With a road beside them the zoned tiles are not roadless (%s)" % str(some))
	bar._refresh_power_warning()
	assert_fn.call(bar._power_warning_label.text.contains("power plant"), "Then the warning asks for power (%s)" % bar._power_warning_label.text)
	bar.free()
