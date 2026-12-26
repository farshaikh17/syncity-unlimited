extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(31, 48, 32)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	var width_added: int = RegionLand.CELL_TILES
	var funds: int = width_added * world.height * 3
	world.funds = funds - 1
	check.call(MapGrowth.price(world, "west") == funds and MapGrowth.price(world, "north") == width_added * world.width * 3,
		"Expansion costs depend on the length of the selected edge")
	check.call(MapGrowth.why_not(world, "west", null).contains("enough money"), "A one-dollar shortfall prevents buying land")
	world.funds = funds
	check.call(MapGrowth.why_not(world, "west", null).is_empty(), "The exact quote unlocks the purchase")
	check.call(not MapGrowth.why_not(world, "elsewhere", null).is_empty(), "An invalid edge cannot be bought")
	world.command_bus.place_road(Vector2i(0, 10), Vector2i(31, 10), "road")
	var old_tile: Vector2i = Vector2i(14, 13)
	var district: int = world.wide.districts.create("Westfield")
	world.wide.districts.paint(Rect2i(old_tile, Vector2i(2, 3)), district)
	world.deposits.paint("coal", old_tile, 0, 255.0)
	var grown: SimWorld = MapGrowth.grow(world, "west")
	var moved: Vector2i = old_tile + Vector2i(width_added, 0)
	check.call(grown.width == world.width + width_added and grown.height == 32, "Westward growth adds only the horizontal strip")
	check.call(grown.road_graph.get_road_type(Vector2i(0, 10)) == "road", "The road keeps its type where it meets the new boundary")
	check.call(grown.wide.districts.district_at(moved) == district and grown.wide.districts.district_at(old_tile) != district,
		"The painted district moves with the city instead of staying at the old coordinates")
	check.call(is_equal_approx(grown.deposits.amount("coal", moved), world.deposits.amount("coal", old_tile)),
		"The painted deposit stays with the same piece of land")
