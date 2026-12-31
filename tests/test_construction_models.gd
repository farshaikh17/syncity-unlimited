class_name TestConstructionModels
extends RefCounted
## A new small home shows the four approved building-stage models while it is built, then the finished house.


static func run(assert_fn: Callable) -> void:
	MegaProjects.instant_build = true
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.terrain.heights.fill(2.0)
	world.milestones.unlock_all()
	var view: BuildingView = BuildingView.new()
	view.setup(world)
	for id: String in BuildingView.HOME_STAGES:
		assert_fn.call(not OwnerModels.street_building(id).is_empty(), "Stage model %s loads" % id)

	var bid: int = 7
	var b: Dictionary = {"id": bid, "origin": Vector2i(10, 10), "size": Vector2i(2, 2), "height_m": 7.0, "zone_cat": Zones.Category.RESIDENTIAL, "density": 1, "tier": 1, "kind": "home", "theme": ""}
	world.buildings[bid] = b
	for off: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		world.tile_to_building[(10 + off.y) * 64 + 10 + off.x] = bid
	view._initialized_live = true
	world.building_added.emit(bid)
	assert_fn.call(view._construction_end_day.has(bid), "A new home is under construction")

	var seen: Array[String] = []
	var start: int = world.tick_count
	for day: int in range(BuildingView.CONSTRUCTION_DAYS + 1):
		world.tick_count = start + day
		view._on_tick_passed(world.tick_count)
		var parts: Array[Dictionary] = view.owner_parts_for(b, view._owner_model_for(b))
		var id: String = str(parts[0]["id"]) if not parts.is_empty() else ""
		if seen.is_empty() or seen[seen.size() - 1] != id:
			seen.append(id)
	assert_fn.call(seen.size() == 5 and seen.slice(0, 4) == BuildingView.HOME_STAGES, "A home goes through all four stages in order, then is finished (%s)" % str(seen))
	assert_fn.call(not BuildingView.HOME_STAGES.has(seen[seen.size() - 1]) and not seen[seen.size() - 1].is_empty(), "The finished home is a real house, not a stage model")
	assert_fn.call(not view._construction_end_day.has(bid) and not view._stage_drawn.has(bid), "Nothing is left of the construction record")

	# Shops and tall buildings are not built from the small-home stages.
	var shop: Dictionary = b.duplicate()
	shop["id"] = 8
	shop["zone_cat"] = Zones.Category.COMMERCIAL
	view._construction_end_day[8] = world.tick_count + BuildingView.CONSTRUCTION_DAYS
	assert_fn.call(view.construction_stage_of(shop) == -1, "A shop under construction keeps the scaffolding, not the home stages")

	# A home damaged by a disaster is the damaged cottage; a finished, undamaged one is not.
	var hit: Dictionary = b.duplicate()
	hit["abandoned"] = true
	hit["damaged"] = true
	assert_fn.call(view._owner_model_for(hit) == BuildingView.DAMAGED_HOME, "A damaged small home is drawn as the damaged cottage")
	hit.erase("damaged")
	assert_fn.call(view._owner_model_for(hit) == "", "An abandoned home that is not damaged keeps the faded look")
	var tower: Dictionary = hit.duplicate()
	tower["damaged"] = true
	tower["density"] = 3
	assert_fn.call(view._owner_model_for(tower) != BuildingView.DAMAGED_HOME, "A damaged tower is not drawn as a cottage")
	view.free()
