class_name TestUndoRoadSettings
extends RefCounted
## Undo and redo also cover the settings of a road: one-way, truck ban, bus lane, toll and junction control.


static func run(assert_fn: Callable) -> void:
	test_transit(assert_fn)
	var w: SimWorld = SimWorld.new(21, 64, 64)
	w.terrain.heights.fill(10.0)
	w.funds = 5_000_000
	w.milestones.enforce_unlocks = false
	var u: UndoHistory = w.undo_history
	var ex: RoadExtras = w.road_graph.extras
	w.command_bus.place_road(Vector2i(10, 20), Vector2i(40, 20), "avenue")
	for x: int in [20, 30]:
		w.command_bus.place_road(Vector2i(x, 14), Vector2i(x, 26), "street")
	w.command_bus.place_shaped_road(Vector2i(10, 40), Vector2i(40, 40), "street", "STRAIGHT", true)
	w.command_bus.place_road(Vector2i(10, 50), Vector2i(40, 50), "highway")

	# One-way: turning a one-way street round.
	var ow: Vector2i = Vector2i(25, 40)
	var steps: int = u.undo_count()
	var before: Array = ex.tile_state(ow)
	assert_fn.call(w.command_bus.flip_one_way(ow), "A one-way street can be turned round (%s)" % w.last_action_error)
	var flipped: Array = ex.tile_state(ow)
	assert_fn.call(flipped != before and u.undo_count() == steps + 1, "Turning a street round is one undo step")
	u.undo()
	assert_fn.call(ex.tile_state(ow) == before, "Undo turns it back")
	u.redo()
	assert_fn.call(ex.tile_state(ow) == flipped, "Redo turns it round again")
	u.undo()

	# Truck ban.
	var t: Vector2i = Vector2i(15, 20)
	var s0: Array = ex.tile_state(t)
	steps = u.undo_count()
	assert_fn.call(w.command_bus.toggle_truck_ban(t) and u.undo_count() == steps + 1, "A truck ban is an undo step (%s)" % w.last_action_error)
	u.undo()
	assert_fn.call(ex.tile_state(t) == s0, "Undo lifts the truck ban")

	# Bus lane.
	steps = u.undo_count()
	assert_fn.call(w.command_bus.toggle_bus_lane(Vector2i(15, 20), Vector2i(15, 20)) and u.undo_count() == steps + 1, "A bus lane is an undo step (%s)" % w.last_action_error)
	u.undo()
	assert_fn.call(ex.tile_state(t) == s0, "Undo takes the bus lane away")

	# Toll on a highway.
	var h: Vector2i = Vector2i(25, 50)
	var h0: Array = ex.tile_state(h)
	steps = u.undo_count()
	var funds: int = w.funds
	assert_fn.call(w.command_bus.toll_click(h) and u.undo_count() == steps + 1, "A toll booth is an undo step (%s)" % w.last_action_error)
	u.undo()
	assert_fn.call(ex.tile_state(h) == h0 and w.funds == funds, "Undo takes the booth away and gives the money back")

	# Junction control.
	var j: Vector2i = Vector2i(20, 20)
	var j0: Array = ex.tile_state(j)
	steps = u.undo_count()
	assert_fn.call(w.command_bus.set_junction(j, "lights") and u.undo_count() == steps + 1, "A junction control is an undo step (%s)" % w.last_action_error)
	u.undo()
	assert_fn.call(ex.tile_state(j) == j0, "Undo gives the junction its old control back")


## A transit line can be undone: the money comes back and the line is gone; redo builds it again.
static func test_transit(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 64, 64)
	w.milestones.unlock_all()
	w.terrain.heights.fill(2.0)
	w.funds = 5_000_000
	w.command_bus.place_road(Vector2i(8, 10), Vector2i(40, 10), "road")
	var u: UndoHistory = w.undo_history
	var funds: int = w.funds
	var lines: int = w.transit.lines.size()
	var steps: int = u.undo_count()
	assert_fn.call(w.command_bus.build_transit_line("bus", [Vector2i(10, 10), Vector2i(30, 10)]), "A bus line is built (%s)" % w.last_action_error)
	assert_fn.call(w.transit.lines.size() == lines + 1 and u.undo_count() == steps + 1, "Building a line is an undo step")
	u.undo()
	assert_fn.call(w.transit.lines.size() == lines and w.funds == funds, "Undo removes the line and gives the money back")
	u.redo()
	assert_fn.call(w.transit.lines.size() == lines + 1, "Redo builds the line again")
	u.undo()
	assert_fn.call(w.command_bus.place_bus_stop(Vector2i(12, 10)) == (w.funds < funds or w.transit.pending_stops.size() > 0), "A lone bus stop is placed")
	u.undo()
	assert_fn.call(w.funds == funds and w.transit.pending_stops.is_empty(), "Undo takes the stop away")
