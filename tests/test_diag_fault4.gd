class_name TestDiagFault4
extends RefCounted
static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.options.growth = 0  # Low
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(36, 10), "street")
	world.command_bus.place_service(Vector2i(2, 10), "wind_turbine")
	for px: int in range(3, 37):
		world.command_bus.place_service(Vector2i(px, 10), "power_line")
	world.command_bus.zone_area(Rect2i(6, 11, 3, 1), Zones.Type.RESIDENTIAL_LOW)
	# Count empty residential lots right after zoning.
	var empty_res: int = 0
	var total_lots: int = 0
	for lid_v: Variant in world.lot_subdivider.lots.keys():
		var lot: Dictionary = world.lot_subdivider.lots[lid_v] as Dictionary
		total_lots += 1
		if int(lot.get("building_id", -1)) < 0 and Zones.category_of(int(lot["zone_type"])) == Zones.Category.RESIDENTIAL:
			empty_res += 1
	print("DIAG4 total_lots=%d empty_residential_lots=%d" % [total_lots, empty_res])
	world.tick(30)
	var homes = 0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("zone_cat", -1)) == Zones.Category.RESIDENTIAL:
			homes += 1
	print("DIAG4 homes_after_1_month=%d" % homes)
