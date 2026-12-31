class_name TestBuildingInspection
extends RefCounted
## Unit tests for building inspection info and floating problem icon counts.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(10, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(2, 5)
	var bid: int = world.spawn_building(int(lot["id"]), world.building_registry.get_def("res_m_t1_1x1"))
	world.buildings[bid]["has_power"] = false
	world.buildings[bid]["has_water"] = false
	world.buildings[bid]["unemployed_ratio"] = 1.0

	var info: Dictionary = world.get_building_inspection(2, 5)
	var probs: Array[String] = info["problems"] as Array[String]
	assert_fn.call(probs.has("No Power") and probs.has("No Water") and probs.has("No Jobs"), "Inspection lists No Power, No Water, No Jobs problems")

	var icons: ProblemIcons = ProblemIcons.new()
	icons.setup(world)
	assert_fn.call(icons.get_icon_count() == 1, "ProblemIcons shows 1 floating icon for building with problems")

	world.buildings[bid]["has_power"] = true
	world.buildings[bid]["has_water"] = true
	world.buildings[bid]["unemployed_ratio"] = 0.0
	icons.rebuild()
	assert_fn.call(icons.get_icon_count() == 0, "ProblemIcons clears when problems are resolved")
	icons.free()

	var home: Dictionary = world.buildings[bid]
	var facts: Dictionary = {}
	for row: Dictionary in Query.at(world, Vector2i(2, 5))["rows"]:
		facts[row["label"]] = row["value"]
	assert_fn.call(facts.get("Growth level", "") == str(home["stage"]), "The private building shows its actual growth stage")
	assert_fn.call(facts.get("Resident workforce", "") == str(world.aging.workers_at(home, world.tuning)), "Home workforce comes from the age simulation")
	assert_fn.call(str(facts.get("City build / upkeep", "")).contains("no direct city cost"), "Private development is not shown as a city expense")

	# Every public definition has the same essentials, including plants with early-return output details.
	for definitions: Dictionary in [world.utilities.defs, world.services.defs]:
		for def: Dictionary in definitions.values():
			var report: String = "\n".join(BuildingInfoPanel.public_summary(world, def, {}))
			var price: int = int(def.get("cost", 0)) + world.deposits.materials_bill(world, def)
			assert_fn.call(report.contains(UiTheme.money(price)) and report.contains("Monthly upkeep") and report.contains("Workers on site") and not report.begins_with("\n"), "Public facts exist for %s" % def["id"])
	var station: Dictionary = world.services.get_def("fire_station")
	var improved: String = "\n".join(BuildingInfoPanel.public_summary(world, station, {"upkeep": 145, "extensions": [{}]}))
	assert_fn.call(improved.contains(UiTheme.money(145)) and improved.contains("Upgrades added: 1"), "Public facts use current upkeep and purchased upgrades")
	var campus: Dictionary = world.services.get_def("mind_campus")
	var project: String = "\n".join(BuildingInfoPanel.public_summary(world, campus, {"unfinished": true, "stage": 1, "months_left": 7, "upkeep": 0}))
	assert_fn.call(project.contains("1 of 3 stages") and project.contains("7 months left") and project.contains("not open yet"), "Unfinished landmarks explain their actual construction state")
