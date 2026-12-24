class_name TestGooseTrafficClock
extends RefCounted
## Tests for sim/traffic_clock.gd: share, is_rush_hour.

static func run(assert_fn: Callable) -> void:
	# share: midnight is at the NIGHT minimum (0.25)
	var s_midnight: float = TrafficClock.share(0.0)
	assert_fn.call(s_midnight >= 0.25 and s_midnight <= 1.0, "Traffic Clock: share(midnight) in valid range")

	# share: morning rush hour peaks at 1.0
	var s_8am: float = TrafficClock.share(8.0 / 24.0)
	assert_fn.call(s_8am == 1.0, "Traffic Clock: share(8am) is 1.0")

	# share: evening rush hour peaks at 1.0
	var s_530pm: float = TrafficClock.share(17.3 / 24.0)
	assert_fn.call(s_530pm == 1.0, "Traffic Clock: share(5:30pm) is 1.0")

	# share: noon is busier than midnight
	var s_noon: float = TrafficClock.share(0.5)
	assert_fn.call(s_noon > s_midnight, "Traffic Clock: share(noon) > share(midnight)")

	# is_rush_hour: 8am is rush hour (7-9)
	assert_fn.call(TrafficClock.is_rush_hour(8.0 / 24.0) == true, "Traffic Clock: 8am is rush hour")

	# is_rush_hour: 5pm is rush hour (16.5-18.5)
	assert_fn.call(TrafficClock.is_rush_hour(17.0 / 24.0) == true, "Traffic Clock: 5pm is rush hour")

	# is_rush_hour: midnight is not rush hour
	assert_fn.call(TrafficClock.is_rush_hour(0.0) == false, "Traffic Clock: midnight is not rush hour")

	# is_rush_hour: noon is not rush hour
	assert_fn.call(TrafficClock.is_rush_hour(0.5) == false, "Traffic Clock: noon is not rush hour")

