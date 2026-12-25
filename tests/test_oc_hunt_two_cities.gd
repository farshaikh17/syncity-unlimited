class_name TestOcHuntTwoCities
extends RefCounted
## Fault hunt: two cities saved and opened after each other.
## Saving city A then city B, then loading each back, must leave both cities
## intact with no static state leaking between them.

static func run(assert_fn: Callable) -> void:
	var w1: SimWorld = SimWorld.new(11, 64, 64)
	w1.terrain.heights.fill(2.0)
	w1.funds = 50000
	w1.milestones.unlock_all()
	w1.command_bus.place_road(Vector2i(10, 30), Vector2i(50, 30), "road")
	w1.command_bus.zone_area(Rect2i(12, 32, 36, 4), Zones.Type.RESIDENTIAL_LOW)
	w1.tick(30)
	var path_a: String = "user://test_oc_hunt_two_cities_a.city"
	assert_fn.call(SaveLoad.save_to_file(w1, path_a), "HuntTwoCities: city A saved to file")

	var w2: SimWorld = SimWorld.new(22, 48, 48)
	w2.terrain.heights.fill(2.0)
	w2.funds = 30000
	w2.milestones.unlock_all()
	w2.command_bus.place_service(Vector2i(10, 10), "coal_plant")
	w2.command_bus.place_service(Vector2i(12, 10), "water_tower")
	var path_b: String = "user://test_oc_hunt_two_cities_b.city"
	assert_fn.call(SaveLoad.save_to_file(w2, path_b), "HuntTwoCities: city B saved to file")

	var l1: SimWorld = SaveLoad.load_from_file(path_a)
	assert_fn.call(l1 != null, "HuntTwoCities: city A loaded back")
	if l1 != null:
		assert_fn.call(l1.state_hash() == w1.state_hash(), "HuntTwoCities: city A state hash matches after load")
		assert_fn.call(l1.funds == w1.funds, "HuntTwoCities: city A funds match after load")

	var l2: SimWorld = SaveLoad.load_from_file(path_b)
	assert_fn.call(l2 != null, "HuntTwoCities: city B loaded back")
	if l2 != null:
		assert_fn.call(l2.state_hash() == w2.state_hash(), "HuntTwoCities: city B state hash matches after load")
		assert_fn.call(l2.funds == w2.funds, "HuntTwoCities: city B funds match after load")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path_a))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path_b))
