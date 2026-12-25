class_name TestOcHuntUndo
extends RefCounted
## Fault hunt: undo of every tool must reverse exactly what it did and give the money back.
## If a tool cannot be undone or its cost is not refunded, that is the fault.

static func run(assert_fn: Callable) -> void:
	_road(assert_fn)
	_service(assert_fn)
	_zone(assert_fn)

static func _road(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 64, 64)
	world.funds = 100000
	var before: int = world.funds
	var ok: bool = world.command_bus.place_road(Vector2i(10, 10), Vector2i(20, 10), "street")
	assert_fn.call(ok, "Hunt undo: road placement succeeds")
	assert_fn.call(world.undo_history.can_undo(), "Hunt undo: road is undoable")
	var spent: int = before - world.funds
	world.undo_history.undo()
	assert_fn.call(world.funds == before, "Hunt undo: road cost refunded on undo")
	assert_fn.call(not world.undo_history.can_undo(), "Hunt undo: nothing left to undo")

static func _service(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 64, 64)
	world.funds = 100000
	var tile: Vector2i = Vector2i(30, 30)
	if world.get_placement_problem("police_station", tile) == "":
		var before: int = world.funds
		var ok: bool = world.command_bus.place_service(tile, "police_station")
		assert_fn.call(ok, "Hunt undo: service placement succeeds")
		assert_fn.call(world.undo_history.can_undo(), "Hunt undo: service is undoable")
		world.undo_history.undo()
		assert_fn.call(world.funds == before, "Hunt undo: service cost refunded on undo")

static func _zone(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 64, 64)
	world.funds = 100000
	world.milestones.unlock_all()
	var rect: Rect2i = Rect2i(40, 40, 4, 4)
	var ok: bool = world.command_bus.zone_area(rect, Zones.Category.RESIDENTIAL)
	assert_fn.call(ok, "Hunt undo: zone placement succeeds")
	assert_fn.call(world.undo_history.can_undo(), "Hunt undo: zone is undoable")
	world.undo_history.undo()
	assert_fn.call(not world.undo_history.can_undo(), "Hunt undo: nothing left to undo")
