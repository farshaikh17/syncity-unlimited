class_name TestServiceRoadCoverage
extends RefCounted
## Tests that service coverage follows real road distance and traffic congestion (§11).


static func run(assert_fn: Callable) -> void:
	_test_disconnected_roads(assert_fn)
	_test_bridge_reconnects_coverage(assert_fn)
	_test_winding_road_distance(assert_fn)
	_test_traffic_congestion_reduces_reach(assert_fn)
	_test_query_helpers(assert_fn)
	_test_capacity_reachable_population_only(assert_fn)
	_test_city_options_and_save_load(assert_fn)


static func _test_disconnected_roads(assert_fn: Callable) -> void:
	var world := SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)

	# Road A: x from 2 to 20 at y=5
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(20, 5), "street")
	# Disconnected Road B: x from 2 to 20 at y=9 (no physical link to Road A)
	world.command_bus.place_road(Vector2i(2, 9), Vector2i(20, 9), "street")

	# Place police station on Road A at (2, 3) (adjacent to (2, 5), footprint 2x2, radius 24)
	world.command_bus.place_service(Vector2i(2, 3), "police_station")

	# Under default Euclidean circle mode, both road A and unlinked road B are covered
	var cov_circle_a: float = world.coverage_police_layer.get_value(6, 5)
	var cov_circle_b: float = world.coverage_police_layer.get_value(6, 9)
	assert_fn.call(cov_circle_a > 0.0, "Circle mode covers road A")
	assert_fn.call(cov_circle_b > 0.0, "Circle mode covers unlinked road B across open ground")

	# Now enable road-network following mode
	world.services.set_follow_roads(true, world)

	var cov_road_a: float = world.coverage_police_layer.get_value(6, 5)
	var cov_road_b: float = world.coverage_police_layer.get_value(6, 9)
	assert_fn.call(cov_road_a > 0.0, "Road mode gives full coverage along connected Road A (%.1f)" % cov_road_a)
	assert_fn.call(cov_road_b == 0.0, "Road mode gives 0.0 coverage to unlinked Road B because vehicles cannot drive there")

	assert_fn.call(world.is_service_road_connected(Vector2i(2, 3), Vector2i(6, 5)), "Station is road-connected to Road A")
	assert_fn.call(not world.is_service_road_connected(Vector2i(2, 3), Vector2i(6, 9)), "Station is not road-connected to Road B")


static func _test_bridge_reconnects_coverage(assert_fn: Callable) -> void:
	var world := SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)

	world.command_bus.place_road(Vector2i(2, 5), Vector2i(20, 5), "street")
	world.command_bus.place_road(Vector2i(2, 9), Vector2i(20, 9), "street")
	world.command_bus.place_service(Vector2i(2, 3), "police_station")
	world.services.set_follow_roads(true, world)

	# Initially Road B has 0 coverage
	assert_fn.call(world.coverage_police_layer.get_value(10, 9) == 0.0, "Disconnected Road B initially has 0 coverage")

	# Build a connecting bridge / cross road from (10, 5) to (10, 9)
	world.command_bus.place_road(Vector2i(10, 5), Vector2i(10, 9), "street")
	world.services.recompute(world)

	var cov_b_after: float = world.coverage_police_layer.get_value(10, 9)
	assert_fn.call(cov_b_after > 0.0, "Building a connecting road extends coverage to Road B across the link (%.1f)" % cov_b_after)
	assert_fn.call(world.is_service_road_connected(Vector2i(2, 3), Vector2i(10, 9)), "Road connection is now established")


static func _test_winding_road_distance(assert_fn: Callable) -> void:
	var world := SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)

	# Build a winding U-shaped road:
	# (2, 5) down to (2, 20) = 15 tiles
	# (2, 20) across to (12, 20) = 10 tiles
	# (12, 20) up to (12, 5) = 15 tiles
	# Total road distance = 40 tiles
	# Euclidean distance between (2, 5) and (12, 5) is only 10 tiles!
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(2, 20), "street")
	world.command_bus.place_road(Vector2i(2, 20), Vector2i(12, 20), "street")
	world.command_bus.place_road(Vector2i(12, 20), Vector2i(12, 5), "street")

	# Place clinic with radius 20 at (2, 3) (adjacent to (2, 5))
	world.command_bus.place_service(Vector2i(2, 3), "clinic") # radius 20

	# In circle mode, (12, 5) is at Euclidean dist 10 <= 20, so it gets covered
	var cov_circle: float = world.coverage_health_layer.get_value(12, 5)
	assert_fn.call(cov_circle > 0.0, "Circle mode covers (12, 5) because Euclidean dist is only 10 tiles")

	# In road mode, road distance is 40 tiles > radius 20, so coverage cannot reach (12, 5)
	world.services.set_follow_roads(true, world)
	var cov_road: float = world.coverage_health_layer.get_value(12, 5)
	assert_fn.call(cov_road == 0.0, "Road mode gives 0.0 coverage to (12, 5) because road detour is 40 tiles > radius 20")

	# But halfway down the U-bend at (2, 15) (distance 10 <= 20), coverage is present
	var cov_halfway: float = world.coverage_health_layer.get_value(2, 15)
	assert_fn.call(cov_halfway > 0.0, "Road mode covers (2, 15) which is within 10 road tiles (%.1f)" % cov_halfway)

	var road_dist: float = world.get_service_road_distance(Vector2i(2, 3), Vector2i(12, 5))
	assert_fn.call(road_dist >= 40.0, "Real road distance reflects the 40-tile detour (got %.1f)" % road_dist)


static func _test_traffic_congestion_reduces_reach(assert_fn: Callable) -> void:
	var world := SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)

	# Straight road of 30 tiles from (2, 5) to (32, 5)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(32, 5), "street")
	world.command_bus.place_service(Vector2i(2, 3), "fire_station") # radius 22
	world.services.set_follow_roads(true, world)

	# Free-flowing road: measure coverage at tile 6, 16 and 22
	var cov_clear_6: float = world.coverage_fire_layer.get_value(6, 5)
	var cov_clear_16: float = world.coverage_fire_layer.get_value(16, 5)
	var cov_clear_22: float = world.coverage_fire_layer.get_value(22, 5)
	assert_fn.call(cov_clear_6 > cov_clear_16 and cov_clear_16 > cov_clear_22 and cov_clear_22 > 0.0, "Clear road covers out to radius 22")

	# Measure travel time on clear road
	var travel_mins_clear: float = world.get_service_travel_minutes(Vector2i(2, 3), Vector2i(20, 5))
	assert_fn.call(travel_mins_clear > 0.0 and travel_mins_clear < 1.0, "Clear road response time is fast (%.2f mins)" % travel_mins_clear)

	# Now simulate heavy traffic jam along the road
	var eid: int = world.road_graph.get_edge_for_tile(Vector2i(10, 5))
	if eid >= 0:
		world.traffic.edge_volumes[eid] = 1600.0 # 4x capacity jam
	for x: int in range(2, 33):
		world.traffic_layer.set_value(x, 5, 255.0) # saturated traffic layer

	world.services.recompute(world)

	var cov_jam_6: float = world.coverage_fire_layer.get_value(6, 5)
	var cov_jam_22: float = world.coverage_fire_layer.get_value(22, 5)

	assert_fn.call(cov_jam_6 < cov_clear_6 and cov_jam_6 > 0.0, "Traffic jam reduces near coverage (clear %.1f > jam %.1f > 0.0)" % [cov_clear_6, cov_jam_6])
	assert_fn.call(cov_jam_22 == 0.0, "Traffic delay stops coverage from reaching tile 22 (clear %.1f, jam %.1f)" % [cov_clear_22, cov_jam_22])

	var travel_mins_jam: float = world.get_service_travel_minutes(Vector2i(2, 3), Vector2i(20, 5))
	assert_fn.call(travel_mins_jam > travel_mins_clear, "Traffic delay increases response travel minutes (jam %.2f > clear %.2f)" % [travel_mins_jam, travel_mins_clear])


static func _test_query_helpers(assert_fn: Callable) -> void:
	var world := SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)

	world.command_bus.place_road(Vector2i(5, 10), Vector2i(25, 10), "street")
	world.command_bus.place_service(Vector2i(5, 8), "elementary_school")
	world.services.set_follow_roads(true, world)

	# Direct queries
	var d_near: float = world.services.get_road_distance(Vector2i(5, 8), Vector2i(10, 10), world)
	var d_far: float = world.services.get_road_distance(Vector2i(5, 8), Vector2i(20, 10), world)
	assert_fn.call(d_near < d_far and d_near > 0.0, "get_road_distance correctly measures distance along roads (%.1f < %.1f)" % [d_near, d_far])

	var cov_val: float = world.services.get_road_coverage_at(Vector2i(10, 10), "education", world)
	assert_fn.call(cov_val > 0.0, "get_road_coverage_at returns positive coverage value (%.1f)" % cov_val)

	var connected: bool = world.services.is_road_connected(Vector2i(5, 8), Vector2i(20, 10), world)
	assert_fn.call(connected, "is_road_connected returns true for reachable tile")

	var disconnected: bool = world.services.is_road_connected(Vector2i(5, 8), Vector2i(40, 40), world)
	assert_fn.call(not disconnected, "is_road_connected returns false for unreachable tile")


static func _test_capacity_reachable_population_only(assert_fn: Callable) -> void:
	var world := SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)

	# Road A has clinic (capacity 1000) and small population (50)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(15, 5), "street")
	world.command_bus.zone_area(Rect2i(6, 6, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var def_small: Dictionary = world.building_registry.get_def("res_l_t1_1x1")
	var lot_a: Dictionary = world.lot_subdivider.get_lot_at(6, 6)
	if not lot_a.is_empty():
		world.spawn_building(int(lot_a["id"]), def_small, false)

	# Disconnected Road B has a massive tower (3000 residents)
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(15, 10), "street")
	world.command_bus.zone_area(Rect2i(6, 11, 4, 4), Zones.Type.RESIDENTIAL_HIGH)
	var def_tower: Dictionary = world.building_registry.get_def("res_h_t3_4x4")
	var lot_b: Dictionary = world.lot_subdivider.get_lot_at(6, 11)
	if not lot_b.is_empty():
		world.spawn_building(int(lot_b["id"]), def_tower, false)

	world.command_bus.place_service(Vector2i(2, 3), "clinic") # capacity 1000

	# When follow_roads is true, the massive tower on disconnected Road B cannot reach the clinic,
	# so it does NOT dilute the clinic's capacity for Road A residents!
	world.services.set_follow_roads(true, world)
	var cov_road_a: float = world.coverage_health_layer.get_value(6, 5)
	assert_fn.call(cov_road_a > 180.0, "Clinic operates at full capacity for Road A without dilution from unreachable tower (%.1f)" % cov_road_a)


static func _test_city_options_and_save_load(assert_fn: Callable) -> void:
	var world := SimWorld.new(42, 48, 48)
	assert_fn.call(not world.options.service_road_coverage, "service_road_coverage is false by default in options")
	assert_fn.call(not world.services.follow_roads, "follow_roads is false by default in services")

	# Enable option via CityOptions.set_value
	CityOptions.set_value(world, "service_road_coverage", true)
	assert_fn.call(world.options.service_road_coverage, "service_road_coverage is true after set_value")
	assert_fn.call(world.services.follow_roads, "services.follow_roads is true after option set")

	var dict: Dictionary = CityOptions.read(world)
	assert_fn.call(bool(dict.get("service_road_coverage", false)), "CityOptions.read includes service_road_coverage")

	# Test save and load round trip
	var saved: Dictionary = SaveLoad.save_to_dict(world)
	var loaded: SimWorld = SaveLoad.load_from_dict(saved)
	assert_fn.call(loaded.options.service_road_coverage, "Loaded city preserves service_road_coverage option")
	assert_fn.call(loaded.services.follow_roads, "Loaded city services preserves follow_roads state")
