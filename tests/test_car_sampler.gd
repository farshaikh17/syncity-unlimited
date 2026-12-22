class_name TestCarSampler
extends RefCounted
## Unit tests for CarSampler 1-per-20 trip sampling and 2,000-car MultiMesh frame update speed.


static func run(assert_fn: Callable) -> void:
	_test_trip_sampling_ratio(assert_fn)
	_test_2000_cars_step_perf(assert_fn)


static func _test_trip_sampling_ratio(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.traffic.trip_paths = [
		{"tiles": [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)] as Array[Vector2i], "trips": 200},
	]
	var sampler: CarSampler = CarSampler.new()
	sampler.setup(world)
	var per_car: int = int((world.tuning["traffic"] as Dictionary)["cars_per_trips"])
	assert_fn.call(sampler.get_car_count() == 200 / per_car, "200 trips are shown by one car per %d (%d cars)" % [per_car, sampler.get_car_count()])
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
