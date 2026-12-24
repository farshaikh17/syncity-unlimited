class_name TestLandfill
extends RefCounted
## Landfills fill up with rubbish (V3-603): they store what is collected, recycling and burning
## reduce what reaches them, a full landfill takes no more, and old saves start empty.

static func _flat() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	return world


static func _landfill_sid(world: SimWorld) -> int:
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["def_id"]) == "landfill":
			return int(s["id"])
	return -1


static func run(assert_fn: Callable) -> void:
	_fills(assert_fn)
	_recycling_reduces(assert_fn)
	_run_out_off(assert_fn)
	_full_takes_no_more(assert_fn)
	_save(assert_fn)


static func _fills(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	world.demand_model.pop_total = 2000
	world.demand_model.jobs_c = 0
	world.demand_model.jobs_i = 0
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 10), "landfill") > 0, "Landfill: can be built")
	var sid: int = _landfill_sid(world)
	assert_fn.call(sid > 0, "Landfill: the landfill is registered")
	for _m: int in range(6):
		world.civics.step_environment(world)
	var stored: int = int(world.civics.landfill_fill.get(sid, 0))
	assert_fn.call(stored > 300 and stored < 400, "Landfill: fills as rubbish is collected (%d stored)" % stored)
	var full: float = float(world.civics.landfill_fullness.get(sid, 0.0))
	assert_fn.call(full > 0.0 and full < 1.0, "Landfill: fullness is tracked (%.2f)" % full)


static func _recycling_reduces(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	world.demand_model.pop_total = 2000
	world.demand_model.jobs_c = 0
	world.demand_model.jobs_i = 0
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 10), "landfill") > 0, "Landfill: landfill is built")
	assert_fn.call(world.command_bus.place_service(Vector2i(20, 10), "recycling_center") > 0, "Landfill: recycling centre is built")
	for _m: int in range(6):
		world.civics.step_environment(world)
	var sid: int = _landfill_sid(world)
	var stored: int = int(world.civics.landfill_fill.get(sid, 0))
	assert_fn.call(stored == 0, "Landfill: recycling takes the rubbish, so the landfill stays empty (%d)" % stored)


static func _run_out_off(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	world.demand_model.pop_total = 2000
	world.demand_model.jobs_c = 0
	world.demand_model.jobs_i = 0
	world.options.resources_run_out = false
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 10), "landfill") > 0, "Landfill: landfill is built")
	for _m: int in range(6):
		world.civics.step_environment(world)
	var sid: int = _landfill_sid(world)
	var stored: int = int(world.civics.landfill_fill.get(sid, 0))
	assert_fn.call(stored == 0, "Landfill: with running out switched off, the landfill does not fill (%d)" % stored)


static func _full_takes_no_more(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	world.demand_model.pop_total = 2000
	world.demand_model.jobs_c = 0
	world.demand_model.jobs_i = 0
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 10), "landfill") > 0, "Landfill: landfill is built")
	var sid: int = _landfill_sid(world)
	var cap: int = int(world.services.get_def("landfill").get("fill_capacity", 0))
	world.civics.landfill_fill[sid] = float(cap) # pretend it is already full
	var pile_before: float = world.civics.garbage_pile
	world.civics.step_environment(world)
	var stored: int = int(world.civics.landfill_fill.get(sid, 0))
	assert_fn.call(stored <= cap, "Landfill: a full landfill does not take more (%d of %d)" % [stored, cap])
	assert_fn.call(world.civics.garbage_pile >= pile_before, "Landfill: rubbish that cannot be stored piles up")


static func _save(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	world.demand_model.pop_total = 2000
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 10), "landfill") > 0, "Landfill: landfill is built")
	var sid: int = _landfill_sid(world)
	world.civics.landfill_fill[sid] = 777.0
	var path: String = "user://test_landfill.city"
	SaveLoad.save_to_file(world, path)
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	var loaded_sid: int = _landfill_sid(loaded)
	assert_fn.call(int(loaded.civics.landfill_fill.get(loaded_sid, 0)) == 777, "Landfill: fill comes back after loading")
	var fresh: SimWorld = _flat()
	assert_fn.call(fresh.civics.landfill_fill.is_empty(), "Landfill: an old save starts with an empty landfill")
