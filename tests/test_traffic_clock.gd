class_name TestTrafficClock
extends RefCounted
## Rush hours, and the airport and seaport.


static func run(assert_fn: Callable) -> void:
	var night: float = TrafficClock.share(0.1)
	var morning: float = TrafficClock.share(8.0 / 24.0)
	var noon: float = TrafficClock.share(0.5)
	var evening: float = TrafficClock.share(17.3 / 24.0)
	assert_fn.call(morning > noon and noon > night, "Streets are busiest in the morning rush, quieter at noon, quietest at night (%.2f %.2f %.2f)" % [morning, noon, night])
	assert_fn.call(evening > noon, "The evening rush is busier than noon")
	assert_fn.call(morning <= 1.0 and night >= TrafficClock.NIGHT, "The share of cars stays between night level and 1")
	assert_fn.call(TrafficClock.is_rush_hour(8.0 / 24.0) and not TrafficClock.is_rush_hour(0.5), "Rush hours are 7-9 and 16:30-18:30")

	var world: SimWorld = SimWorld.new(1, 32, 32)
	var air: Dictionary = world.services.defs.get("airport", {}) as Dictionary
	var port: Dictionary = world.services.defs.get("seaport", {}) as Dictionary
	assert_fn.call(int(air.get("limit_offices", 0)) == 1500 and int(air.get("limit_shops", 0)) == 500, "The airport raises the office and shop limits")
	assert_fn.call(int(port.get("limit_industry", 0)) == 1500, "The seaport raises the industry limit")
	var fallback: int = LandmarkBuilder.get_mesh("unknown", Vector2i(2, 2), 8.0).surface_get_array_len(0)
	assert_fn.call(LandmarkBuilder.get_mesh("airport", Vector2i(7, 5), 8.0).surface_get_array_len(0) > fallback * 2, "The airport has its own model")
	assert_fn.call(LandmarkBuilder.get_mesh("seaport", Vector2i(5, 4), 8.0).surface_get_array_len(0) > fallback * 2, "The seaport has its own model")
