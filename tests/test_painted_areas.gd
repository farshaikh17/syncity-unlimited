class_name TestPaintedAreas
extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(12.0)
	world.funds = 300000
	world.milestones.unlock_all()
	var districts: DistrictsSystem = world.wide.districts
	var id: int = districts.create("Test area")
	districts.paint(Rect2i(10, 10, 25, 15), id)
	check.call(districts.districts[id]["kind"] == "ordinary", "A new painted district is ordinary")
	for kind: String in ["campus", "park", "industry"]:
		districts.set_kind(id, kind)
		districts.update_areas(world)
		check.call(districts.active_kinds.is_empty(), "Empty %s has no effect" % kind)

	districts.set_kind(id, "campus")
	check.call(world.command_bus.place_service(Vector2i(12, 12), "elementary_school"), "A campus can contain a school")
	districts.update_areas(world)
	check.call(districts.area_bonus(id, "campus", "campus_education") > 0.0, "A school activates the education bonus")
	districts.set_kind(id, "park")
	districts.update_areas(world)
	check.call(districts.area_bonus(id, "campus", "campus_education") == 0.0 and districts.park_attraction() == 0.0,
		"Changing kind removes the education bonus and an empty park area attracts nobody")
	check.call(world.command_bus.place_service(Vector2i(17, 12), "park"), "A park can be built inside")
	districts.update_areas(world)
	check.call(districts.area_bonus(id, "park", "park_land_value") > 0.0 and districts.park_attraction() > 0.0,
		"An active park area raises local land value and city attraction")

	districts.set_kind(id, "industry")
	world.deposits.paint("coal", Vector2i(21, 13), 5, 200.0)
	check.call(world.command_bus.place_service(Vector2i(21, 13), "coal_mine"), "The industry area has a mine")
	districts.update_areas(world)
	check.call(not districts.active_kinds.has(id), "The mine alone does not activate an industry area")
	check.call(world.command_bus.place_service(Vector2i(27, 13), "steel_mill"), "A processor can be built in the district")
	districts.update_areas(world)
	var boosted: float = world.deposits._district_production(world, Vector2i(27, 13))
	check.call(boosted > 1.0 and world.deposits._district_production(world, Vector2i(37, 13)) == 1.0,
		"The processor gets a capacity boost only inside the industry area")

	var saved: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	var loaded: DistrictsSystem = saved.wide.districts
	loaded.update_areas(saved)
	check.call(loaded.districts[id]["kind"] == "industry" and loaded.active_kinds.get(id, "") == "industry",
		"Saving restores the area and its active buildings")
	loaded.remove(id)
	loaded.update_areas(saved)
	check.call(loaded.active_kinds.is_empty(), "Removing a district clears its production boost")

	var data: Dictionary = districts.to_dict()
	data["districts"][id].erase("kind")
	var old: DistrictsSystem = DistrictsSystem.new(world.width, world.height)
	old.from_dict(data)
	check.call(old.districts[id]["kind"] == "ordinary", "Old painted districts without kinds stay ordinary")
