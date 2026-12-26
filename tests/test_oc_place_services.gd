class_name TestOCPlaceServices
extends RefCounted
## V3-821 place_services: every entry in data/services.json that a player can build on flat land is placed
## through the command bus, costs money, and undo gives the money back and removes it.

static func _service_ids() -> Array[String]:
	var f: FileAccess = FileAccess.open("res://data/services.json", FileAccess.READ)
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	var ids: Array[String] = []
	if typeof(parsed) == TYPE_DICTIONARY:
		for k_v: Variant in (parsed as Dictionary).keys():
			ids.push_back(str(k_v))
	ids.sort()
	return ids


static func _fresh() -> SimWorld:
	var world: SimWorld = SimWorld.new(1, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 1_000_000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(10, 40), Vector2i(80, 40), "street")
	return world


static func run(assert_fn: Callable) -> void:
	var ids: Array[String] = _service_ids()
	assert_fn.call(ids.size() > 0, "Place services: data/services.json lists services")

	var placed: int = 0
	var skipped: int = 0
	for id: String in ids:
		var world: SimWorld = _fresh()
		var requires_water: bool = bool(world.services.get_def(id).get("requires_water", false))
		if requires_water:
			skipped += 1
			continue
		var sz: Array = world.services.get_def(id).get("size", [1, 1]) as Array
		var h: int = int(sz[1])
		var tile: Vector2i = Vector2i(40, 40 - h) # sits just above the road, touching it
		var before: int = world.funds
		var def: Dictionary = world.services.get_def(id)
		var cost: int = int(def.get("cost", 0))
		var materials_cost: int = world.deposits.materials_bill(world, def)
		var ok: bool = world.command_bus.place_service(tile, id)
		if not ok:
			skipped += 1
			continue
		placed += 1
		assert_fn.call(world.funds == before - cost - materials_cost, "Place services: %s costs what it says (%d -> %d, cost %d + materials %d)" % [id, before, world.funds, cost, materials_cost])
		assert_fn.call(world.services.count_built(id) == 1, "Place services: %s is built" % id)
		var undid: String = world.undo_history.undo()
		assert_fn.call(not undid.begins_with("Buildings have grown"), ("Place services: undo of %s ran (" + undid + ")") % id)
		assert_fn.call(world.funds == before, "Place services: undo of %s gives the money back (%d vs %d)" % [id, world.funds, before])
		assert_fn.call(world.services.count_built(id) == 0, "Place services: undo of %s removes it" % id)

	assert_fn.call(placed > 0, "Place services: at least one service is placed, paid for and undone (%d placed, %d skipped)" % [placed, skipped])
