extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(27, 64, 48)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var bus: CommandBus = world.command_bus
	var office: Vector2i = Vector2i(18, 18)
	var factory: Vector2i = Vector2i(38, 18)
	bus.place_road(Vector2i(6, 20), Vector2i(55, 20), "avenue")
	world.buildings[1] = {"origin": office, "size": Vector2i(2, 2), "zone_cat": Zones.Category.COMMERCIAL, "jobs": 100}
	world.buildings[2] = {"origin": factory, "size": Vector2i(2, 2), "zone_cat": Zones.Category.INDUSTRIAL, "jobs": 60}
	CityOptions.set_value(world, "parking", true)
	var parking: Parking = world.parking
	check.call(parking.need == 32.0 and parking.missing == 32.0, "Off-street need subtracts 24 spaces from each business")
	check.call(parking.short_at(office) and parking.short_at(factory), "Each short business is marked in its own area")
	check.call(is_equal_approx(parking.earnings(), 0.94), "Thirty-two missing spaces out of 80 cars reduce earnings by six percent")

	check.call(bus.build_transit_line("bus", [Vector2i(10, 20), Vector2i(18, 20)]), "A bus line is built near the office")
	parking.step(world)
	check.call(parking.need == 7.0 and parking.missing == 7.0, "The bus stop halves office car demand and leaves the distant factory alone")
	var line_id: int = int(world.transit.lines.keys()[0])
	world.transit.lines[line_id]["broken"] = true
	parking.step(world)
	check.call(parking.missing == 32.0, "A broken transit line gives no parking reduction")
	world.buildings[2]["abandoned"] = true
	parking.step(world)
	check.call(parking.need == 26.0 and not parking.short_at(factory), "Abandoned factories do not compete for parking")
	world.road_graph.extras.middle[Vector2i(18, 20)] = "parking"
	parking.step(world)
	check.call(parking.missing == 18.0, "A parking lane tile contributes exactly eight spaces")
	CityOptions.set_value(world, "parking", false)
	check.call(parking.need == 0.0 and parking.missing == 0.0 and parking.earnings() == 1.0, "Turning parking off drops the shortage and its earnings penalty")
