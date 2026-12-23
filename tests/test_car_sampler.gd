class_name TestCarSampler
extends RefCounted
## Unit tests for CarSampler 1-per-20 trip sampling and 2,000-car MultiMesh frame update speed.


static func run(assert_fn: Callable) -> void:
	_test_trip_sampling_ratio(assert_fn)
	_test_2000_cars_step_perf(assert_fn)
	_test_queue_at_red(assert_fn)
	_test_lamps_match(assert_fn)
	_test_going_home(assert_fn)
	_test_indian_streets(assert_fn)


## A crossing with traffic lights and full streets both ways.
static func _crossing(trips: int) -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(2, 20), Vector2i(42, 20), "road")
	world.command_bus.place_road(Vector2i(20, 2), Vector2i(20, 42), "road")
	world.command_bus.set_junction(Vector2i(20, 20), "lights")
	var east: Array[Vector2i] = []
	var south: Array[Vector2i] = []
	for i: int in range(2, 43):
		east.append(Vector2i(i, 20))
		south.append(Vector2i(20, i))
	world.traffic.trip_paths = [{"tiles": east, "trips": trips}, {"tiles": south, "trips": trips}]
	return world


static func _test_queue_at_red(assert_fn: Callable) -> void:
	var sampler: CarSampler = CarSampler.new()
	sampler.setup(_crossing(180))
	var red: int = 0
	var closest: float = INF
	var before: PackedFloat32Array = sampler._car_dist.duplicate()
	var moved: Dictionary = {}
	for step: int in range(1200):
		sampler.step_animation(0.05)
		var waiting: int = 0
		var at: Dictionary = {} # route -> places along it
		for i: int in range(sampler.get_car_count()):
			if sampler._car_wait[i] < 0.0:
				waiting += 1
			if absf(sampler._car_dist[i] - before[i]) > 30.0:
				moved[i] = true
			if sampler._car_place[i] >= 0 and sampler._car_dist[i] > 12.0: # further back they are still pulling out
				var list: Array = at.get(sampler._car_route[i], []) as Array
				list.append(sampler._car_dist[i])
				at[sampler._car_route[i]] = list
		red = maxi(red, waiting)
		for list_v: Variant in at.values():
			var list: Array = list_v as Array
			list.sort()
			for k: int in range(1, list.size()):
				closest = minf(closest, float(list[k]) - float(list[k - 1]))
	assert_fn.call(red >= 4, "Cars line up at a red light (%d at once)" % red)
	assert_fn.call(closest > CarSampler.CAR_LENGTH_M, "Cars in one lane never drive through each other (closest %.1f m)" % closest)
	var stuck: int = 0
	for i: int in range(sampler.get_car_count()):
		stuck += int(sampler._car_place[i] >= 0 and not moved.has(i))
	assert_fn.call(stuck == 0, "Every car on the road gets through in a minute (%d stuck)" % stuck)
	sampler.free()


static func _test_going_home(assert_fn: Callable) -> void:
	var clock: DayNightController = DayNightController.new()
	var sampler: CarSampler = CarSampler.new()
	sampler.day_night = clock
	for time: float in [8.0 / 24.0, 17.3 / 24.0]:
		clock.time_of_day = time
		sampler.setup(_crossing(60))
		for step: int in range(1600):
			sampler.step_animation(0.05)
		var home: int = 0
		for i: int in range(sampler.get_car_count()):
			home += int(bool(sampler.car_trip(i).get("homeward", false)))
		assert_fn.call(home == (0 if time < 0.5 else sampler.get_car_count()), "At %d o'clock the drivers go %s (%d of %d on the way home)" % [int(time * 24.0), "to work" if time < 0.5 else "home", home, sampler.get_car_count()])
	sampler.free()
	clock.free()


static func _test_trip_sampling_ratio(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	var tiles: Array[Vector2i] = []
	for x: int in range(1, 31):
		tiles.append(Vector2i(x, 1))
	world.traffic.trip_paths = [{"tiles": tiles, "trips": 120}]
	var sampler: CarSampler = CarSampler.new()
	sampler.setup(world)
	var per_car: int = int((world.tuning["traffic"] as Dictionary)["cars_per_trips"])
	assert_fn.call(sampler.get_car_count() == 120 / per_car, "120 trips are shown by one car per %d (%d cars)" % [per_car, sampler.get_car_count()])
	world.traffic.trip_paths = [{"tiles": tiles, "trips": 1200}]
	sampler.rebuild_from_traffic()
	assert_fn.call(sampler.get_car_count() > 120 / per_car and sampler.get_car_count() < 60, "An overloaded road is full, but not packed solid (%d cars on 30 tiles)" % sampler.get_car_count())
	sampler.free()


static func _test_2000_cars_step_perf(assert_fn: Callable) -> void:
	var sampler: CarSampler = CarSampler.new()
	var pts: PackedVector3Array = PackedVector3Array([Vector3(0, 2, 0), Vector3(100, 2, 0), Vector3(100, 2, 100)])
	sampler.populate_synthetic(2000, pts)
	var t0: int = Time.get_ticks_usec()
	sampler.step_animation(0.016)
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("  [PERF] 2,000 sampled cars step: %.2f ms" % ms)
	assert_fn.call(sampler.get_car_count() == 2000, "CarSampler supports 2,000 MultiMesh cars")
	assert_fn.call(ms < 16.6, "2,000-car step finishes well within 60 fps frame budget (%.2f ms)" % ms)
	sampler.free()


## The lamp a driver sees is always the answer the cars get.
static func _test_lamps_match(assert_fn: Callable) -> void:
	var world: SimWorld = _crossing(400)
	var places: LanePlaces = LanePlaces.new()
	places.reset(world)
	var light: int = 20 * world.width + 20
	var from_west: int = LanePlaces.place(Vector2i(19, 20), Vector3.RIGHT, false, world.width)
	var from_north: int = LanePlaces.place(Vector2i(20, 19), Vector3.BACK, false, world.width)
	var wrong: int = 0
	var seen: Array[int] = [0, 0, 0]
	for i: int in range(200):
		places.advance(0.1)
		var go: Array[bool] = [places.is_green(from_west, light * 8), places.is_green(from_north, light * 8)]
		go[0] = places.is_green(from_west, light * 8) # both roads have asked now
		for across: int in range(2):
			seen[places.lamp(light, across)] += 1
			if (places.lamp(light, across) == 2) != go[across]:
				wrong += 1
	assert_fn.call(places.light_tiles() == [light] and wrong == 0, "Traffic light lamps show what the cars obey (%d wrong)" % wrong)
	assert_fn.call(seen.min() > 0, "A light shows red, amber and green in turn %s" % str(seen))
	places.advance(5.0)
	places.is_green(from_west, light * 8)
	assert_fn.call(places.lamp(light, 0) == 2 and places.lamp(light, 1) == 0, "A light is green for the only road with traffic")


static func _test_indian_streets(assert_fn: Callable) -> void:
	var counts: Array[int] = []
	for theme: String in [CityThemes.CLASSIC, "indian"]:
		var world: SimWorld = _crossing(400)
		world.wide.city_theme = theme
		var sampler: CarSampler = CarSampler.new()
		sampler.setup(world)
		var autos: int = 0
		for body: int in sampler._car_body:
			autos += 1 if body == VehicleModels.Body.AUTO_RICKSHAW else 0
		counts.append(autos)
		sampler.free()
	assert_fn.call(counts[0] == 0 and counts[1] > 0, "Auto-rickshaws drive in Indian cities only (%s)" % str(counts))
