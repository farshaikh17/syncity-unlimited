class_name TestGooseTolls
extends RefCounted
## Tests for sim/tolls.gd: on_stretch, problem, click_cost, handle, apply, month_income.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var rg: RoadGraph = world.road_graph

	# on_stretch on an empty road graph returns (-1, -1).
	var at: Vector2i = Tolls.on_stretch(rg, Vector2i(10, 10))
	assert_fn.call(at == Vector2i(-1, -1), "Tolls: on_stretch on empty graph returns (-1, -1)")

	# problem on a tile with no highway road reports it.
	var prob: String = Tolls.problem(rg, Vector2i(10, 10))
	assert_fn.call(prob == "Tolls go on highways. Click a highway", "Tolls: problem on non-highway tile reports it")

	# problem on a tile outside the map reports it.
	var prob2: String = Tolls.problem(rg, Vector2i(-1, -1))
	assert_fn.call(prob2 == "Tolls go on highways. Click a highway", "Tolls: problem off-map reports it")

	# click_cost when no toll exists is the booth cost.
	var cost: int = Tolls.click_cost(rg, Vector2i(10, 10))
	assert_fn.call(cost == 2000, "Tolls: click_cost with no toll is booth cost 2000")

	# month_income on an empty graph is 0.
	var income: int = Tolls.month_income(world)
	assert_fn.call(income == 0, "Tolls: month_income on empty graph is 0")

	# handle with a valid price sets the price and returns true.
	var ok: bool = Tolls.handle(world, {"price": 4})
	assert_fn.call(ok == true, "Tolls: handle with price 4 returns true")
	assert_fn.call(rg.extras.toll_price == 4, "Tolls: handle sets toll_price to 4")

	# handle with an invalid price returns false.
	var ok2: bool = Tolls.handle(world, {"price": 9})
	assert_fn.call(ok2 == false, "Tolls: handle with price 9 returns false")

	# apply on an empty graph runs without error.
	Tolls.apply(rg)
	assert_fn.call(rg.extras.toll.is_empty(), "Tolls: apply on empty graph leaves no tolls")

