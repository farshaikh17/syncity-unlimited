class_name TestFault4LowDensityHomes
extends RefCounted
## Reproduce Playtest 2 Fault 4: Low density homes - zone 3 tiles, only 1 builds (Low growth speed).
static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.options.growth = 0  # Low
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(36, 10), "street")
	world.command_bus.place_service(Vector2i(2, 10), "wind_turbine")
	for px: int in range(3, 37):
		world.command_bus.place_service(Vector2i(px, 10), "power_line")
	# Zone 3 low-density residential tiles (RESIDENTIAL_LOW = 1).
	world.command_bus.zone_area(Rect2i(6, 11, 3, 1), Zones.Type.RESIDENTIAL_LOW)
	world.tick(30)  # 1 month
	var homes: int = 0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("zone_cat", -1)) == Zones.Category.RESIDENTIAL:
			homes += 1
	assert_fn.call(homes > 1, "Fault 4: 3 low-density lots zoned but only %d home built in the first month" % homes)
