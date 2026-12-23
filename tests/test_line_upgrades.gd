class_name TestLineUpgrades
extends RefCounted
## Upgrading a line: it costs money, the trains get quicker and roomier, the stations reach further, and it is saved.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 900000
	assert_fn.call(world.command_bus.build_transit_line("metro", [Vector2i(5, 10), Vector2i(55, 10)]), "A metro line is built")
	var line: Dictionary = world.transit.lines.values()[0] as Dictionary
	var id: int = int(line["id"])
	var ride: float = float((line["cum"] as Array)[1])
	var upkeep: int = world.transit.upkeep()
	var far: Vector2i = Vector2i(5, 32)
	assert_fn.call(world.transit.nearby(world, far).is_empty(), "A home 22 tiles off is too far to walk")

	var funds: int = world.funds
	var price: int = world.transit.upgrade_cost(line, "speed")
	assert_fn.call(world.command_bus.set_transit_line(id, {"upgrade": "speed"}) and funds - world.funds == price and price > 0, "Faster trains cost what the button says")
	assert_fn.call(float((line["cum"] as Array)[1]) < ride, "The ride is quicker")
	world.command_bus.set_transit_line(id, {"upgrade": "length"})
	world.command_bus.set_transit_line(id, {"upgrade": "station"})
	assert_fn.call(not world.transit.nearby(world, far).is_empty(), "A bigger station draws people from further off")
	assert_fn.call(world.transit.upkeep() > upkeep, "Better things cost more to run")
	world.command_bus.set_transit_line(id, {"upgrade": "speed"})
	assert_fn.call(not world.command_bus.set_transit_line(id, {"upgrade": "speed"}), "Two steps is the most")

	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	var kept: Dictionary = loaded.transit.lines.values()[0] as Dictionary
	assert_fn.call(TransitSystem.upgrade_level(kept, "speed") == 2 and TransitSystem.upgrade_level(kept, "station") == 1, "Upgrades are saved")
