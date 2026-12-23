class_name TestWonders
extends RefCounted
## Special buildings: the Crown Tower (jobs) and the Sun Pyramid (visitors), their models, and undo giving materials back.


static func _flat() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	world.command_bus.place_road(Vector2i(2, 9), Vector2i(50, 9), "street")
	return world


static func run(assert_fn: Callable) -> void:
	_models(assert_fn)
	_more(assert_fn)
	_jobs(assert_fn)
	_visitors(assert_fn)
	_undo_materials(assert_fn)
	_old_world(assert_fn)


static func _models(assert_fn: Callable) -> void:
	var fallback: int = LandmarkBuilder.get_mesh("unknown", Vector2i(2, 2), 8.0).surface_get_array_len(0)
	var tower: ArrayMesh = LandmarkBuilder.get_mesh("crown_tower", Vector2i(3, 3), 8.0)
	var pyramid: ArrayMesh = LandmarkBuilder.get_mesh("sun_pyramid", Vector2i(5, 5), 8.0)
	assert_fn.call(tower.surface_get_array_len(0) > fallback * 2 and pyramid.surface_get_array_len(0) > fallback * 2, "Wonders: both have their own model")
	assert_fn.call(tower.get_aabb().size.y > 120.0 and tower.get_aabb().size.y < 160.0, "Wonders: the tower is a tall skyscraper (%.0f m)" % tower.get_aabb().size.y)
	assert_fn.call(absf(pyramid.get_aabb().size.y - WonderLandmarks.pyramid_height()) < 3.0, "Wonders: the pyramid is as tall as its data says (%.0f m)" % pyramid.get_aabb().size.y)
	# Cheap to draw: one mesh each, a few thousand triangles at most.
	assert_fn.call(tower.surface_get_array_len(0) / 3 < 3000 and pyramid.surface_get_array_len(0) / 3 < 3000, "Wonders: each costs under 3000 triangles (%d, %d)" % [tower.surface_get_array_len(0) / 3, pyramid.surface_get_array_len(0) / 3])


static func _more(assert_fn: Callable) -> void:
	var fallback: int = LandmarkBuilder.get_mesh("unknown", Vector2i(2, 2), 8.0).surface_get_array_len(0)
	for it: Array in [["iron_spire", Vector2i(2, 2)], ["marble_dome", Vector2i(4, 4)]]:
		var m: ArrayMesh = LandmarkBuilder.get_mesh(str(it[0]), it[1] as Vector2i, 8.0)
		assert_fn.call(m.surface_get_array_len(0) > fallback * 2 and m.surface_get_array_len(0) / 3 < 4000, "Wonders: %s has its own cheap model (%d triangles)" % [str(it[0]), m.surface_get_array_len(0) / 3])
	var world: SimWorld = _flat()
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 12), "iron_spire") and world.command_bus.place_service(Vector2i(30, 12), "marble_dome"), "Wonders: the Iron Spire and the Marble Dome can both be built")
	world._update_demand_mods()
	assert_fn.call(world.services.sum_bonus("attraction") >= 50.0 and world.demand_model.landmark_jobs == 150, "Wonders: they bring visitors, the spire a few jobs")


static func _jobs(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	var before: float = world.demand_model.raw_r
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 12), "crown_tower"), "Wonders: the Crown Tower can be built")
	world._update_demand_mods()
	world.demand_model.recompute(world.buildings, world.tuning)
	assert_fn.call(world.demand_model.landmark_jobs >= 2000, "Wonders: the tower adds thousands of jobs (%d)" % world.demand_model.landmark_jobs)
	assert_fn.call(world.demand_model.raw_r > before, "Wonders: more jobs make people want more homes")
	assert_fn.call(not world.command_bus.place_service(Vector2i(30, 12), "crown_tower"), "Wonders: only one Crown Tower per city")


static func _visitors(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	world._update_demand_mods()
	var shops_before: float = float(world.demand_model.limits["shops"])
	var sights_before: float = world.services.sum_bonus("attraction")
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 12), "sun_pyramid"), "Wonders: the Sun Pyramid can be built")
	world._update_demand_mods()
	assert_fn.call(world.services.sum_bonus("attraction") - sights_before >= 150.0, "Wonders: the pyramid is a very strong sight")
	assert_fn.call(float(world.demand_model.limits["shops"]) > shops_before and world.services.sum_bonus("demand_c") > 0.05, "Wonders: it makes room for shops and hotels and a wish for them")


static func _undo_materials(assert_fn: Callable) -> void:
	var world: SimWorld = _flat()
	for k: String in ResourceSystem.GOODS:
		world.deposits.stock[k] = 500
	var funds: int = world.funds
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 12), "fusion_plant"), "Undo: the plant is built from stock")
	assert_fn.call(int(world.deposits.stock["steel"]) == 380, "Undo: the stock went down")
	world.undo_history.undo()
	assert_fn.call(int(world.deposits.stock["steel"]) == 500 and int(world.deposits.stock["electronics"]) == 500 and world.funds == funds, "Undo: the money and the materials come back")
	# A half-stocked city buys the rest; undo returns what came from stock plus the whole bill.
	var poor: SimWorld = _flat()
	poor.deposits.stock["steel"] = 50
	var funds2: int = poor.funds
	poor.command_bus.place_service(Vector2i(10, 12), "fusion_plant")
	poor.undo_history.undo()
	assert_fn.call(int(poor.deposits.stock["steel"]) == 50 and poor.funds == funds2, "Undo: a part-bought build gives back stock and money")


static func _old_world(assert_fn: Callable) -> void:
	var fallback: int = LandmarkBuilder.get_mesh("unknown", Vector2i(2, 2), 8.0).surface_get_array_len(0)
	var world: SimWorld = _flat()
	var x: int = 4
	for id: String in ["great_arena", "great_lighthouse", "hanging_gardens", "grand_pagoda", "column_temple", "victory_arch"]:
		var size: Array = world.services.get_def(id)["size"] as Array
		var m: ArrayMesh = LandmarkBuilder.get_mesh(id, Vector2i(int(size[0]), int(size[1])), 8.0)
		assert_fn.call(m.surface_get_array_len(0) > fallback * 2 and m.surface_get_array_len(0) / 3 < 9000, "Wonders: %s has its own model (%d triangles)" % [id, m.surface_get_array_len(0) / 3])
		assert_fn.call(world.command_bus.place_service(Vector2i(x, 20), id), "Wonders: %s can be built" % id)
		x += 8
