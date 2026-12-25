class_name TestOcHuntSaveLoadEverySystem
extends RefCounted
## Fault hunt: saving and loading every system.
## A city using roads, zones, power, water and loans must round-trip through
## save/load with its full state intact.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(15, 80, 80)
	world.terrain.heights.fill(2.0)
	world.funds = 120000
	world.milestones.unlock_all()
	var mid: int = 40
	world.command_bus.place_road(Vector2i(mid - 15, mid), Vector2i(mid + 15, mid), "road")
	world.command_bus.zone_area(Rect2i(mid - 12, mid + 1, 24, 3), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(mid - 12, mid - 3, 12, 2), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.place_service(Vector2i(mid - 10, mid + 8), "coal_plant")
	world.command_bus.place_service(Vector2i(mid + 2, mid + 8), "water_tower")
	assert_fn.call(world.command_bus.take_loan(25000), "HuntSaveLoadEverySystem: loan taken")
	world.tick(30)

	var path: String = "user://test_oc_hunt_save_load_every_system.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "HuntSaveLoadEverySystem: city saved")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "HuntSaveLoadEverySystem: city loaded")
	if loaded != null:
		assert_fn.call(loaded.state_hash() == world.state_hash(), "HuntSaveLoadEverySystem: full state hash matches after load")
		assert_fn.call(loaded.funds == world.funds, "HuntSaveLoadEverySystem: funds match after load")
		assert_fn.call(loaded.buildings.size() == world.buildings.size(), "HuntSaveLoadEverySystem: building count matches after load")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
