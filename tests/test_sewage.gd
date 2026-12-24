class_name TestSewage
extends RefCounted
## Tests for V3-602 sewage: the utility definitions, the sewage accounting, and the over-capacity warning.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var util: UtilitiesSystem = world.utilities
	var civics: CivicsSystem = world.civics

	# data/utilities.json defines a 3x3 sewage treatment plant and a 1x1 sewage outlet.
	assert_fn.call(util.has_def("sewage_plant"), "Sewage: utilities.json defines a sewage treatment plant")
	assert_fn.call(util.has_def("sewage_outlet"), "Sewage: utilities.json defines a sewage outlet")
	var plant: Dictionary = util.get_def("sewage_plant")
	var outlet: Dictionary = util.get_def("sewage_outlet")
	assert_fn.call(int((plant.get("size", [0, 0]) as Array)[0]) == 3 and int((plant.get("size", [0, 0]) as Array)[1]) == 3, "Sewage: the treatment plant is 3 by 3 tiles")
	assert_fn.call(bool(plant.get("cleans_sewage", false)), "Sewage: the treatment plant cleans sewage")
	assert_fn.call(int((outlet.get("size", [0, 0]) as Array)[0]) == 1 and int((outlet.get("size", [0, 0]) as Array)[1]) == 1, "Sewage: the outlet is 1 by 1 tile")
	assert_fn.call(bool(outlet.get("pollutes_water", false)), "Sewage: the outlet pollutes water")

	# A fresh city makes no sewage, has no treatment capacity, and is exempt from the warning.
	assert_fn.call(civics.sewage_made == 0.0, "Sewage: a fresh city makes no sewage")
	assert_fn.call(civics.sewage_capacity == 0.0, "Sewage: a fresh city has no treatment capacity")
	assert_fn.call(civics.sewage_warning == false, "Sewage: a fresh city has no sewage warning")

	# _step_dirty_water runs without crashing and keeps dirty water in range.
	civics._step_dirty_water(world, 0.0)
	assert_fn.call(civics.dirty_water >= 0.0 and civics.dirty_water <= 1.0, "Sewage: dirty water stays in 0..1")
	assert_fn.call(civics.sewage_made >= 0.0, "Sewage: sewage made is not negative")

	# An occupied building makes sewage in the units of water it uses.
	world.buildings[1] = {
		"id": 1,
		"zone_cat": Zones.Category.RESIDENTIAL,
		"abandoned": false,
		"residents": 100,
		"water_use": 500,
		"origin": Vector2i(5, 5),
	}
	civics._step_dirty_water(world, 3000.0)
	assert_fn.call(civics.sewage_made == 500.0, "Sewage: a building makes sewage equal to its water use")
	# Above the small-town exemption with no treatment plant, the warning is on.
	assert_fn.call(civics.sewage_warning == true, "Sewage: over capacity with no plant raises the warning")

	# A sewage treatment plant adds shared treatment capacity.
	world.utilities.utility_buildings[1] = {
		"def_id": "sewage_plant",
		"kind": "treatment",
		"origin": Vector2i(0, 0),
		"size": Vector2i(3, 3),
	}
	civics._step_dirty_water(world, 3000.0)
	assert_fn.call(civics.sewage_capacity == 1600.0, "Sewage: one plant gives 1,600 capacity")
	assert_fn.call(civics.sewage_warning == false, "Sewage: enough capacity clears the warning")

	# Over capacity again raises the warning.
	world.buildings[1]["water_use"] = 2000
	civics._step_dirty_water(world, 3000.0)
	assert_fn.call(civics.sewage_warning == true, "Sewage: over capacity raises the warning again")
