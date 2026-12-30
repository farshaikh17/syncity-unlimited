class_name TestStreetFurniture
extends RefCounted
## The player puts benches or flower beds beside a street, clears it or hands it back; there is a limit and a small land value effect.


static func _town() -> SimWorld:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(30, 10), "street")
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(60, 20), "street")
	world.command_bus.place_road(Vector2i(4, 30), Vector2i(60, 30), "street")
	return world


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var bus: CommandBus = world.command_bus
	var extras: RoadExtras = world.road_graph.extras
	var at: Vector2i = Vector2i(10, 10)
	var tile: int = at.y * world.width + at.x
	var funds: int = world.funds
	assert_fn.call(bus.furnish_street(at, "benches") and str(extras.furniture.get(at, "")) == "benches", "Furniture: benches go along the clicked stretch")
	var used: int = StreetFurniture.used(world.road_graph)
	assert_fn.call(used > 10 and world.funds == funds - used * 15, "Furniture: each square is paid for (%d squares)" % used)

	var view: RoadFurniture = RoadFurniture.new()
	view.setup(world)
	var b: Dictionary = view._new_buffers()
	view._collect_chosen(at, b)
	assert_fn.call((b["props"] as Array).size() == 2 and (b["bins"] as Array).size() == 2 and (b["planters"] as Array).is_empty(), "Furniture: a bench and a bin stand on each side")
	bus.furnish_street(at, "flowers")
	b = view._new_buffers()
	view._collect_chosen(at, b)
	assert_fn.call((b["planters"] as Array).size() == 2 and (b["props"] as Array).is_empty(), "Furniture: flower beds take the benches' place")
	bus.furnish_street(at, "none")
	b = view._new_buffers()
	view._collect_chosen(at, b)
	var left: int = 0
	for key: String in RoadFurniture.FURNITURE_LISTS:
		left += (b[key] as Array).size()
	assert_fn.call(left == 0 and StreetFurniture.used(world.road_graph) == 0, "Furniture: the player can clear the pavement, and it no longer counts")
	assert_fn.call(bus.furnish_street(at, "auto") and extras.furniture.is_empty(), "Furniture: and hand it back to the street")
	view.free()

	# The limit: stretches fill up until one more would pass it.
	var limit: int = StreetFurniture.limit(world)
	bus.furnish_street(at, "benches")
	var before: int = StreetFurniture.used(world.road_graph)
	assert_fn.call(before <= limit and before + 40 > limit, "Furniture: the first stretch fits (%d of %d)" % [before, limit])
	assert_fn.call(not bus.furnish_street(Vector2i(30, 20), "flowers") and world.last_action_error.begins_with("Limit reached") and StreetFurniture.used(world.road_graph) == before, "Furniture: a stretch that would pass the limit is refused and nothing is added")
	assert_fn.call(bus.furnish_street(Vector2i(30, 20), "none"), "Furniture: clearing is not held back by the limit")

	# A small land value effect.
	var plain: SimWorld = _town()
	var dressed: SimWorld = _town()
	dressed.command_bus.furnish_street(at, "flowers")
	plain.tick(60)
	dressed.tick(60)
	var gain: float = dressed.land_value_layer.get_value(at.x, at.y) - plain.land_value_layer.get_value(at.x, at.y)
	assert_fn.call(gain > 0.0 and gain <= 12.0, "Furniture: flower beds raise the land value a little (%.1f)" % gain)

	# Saved, and undone.
	var path: String = "user://test_furniture.json"
	SaveLoad.save_to_file(dressed, path)
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null and loaded.road_graph.extras.furniture == dressed.road_graph.extras.furniture, "Furniture: kept in the save")
	DirAccess.remove_absolute(path)
	var undo: SimWorld = _town()
	undo.command_bus.furnish_street(at, "benches")
	undo.undo_history.undo()
	assert_fn.call(undo.road_graph.extras.furniture.is_empty(), "Furniture: undo takes it away again")
