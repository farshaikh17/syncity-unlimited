class_name TestOcHuntSaveLoad
extends RefCounted
## Fault hunt: saving and loading every system must preserve the city exactly.
## If a system is not saved or restored, that is the fault.

static func run(assert_fn: Callable) -> void:
	_save_load_preserves_city(assert_fn)

static func _save_load_preserves_city(assert_fn: Callable) -> void:
	var world: SimWorld = ShowcaseBuilder.build_showcase_world()
	var before_funds: int = world.funds
	var before_month: int = world.month_count
	var before_buildings: int = world.buildings.size()
	var before_services: int = world.services.service_buildings.size()
	var before_utilities: int = world.utilities.utility_buildings.size()
	var path: String = "user://hunt_save_load.sav"
	var ok: bool = SaveLoad.save_to_file(world, path)
	assert_fn.call(ok, "Hunt save load: saving the city succeeds")
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Hunt save load: loading the city succeeds")
	if loaded == null:
		return
	assert_fn.call(loaded.funds == before_funds, "Hunt save load: funds preserved")
	assert_fn.call(loaded.month_count == before_month, "Hunt save load: month preserved")
	assert_fn.call(loaded.buildings.size() == before_buildings, "Hunt save load: buildings preserved")
	assert_fn.call(loaded.services.service_buildings.size() == before_services, "Hunt save load: services preserved")
	assert_fn.call(loaded.utilities.utility_buildings.size() == before_utilities, "Hunt save load: utilities preserved")
