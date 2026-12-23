extends RefCounted
## A slow frame still makes progress without draining all overdue simulation work.

static func run(assert_fn: Callable) -> void:
	var controller: Node3D = (load("res://scripts/main.gd") as GDScript).new()
	var world: SimWorld = SimWorld.new(42, 32, 32)
	controller.set("sim_world", world)
	controller.set("_days_due", 1.5)
	var tick_before: int = world.tick_count
	controller.call("_advance_due_parts", Time.get_ticks_usec() - 5000)
	assert_fn.call(int(controller.get("_parts_run")) == 1 and world.tick_count == tick_before + 1 and world._day_part == 1, "An over-budget frame advances just one simulation part")
	assert_fn.call(is_equal_approx(float(controller.get("_days_due")), 1.5), "Unprocessed days remain due")
	for i: int in range(SimWorld.DAY_PARTS - 1):
		controller.call("_advance_due_parts", Time.get_ticks_usec() - 5000)
	assert_fn.call(world.tick_count == tick_before + 1 and int(controller.get("_parts_run")) == 0, "Deferred parts finish exactly one day without losing time")
	assert_fn.call(is_equal_approx(float(controller.get("_days_due")), 0.5), "Only completed days are removed from the backlog")
	controller.free()
