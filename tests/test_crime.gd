class_name TestCrime
extends RefCounted
## Tests for sim/crime.gd. Every expected number is worked out by hand from the rule:
## base + 7.5 a density level + 0.2 for each point of land value missing from 255 - 0.8 a point of police, times the rules.

const SPOT: Vector2i = Vector2i(16, 16)


static func run(check: Callable) -> void:
	_single_tile(check)
	_limits(check)
	_rows(check)
	_slums(check)
	_casinos(check)
	_city_rule(check)


## A flat world where every tile has land value 205, so that the empty tile's crime is base + 10.
static func _world() -> SimWorld:
	var w: SimWorld = SimWorld.new(5, 32, 32)
	w.land_value_layer.raw_floats().fill(205.0)
	w.coverage_police_layer.raw_floats().fill(0.0)
	return w


static func _base(w: SimWorld) -> float:
	return float((w.tuning["crime"] as Dictionary)["base"])


static func _at(w: SimWorld, t: Vector2i) -> float:
	return w.crime_layer.get_value(t.x, t.y)


static func _single_tile(check: Callable) -> void:
	var w: SimWorld = _world()
	var empty: float = _base(w) + 10.0
	CrimeSystem.step_month(w)
	check.call(is_equal_approx(_at(w, SPOT), empty), "Crime: an empty tile has the base and what its land value adds (%.1f)" % _at(w, SPOT))

	w.land_value_layer.set_value(SPOT.x, SPOT.y, 155.0)
	CrimeSystem.step_month(w)
	check.call(is_equal_approx(_at(w, SPOT), empty + 10.0), "Crime: 50 points less land value add 10")

	w.land_value_layer.set_value(SPOT.x, SPOT.y, 205.0)
	w.buildings[1] = {"density": 2}
	w.tile_to_building[SPOT.y * w.width + SPOT.x] = 1
	CrimeSystem.step_month(w)
	check.call(is_equal_approx(_at(w, SPOT), empty + 15.0), "Crime: a building of density 2 adds 15")
	check.call(is_equal_approx(_at(w, SPOT + Vector2i(1, 0)), empty), "Crime: the building does not change the tile next door")

	w.coverage_police_layer.set_value(SPOT.x, SPOT.y, 10.0)
	CrimeSystem.step_month(w)
	check.call(is_equal_approx(_at(w, SPOT), empty + 7.0), "Crime: 10 points of police take 8 away")


static func _limits(check: Callable) -> void:
	var w: SimWorld = _world()
	w.coverage_police_layer.set_value(SPOT.x, SPOT.y, 255.0)
	CrimeSystem.step_month(w)
	check.call(_at(w, SPOT) == 0.0, "Crime: full police cover brings it to 0, never below")
	w.buildings[1] = {"density": 100}
	w.tile_to_building[SPOT.y * w.width + SPOT.x + 1] = 1
	CrimeSystem.step_month(w)
	check.call(_at(w, SPOT + Vector2i(1, 0)) == 255.0, "Crime: never above 255")


## The month is worked out in strips of rows, so the strips together must give the same city.
static func _rows(check: Callable) -> void:
	var whole: SimWorld = _world()
	var strips: SimWorld = _world()
	for w: SimWorld in [whole, strips] as Array[SimWorld]:
		w.slums.homes[Vector2i(8, 10)] = 0
		w.services.service_buildings[1] = {"def_id": "casino", "origin": Vector2i(20, 9), "size": Vector2i(3, 3)}
	CrimeSystem.step_month(whole)
	strips.crime_layer.raw_floats().fill(99.0)
	CrimeSystem.step_rows(strips, 0, 10)
	check.call(_at(strips, Vector2i(4, 9)) != 99.0 and _at(strips, Vector2i(4, 10)) == 99.0, "Crime: a strip changes only its own rows")
	CrimeSystem.step_rows(strips, 10, 11)
	CrimeSystem.step_rows(strips, 11, 32)
	check.call(strips.crime_layer.raw_floats() == whole.crime_layer.raw_floats(), "Crime: strips give the same result as the whole map at once")


static func _slums(check: Callable) -> void:
	var w: SimWorld = _world()
	var empty: float = _base(w) + 10.0
	w.slums.homes[SPOT] = 0
	CrimeSystem.step_month(w)
	check.call(is_equal_approx(_at(w, SPOT + Vector2i(2, 2)), empty + 3.0), "Crime: a slum adds 3 up to two tiles away")
	check.call(is_equal_approx(_at(w, SPOT + Vector2i(3, 0)), empty), "Crime: a slum changes nothing three tiles away")
	w.slums.homes[SPOT + Vector2i(1, 0)] = 0
	CrimeSystem.step_month(w)
	check.call(is_equal_approx(_at(w, SPOT), empty + 6.0), "Crime: two slum homes add up")


static func _casinos(check: Callable) -> void:
	var w: SimWorld = _world()
	var empty: float = _base(w) + 10.0
	w.services.service_buildings[1] = {"def_id": "casino", "origin": Vector2i(14, 14), "size": Vector2i(3, 3)}
	CrimeSystem.step_month(w)
	check.call(is_equal_approx(_at(w, Vector2i(2, 14)), empty + 8.0), "Crime: a casino adds 8 up to 12 tiles away")
	check.call(is_equal_approx(_at(w, Vector2i(1, 14)), empty), "Crime: a casino changes nothing 13 tiles away")
	w.services.service_buildings[1] = {"def_id": "casino_resort", "origin": Vector2i(14, 14), "size": Vector2i(5, 5)}
	CrimeSystem.step_month(w)
	check.call(is_equal_approx(_at(w, Vector2i(1, 14)), empty + 8.0), "Crime: a casino resort reaches further")
	w.services.service_buildings[1] = {"def_id": "library", "origin": Vector2i(14, 14), "size": Vector2i(3, 3)}
	CrimeSystem.step_month(w)
	check.call(is_equal_approx(_at(w, Vector2i(14, 14)), empty), "Crime: a library adds none")


static func _city_rule(check: Callable) -> void:
	var w: SimWorld = _world()
	CrimeSystem.step_month(w)
	var before: float = _at(w, SPOT)
	w.policies.set_active("neighbourhood_watch", true)
	var points: float = float(w.policies.get_def("neighbourhood_watch").get("effects", {}).get("crime", 0.0))
	CrimeSystem.step_month(w)
	check.call(points < 0.0 and is_equal_approx(_at(w, SPOT), before * (1.0 + points)), "Crime: Neighbourhood Watch lowers it by its own share (%.0f%%)" % (points * -100.0))
