class_name TestQuery
extends RefCounted
## Clicking on things must explain them with real numbers and real reasons.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = ShowcaseBuilder.build_showcase_world()
	var home: Dictionary = {}
	for b_v: Variant in w.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b["zone_cat"]) == Zones.Category.RESIDENTIAL and not bool(b.get("abandoned", false)):
			home = b
			break
	var o: Vector2i = home["origin"] as Vector2i
	var q: Dictionary = Query.at(w, o)
	assert_fn.call(int(q["kind"]) == Query.Kind.BUILDING and (q["rows"] as Array).size() >= 5, "A home answers with at least five facts")
	var likes_dislikes: int = (q["likes"] as Array).size() + (q["dislikes"] as Array).size()
	assert_fn.call(likes_dislikes >= 2, "A home lists what people like and dislike, with numbers")
	# The listed points add up to what the simulation really uses.
	var total: float = 0.0
	for f: Dictionary in Query.desirability_factors(w, o, Zones.Category.RESIDENTIAL):
		total += float(f["points"])
	var base: float = float((w.tuning.get("desirability", {}) as Dictionary).get("base_offset_r", 40.0))
	var expected: float = clampf(base + total, 0.0, 255.0)
	assert_fn.call(absf(expected - w.desirability_r_layer.get_value(o.x, o.y)) < 0.5, "The like and dislike points add up to the real desirability (%.1f vs %.1f)" % [expected, w.desirability_r_layer.get_value(o.x, o.y)])

	home["has_power"] = false
	var q2: Dictionary = Query.at(w, o)
	assert_fn.call(str(q2["verdict"]).contains("no power") and not bool(q2["verdict_ok"]), "A home without power says so")
	var controller := ToolController.new()
	var inspector := BuildingInfoPanel.new()
	inspector.setup(w, controller)
	inspector.inspect_tile(o)
	var meter: ProgressBar = inspector._facts.get_child(0).get_child(1) as ProgressBar
	assert_fn.call(is_equal_approx(meter.value, w.desirability_r_layer.get_value(o.x, o.y)) and meter.max_value == 255.0, "The building meter uses the existing desirability scale")
	var actions: Array[String] = []
	inspector.tool_wanted.connect(func(tool: String) -> void: actions.append(tool))
	(inspector._improvement.get_child(1) as Button).pressed.emit()
	assert_fn.call(actions == ["Power Line"] and not inspector.get_window_control().visible, "A disconnected building can pick up the power-line tool")
	home["has_power"] = true
	home["abandoned"] = true
	assert_fn.call(str(Query.at(w, o)["verdict"]).begins_with("Abandoned"), "An abandoned building says it is abandoned and why")
	home["abandoned"] = false
	assert_fn.call(Query.age_text(0) == "new" and Query.age_text(14) == "1 year 2 mo" and Query.age_text(3) == "3 months", "Age is written in plain words")

	var road_tile: Vector2i = Vector2i(-1, -1)
	for ty: int in range(w.height):
		for tx: int in range(w.width):
			if w.road_graph.has_road(Vector2i(tx, ty)) and w.road_graph.get_edge_for_tile(Vector2i(tx, ty)) >= 0:
				road_tile = Vector2i(tx, ty)
				break
		if road_tile.x >= 0:
			break
	var rq: Dictionary = Query.at(w, road_tile)
	assert_fn.call(int(rq["kind"]) == Query.Kind.ROAD and (rq["route"] as Array).size() >= 2, "A road shows its traffic and highlights its whole stretch")
	inspector.inspect_tile(road_tile)
	assert_fn.call(inspector._road_actions.visible and inspector._details.visible and not inspector._facts.visible, "Road inspection replaces building facts with the existing road actions")
	inspector._details.pressed.emit()
	assert_fn.call(inspector._rows.visible, "Road details remain available")
	inspector.free()
	controller.reach_ring.free()
	controller.free()

	var unjoined: int = 0
	for node_v: Variant in w.road_graph.nodes.keys():
		if w.road_graph.is_junction(node_v as Vector2i) and str(Query.at(w, node_v as Vector2i)["verdict"]).contains("not part of"):
			unjoined += 1
	assert_fn.call(unjoined == 0, "A junction is never called cut off from the road network (%d are)" % unjoined)

	var empty: Vector2i = Vector2i(-1, -1)
	for ty: int in range(w.height):
		for tx: int in range(w.width):
			var t: Vector2i = Vector2i(tx, ty)
			if not w.terrain.is_water_tile(tx, ty) and not w.road_graph.has_road(t) and w.get_building_at(tx, ty).is_empty() and int(w.zone_layer.get_value(tx, ty)) == Zones.Type.NONE:
				empty = t
				break
		if empty.x >= 0:
			break
	var lq: Dictionary = Query.at(w, empty)
	assert_fn.call(int(lq["kind"]) == Query.Kind.LAND and str(lq["verdict"]).contains("Not zoned"), "Unzoned land says why nothing grows")
	w.zone_layer.set_value(empty.x, empty.y, float(Zones.Type.RESIDENTIAL_LOW))
	var zq: Dictionary = Query.at(w, empty)
	assert_fn.call(str(zq["title"]).contains("Homes") and str(zq["verdict"]).length() > 20, "A zoned empty tile explains what is missing")
	w.demand_model.held_back = ["homes"] as Array[String]
	var hq: Dictionary = Query.at(w, empty)
	assert_fn.call(str(hq["verdict"]).contains("held back") and str(hq["verdict"]).contains(str(DemandModel.LIMIT_HELP["homes"])), "A zone held back by a growth limit says what to build")
	w.demand_model.held_back = ["industry"] as Array[String]
	assert_fn.call(not str(Query.at(w, empty)["verdict"]).contains("held back"), "A limit for another kind of zone is not blamed")
	var rg: RouteOverlay = RouteOverlay.new()
	rg.setup(w.terrain)
	rg.show_route([Vector2i(10, 10), Vector2i(11, 10), Vector2i(12, 10)])
	assert_fn.call(rg.tile_count == 3, "The route overlay accepts a path")
	rg.free()
