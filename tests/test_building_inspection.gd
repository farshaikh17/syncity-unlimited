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
