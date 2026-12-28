extends RefCounted
## Checks written by Gemini for sim/street_people.gd.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(not bool(StreetPeople.compute_footpath_people(1, 32.0, 3.0, 12.0, 2, "clear", "volcano", 1)["valid"]), "unknown frontage")
	assert_fn.call(not bool(StreetPeople.compute_footpath_people(1, 32.0, 3.0, 12.0, 2, "tornado", "shops", 1)["valid"]), "unknown weather")
	assert_fn.call(not bool(StreetPeople.compute_footpath_people(1, NAN, 3.0, 12.0, 2, "clear", "shops", 1)["valid"]), "NaN length")
	assert_fn.call(not bool(StreetPeople.compute_footpath_people(1, 32.0, 3.0, INF, 2, "clear", "shops", 1)["valid"]), "Inf hour")

	var zd: Dictionary = StreetPeople.compute_footpath_people(2, 0.0, 3.0, 12.0, 2, "clear", "shops", 2)
	var nd: Dictionary = StreetPeople.compute_footpath_people(3, -10.0, -2.0, 12.0, 2, "clear", "shops", 2)
	assert_fn.call(bool(zd["valid"]) and int(zd["total_people"]) == 0, "zero length -> 0")
	assert_fn.call(bool(nd["valid"]) and int(nd["total_people"]) == 0, "negative dims -> 0")

	var sum_ok: bool = true
	for k: String in ["homes", "shops", "offices", "industry", "park", "station", "waterfront", "school"]:
		var r: Dictionary = StreetPeople.compute_footpath_people(10, 48.0, 3.5, 16.0, 2, "clear", k, 2, true, true, 2, 42)
		if int(r["walk"]) + int(r["wait"]) + int(r["sit"]) + int(r["shop"]) != int(r["total_people"]):
			sum_ok = false
	assert_fn.call(sum_ok, "activities sum to total")

	var sh_day: Dictionary = StreetPeople.compute_footpath_people(20, 40.0, 4.0, 15.0, 2, "clear", "shops", 2, true, false, 2, 7)
	var sh_night: Dictionary = StreetPeople.compute_footpath_people(20, 40.0, 4.0, 3.0, 2, "clear", "shops", 2, true, false, 2, 7)
	assert_fn.call(int(sh_day["shop"]) > 0, "shoppers midday")
	assert_fn.call(int(sh_night["shop"]) == 0, "no shoppers at 3am")

	var st_rush: Dictionary = StreetPeople.compute_footpath_people(21, 40.0, 4.0, 8.0, 2, "clear", "station", 2, true, true, 2, 7)
	var pk_sun: Dictionary = StreetPeople.compute_footpath_people(22, 48.0, 4.0, 14.0, 6, "clear", "park", 2, true, false, 2, 7)
	var pk_rain: Dictionary = StreetPeople.compute_footpath_people(22, 48.0, 4.0, 14.0, 6, "heavy_rain", "park", 2, true, false, 2, 7)
	assert_fn.call(int(st_rush["wait"]) > 0, "station waiting commuters")
	assert_fn.call(int(pk_sun["sit"]) > 0, "sunny park sitters")
	assert_fn.call(int(pk_rain["sit"]) == 0, "no sitting in heavy rain")
	assert_fn.call(int(pk_rain["total_people"]) < int(pk_sun["total_people"]), "rain reduces crowd")

	var slow_seg: Dictionary = StreetPeople.compute_footpath_people(30, 200.0, 6.0, 17.0, 2, "clear", "station", 2, true, true, 0, 5)
	var high_seg: Dictionary = StreetPeople.compute_footpath_people(30, 200.0, 6.0, 17.0, 2, "clear", "station", 2, true, true, 2, 5)
	assert_fn.call(int(slow_seg["total_people"]) <= StreetPeople.QUALITY_MAX_PER_SEGMENT[0], "slow PC segment cap")
	assert_fn.call(int(slow_seg["total_people"]) < int(high_seg["total_people"]), "slow PC < high PC")

	var crowd: PackedInt32Array = PackedInt32Array()
	crowd.resize(100)
	for ci: int in range(100):
		crowd[ci] = 20
	var b_slow: PackedInt32Array = StreetPeople.apply_city_pedestrian_budget(crowd, 0)
	var sum_b: int = 0
	for bv: int in b_slow:
		sum_b += bv
	assert_fn.call(sum_b <= StreetPeople.QUALITY_MAX_VISIBLE_PEOPLE[0], "slow PC city cap enforced")

	var b_zero: PackedInt32Array = StreetPeople.apply_city_pedestrian_budget(crowd, 0, 0)
	var sum_z: int = 0
	for bz: int in b_zero:
		sum_z += bz
	assert_fn.call(sum_z == 0, "zero custom budget -> 0")

	var a: Dictionary = StreetPeople.compute_footpath_people(50, 32.0, 3.0, 18.0, 4, "cloudy", "waterfront", 1, true, false, 1, 99)
	var b: Dictionary = StreetPeople.compute_footpath_people(50, 32.0, 3.0, 18.0, 4, "cloudy", "waterfront", 1, true, false, 1, 99)
	assert_fn.call(a == b, "deterministic")

	var huge: Dictionary = StreetPeople.compute_footpath_people(1000000000, 1e9, 1e9, 1e6, 1000000000, "clear", "shops", 999, true, true, 999, 1000000000)
	assert_fn.call(bool(huge["valid"]) and int(huge["total_people"]) <= StreetPeople.QUALITY_MAX_PER_SEGMENT[2], "huge inputs bounded")
	assert_fn.call(int(a["walk"]) >= 0, "non-negative walk count")
