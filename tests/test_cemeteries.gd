class_name TestCemeteries
extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 32, 32)
	world.funds = 100000
	world.terrain.heights.fill(12.0)
	world.milestones.unlock_all()
	world.services.collect_deaths(30, 999)
	check.call(not world.services.burial_shortage, "Small towns are exempt")
	world.services.collect_deaths(30, 3000)
	check.call(world.services.burial_shortage, "A large city with deaths and no facilities needs burial places")
	var cemetery: Vector2i = Vector2i(10, 10)
	check.call(world.command_bus.place_service(cemetery, "cemetery"), "A cemetery can be built")
	world.services.collect_deaths(815, 3000)
	check.call(world.services.burial_shortage and int(Extensions.building_at(world, cemetery).get("buried", 0)) == 800,
		"The site fills at its own burial limit and reports the shortage")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	check.call(int(Extensions.building_at(loaded, cemetery).get("buried", 0)) == 800, "The filled graves are saved")
	check.call(loaded.command_bus.place_service(Vector2i(16, 10), "crematorium"), "A crematorium can be built")
	for month: int in range(3):
		loaded.services.collect_deaths(900, 3000)
		check.call(not loaded.services.burial_shortage, "Cremation capacity renews each month")

	var second: Vector2i = Vector2i(21, 10)
	check.call(loaded.command_bus.place_service(second, "cemetery"), "A second cemetery adds a separate burial site")
	loaded.services.collect_deaths(1201, 3000)
	check.call(int(Extensions.building_at(loaded, second).get("buried", 0)) == 1,
		"Cemeteries receive only the deaths above monthly cremation capacity")
	loaded.services.collect_deaths(800, 3000)
	check.call(int(Extensions.building_at(loaded, second).get("buried", 0)) == 1 and not loaded.services.burial_shortage,
		"Cremation capacity renews without using the cemetery's remaining graves")
