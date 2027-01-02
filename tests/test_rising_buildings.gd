class_name TestRisingBuildings
extends RefCounted
## Big buildings go up in four steps while they are built (a quarter, a half, three quarters, nearly all of the height), behind the
## scaffolding, and are full height once finished. Small homes keep their own four stage models.


static func run(assert_fn: Callable) -> void:
	MegaProjects.instant_build = true
	var world: SimWorld = SimWorld.new(43, 64, 64)
	world.terrain.heights.fill(2.0)
	world.milestones.unlock_all()
	var view: BuildingView = BuildingView.new()
	view.setup(world)
	var bid: int = 9
	var tower: Dictionary = {"id": bid, "origin": Vector2i(10, 10), "size": Vector2i(3, 3), "height_m": 40.0, "zone_cat": Zones.Category.COMMERCIAL, "density": 3, "tier": 2, "kind": "office", "theme": ""}
	world.buildings[bid] = tower
	for dy: int in range(3):
		for dx: int in range(3):
			world.tile_to_building[(10 + dy) * 64 + 10 + dx] = bid
	view._initialized_live = true
	world.building_added.emit(bid)
	assert_fn.call(view._construction_end_day.has(bid), "Rising: a new tower is under construction")

	var heights: Array[float] = []
	var steps: Array[int] = []
	var start: int = world.tick_count
	for day: int in range(BuildingView.CONSTRUCTION_DAYS + 1):
		world.tick_count = start + day
		view._on_tick_passed(world.tick_count)
		var model: String = view._owner_model_for(tower)
		if model.is_empty():
			continue
		var parts: Array[Dictionary] = view.owner_parts_for(tower, model)
		if parts.is_empty():
			continue
		var y: float = ((parts[0]["xf"] as Transform3D).basis.y).length()
		if heights.is_empty() or not is_equal_approx(heights[heights.size() - 1], y):
			heights.append(y)
		var step: int = view.rising_stage_of(tower)
		if steps.is_empty() or steps[steps.size() - 1] != step:
			steps.append(step)
	if heights.is_empty():
		assert_fn.call(true, "Rising: no approved tower model is loadable in this copy, so the drawn height is not checked")
	else:
		var grew: bool = true
		for i: int in range(1, heights.size()):
			grew = grew and heights[i] > heights[i - 1]
		assert_fn.call(heights.size() == 5 and grew, "Rising: a tower is drawn taller in each of four steps, then finished (%s)" % str(heights))
		var ratio: float = heights[0] / heights[heights.size() - 1]
		assert_fn.call(absf(ratio - BuildingView.RISE_STEPS[0]) < 0.02, "Rising: the first step is a quarter of the finished height (%.2f)" % ratio)
	assert_fn.call(steps.slice(0, 4) == [0, 1, 2, 3] and steps[steps.size() - 1] == -1, "Rising: the steps go 0, 1, 2, 3 and then the building is finished (%s)" % str(steps))
	assert_fn.call(not view._construction_end_day.has(bid) and not view._stage_drawn.has(bid), "Rising: nothing is left of the construction record")
	assert_fn.call(is_equal_approx(view.rise_fraction(tower), 1.0), "Rising: a finished building is drawn at full height")

	# A small home keeps its own stage models; a low shop is not a big building.
	var home: Dictionary = {"id": 10, "origin": Vector2i(20, 20), "size": Vector2i(2, 2), "height_m": 7.0, "zone_cat": Zones.Category.RESIDENTIAL, "density": 1, "tier": 1, "kind": "home", "theme": ""}
	view._construction_end_day[10] = world.tick_count + BuildingView.CONSTRUCTION_DAYS
	assert_fn.call(view.rising_stage_of(home) == -1, "Rising: a small home does not rise, it shows its stage models")
	var shop: Dictionary = home.duplicate()
	shop["id"] = 11
	shop["zone_cat"] = Zones.Category.COMMERCIAL
	view._construction_end_day[11] = world.tick_count + BuildingView.CONSTRUCTION_DAYS
	assert_fn.call(view.rising_stage_of(shop) == -1, "Rising: a low shop is not a big building")
	var block: Dictionary = home.duplicate()
	block["id"] = 12
	block["density"] = 2
	view._construction_end_day[12] = world.tick_count + BuildingView.CONSTRUCTION_DAYS
	assert_fn.call(view.rising_stage_of(block) >= 0, "Rising: a mid-rise block rises too")
	view.free()
