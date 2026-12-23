## The "Change this road" panel offers what fits the clicked road.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(7, 48, 48)
	w.terrain.heights.fill(2.0)
	w.funds = 1000000
	w.milestones.enforce_unlocks = false
	w.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "boulevard")
	w.command_bus.place_road(Vector2i(11, 3), Vector2i(11, 17), "street")
	var road: Array = _ids(RoadActions.offers(w, Vector2i(6, 10)))
	assert_fn.call(road.has("lanes:11,10") and road.has("middle:park") and road.has("bus") and road.has("tool:Flyover"), "A six-lane road offers turns, a park strip, a bus lane and a flyover: %s" % str(road))
	var cross: Array = _ids(RoadActions.offers(w, Vector2i(11, 10)))
	assert_fn.call(cross.has("lanes:11,10") and cross.has("control:lights") and cross.has("footbridge"), "A junction offers lanes, lights and a footbridge: %s" % str(cross))
	var street: Array = _ids(RoadActions.offers(w, Vector2i(11, 5)))
	assert_fn.call(not street.has("middle:park") and not street.has("bus"), "A street has no lane to spare: %s" % str(street))
	var panel: RoadActions = RoadActions.new()
	panel.show_for(w, Vector2i(6, 10))
	panel.choose("middle:park")
	assert_fn.call(str(w.road_graph.extras.middle.get(Vector2i(6, 10), "")) == "park", "One click puts the park strip on the stretch")
	assert_fn.call(_ids(RoadActions.offers(w, Vector2i(6, 10))).has("middle:open"), "Then the lanes can be taken back")
	panel.free()


static func _ids(offers: Array[Dictionary]) -> Array:
	return offers.map(func(o: Dictionary) -> String: return str(o["id"]))
