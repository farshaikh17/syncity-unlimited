## The "Change this road" panel offers what fits the clicked road.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(7, 48, 48)
	w.terrain.heights.fill(2.0)
	w.funds = 1000000
	w.milestones.enforce_unlocks = false
	w.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "boulevard")
	w.command_bus.place_road(Vector2i(11, 3), Vector2i(11, 17), "street")
	var offers: Array[Dictionary] = RoadActions.offers(w, Vector2i(6, 10))
	var road: Array = _ids(offers)
	_assert_unique_pictures(offers, "middle:", RoadReshape.USES.size(), assert_fn)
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
	panel.choose("middle:open")
	var north: Array = _ids(RoadActions.offers(w, Vector2i(6, 10)))
	assert_fn.call(north.has("walk:plain:0") and north.has("walk:plain:2"), "Either footpath can be widened: %s" % str(north))
	var room: float = _room(w, Vector2i(6, 10))
	panel.choose("walk:plain:0")
	assert_fn.call(int(w.road_graph.extras.side.get(Vector2i(6, 10), 0)) == 1, "Only the clicked side widens")
	assert_fn.call(_room(w, Vector2i(6, 10)) < room, "The cars lose the room of that lane")
	_assert_unique_pictures(RoadActions.offers(w, Vector2i(6, 10)), "walk:", SideWalks.DECOR.size() + 1, assert_fn)
	panel.choose("walk:fountain:")
	assert_fn.call(SideWalks.decor_of(int(w.road_graph.extras.side.get(Vector2i(6, 10), 0))) == "fountain", "A fountain can stand on it")
	panel.choose("walk:remove:")
	assert_fn.call(not w.road_graph.extras.side.has(Vector2i(6, 10)) and is_equal_approx(_room(w, Vector2i(6, 10)), room), "The lane comes back")
	var narrow: Dictionary = SideWalks.plan(w.road_graph, Vector2i(11, 5), [1], "plain")
	assert_fn.call(not str(narrow["problem"]).is_empty(), "A small street is too narrow to give up a lane")
	panel.free()
	var fresh: SimWorld = SimWorld.new(7, 48, 48)
	assert_fn.call(Beginner.opens_at(fresh, "Flyover") == 0 and Beginner.opens_at(fresh, "Street") == 0, "A new city leaves nothing for later: the flyover shows at once, like the street")
	CityOptions.set_value(fresh, "beginner", false)
	assert_fn.call(Beginner.opens_at(fresh, "Flyover") == 0, "With beginner mode off every tool shows")
	assert_fn.call(Beginner.coming({"Flyover": 200, "Metro": 500}) == "At 200 people: Flyover. More later", "The menu says what opens next")
	var lanes: LanePanel = LanePanel.new()
	lanes.setup(w)
	lanes.show_junction(Vector2i(11, 10))
	assert_fn.call(lanes._on_road.size() >= 6, "Every lane into the junction has a button on the road: %d" % lanes._on_road.size())
	assert_fn.call(lanes.lane_spot(3, 0, 3).x < 11.0 * w.terrain.tile_size, "The buttons for the west road lie west of the junction")
	lanes.free()


static func _room(w: SimWorld, t: Vector2i) -> float:
	return float(w.road_graph.edges[w.road_graph.get_edge_for_tile(t)]["capacity"])


static func _ids(offers: Array[Dictionary]) -> Array:
	return offers.map(func(o: Dictionary) -> String: return str(o["id"]))


static func _assert_unique_pictures(offers: Array[Dictionary], prefix: String, expected: int, check: Callable) -> void:
	var pictures: Dictionary = {}
	for offer: Dictionary in offers:
		var id: String = offer["id"]
		if id.begins_with(prefix):
			var picture: CardPicture = CardPicture.create(offer["picture"])
			pictures[picture.picture_id] = picture.has_picture()
			picture.free()
	check.call(pictures.size() >= expected and not pictures.values().has(false), "%s cards have distinct, drawable pictures" % prefix)
