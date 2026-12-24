class_name TestGoods
extends RefCounted
## Deliveries must get through: a cut-off shop or factory fails, jams cost money, and freight trains take trucks off the road.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 96, 96)
	w.terrain.heights.fill(2.0)
	w.cheats.set_flag(w, "unlimited_money", true)
	w.milestones.enforce_unlocks = false
	w.command_bus.place_road(Vector2i(10, 20), Vector2i(40, 20), "road")
	w.command_bus.place_road(Vector2i(10, 60), Vector2i(40, 60), "road")
	var shop: int = _put(w, Vector2i(12, 18), Zones.Type.COMMERCIAL_LOW, "com_l_t1_2x2")
	w.goods.step(w)
	check.call(w.goods.cut_off.is_empty(), "Goods: a town with no factory anywhere is not cut off")
	var works: int = _put(w, Vector2i(12, 58), Zones.Type.INDUSTRIAL_LOW, "")
	w.goods.step(w)
	check.call(w.goods.cut_off.has(shop) and w.goods.cut_off.has(works), "Goods: shop and factory on separate roads are cut off")
	w.command_bus.place_road(Vector2i(40, 20), Vector2i(40, 60), "road")
	w.goods.step(w)
	check.call(w.goods.cut_off.is_empty(), "Goods: a road between them brings the deliveries")
	w.traffic.freight_late = 1.0
	check.call(is_equal_approx(Goods.earnings(w), 0.8), "Goods: very late deliveries cost a fifth")
	w.demand_model.pop_total = 600
	var told := func() -> bool: return Notices.find_warnings(w).any(func(n: Dictionary) -> bool: return str(n["id"]) == "deliveries")
	check.call(told.call(), "Goods: the player is told why the taxes are lower")
	w.traffic.freight_late = 0.0
	check.call(not told.call(), "Goods: and not when deliveries arrive on time")
	check.call(Freight.road_share(w) == 1.0, "Goods: without a railway next door everything goes by truck")


	var sea: SimWorld = SimWorld.new(5, 64, 64)
	sea.terrain.heights.fill(2.0)
	sea.cheats.set_flag(sea, "unlimited_money", true)
	sea.milestones.enforce_unlocks = false
	for y: int in range(20, 30):
		for x: int in range(0, 30):
			sea.terrain.heights[y * (sea.terrain.width + 1) + x] = -3.0
	var view: GoodsView = GoodsView.new()
	view.setup(sea, null)
	view.refresh()
	check.call(view.ship_count() == 0, "Goods: no ships without a seaport")
	check.call(sea.get_placement_problem("seaport", Vector2i(10, 2)).contains("water"), "Goods: a seaport cannot stand inland")
	var placed: bool = false
	for y: int in range(13, 17):
		for x: int in range(5, 25):
			if not placed and sea.command_bus.place_service(Vector2i(x, y), "seaport"):
				placed = true
	view.refresh()
	check.call(placed and view.ship_count() == 1, "Goods: a ship sails from the seaport to the sea beyond")
	view._process(0.5)
	view.free()


static func _put(w: SimWorld, at: Vector2i, zone: Zones.Type, def_id: String) -> int:
	w.command_bus.zone_area(Rect2i(at, Vector2i(2, 2)), zone)
	var lot: Dictionary = w.lot_subdivider.get_lot_at(at.x, at.y)
	var def: Dictionary = w.building_registry.get_def(def_id)
	if def.is_empty():
		def = w.building_registry.find_best_match(Zones.Category.INDUSTRIAL, 1, 1, lot["size"] as Vector2i)
	return w.spawn_building(int(lot["id"]), def, false)
