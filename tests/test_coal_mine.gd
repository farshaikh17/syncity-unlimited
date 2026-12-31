class_name TestCoalMine
extends RefCounted
## The coal mine: it builds where the ground holds coal, and otherwise refuses
## with one plain sentence saying why and where coal deposits are.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(11, 96, 96)
	w.terrain.heights.fill(2.0)
	w.funds = 100_000
	w.milestones.unlock_all()

	# A coal mine builds where the ground holds coal.
	w.deposits.paint("coal", Vector2i(20, 20), 6, 200.0)
	assert_fn.call(w.command_bus.place_service(Vector2i(20, 20), "coal_mine"), "A coal mine builds on a coal deposit")
	assert_fn.call(w.utilities.tile_to_utility[20 * 96 + 20] >= 0, "The coal mine stands on the deposit")
	assert_fn.call(w.utilities.utility_buildings.size() == 1, "One coal mine is built")

	# Where there is no coal within reach, the mine is refused with one plain
	# sentence that says why and where the coal deposits are.
	w.deposits.paint("coal", Vector2i(50, 50), 8, -255.0)
	assert_fn.call(w.deposits.catchment_total("coal", Vector2i(50, 50), Vector2i(2, 2)) == 0, "No coal within reach of this tile")
	var problem: String = w.get_placement_problem("coal_mine", Vector2i(50, 50))
	assert_fn.call(not problem.is_empty() and problem.contains("coal"), "Refusal names coal: " + problem)
	assert_fn.call(not w.command_bus.place_service(Vector2i(50, 50), "coal_mine"), "A coal mine on bare land is not built")
	assert_fn.call(w.utilities.tile_to_utility[50 * 96 + 50] < 0, "Nothing was built on bare land")
	assert_fn.call(w.utilities.utility_buildings.size() == 1, "Still only the one coal mine")
