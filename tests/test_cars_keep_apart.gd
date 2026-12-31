class_name TestCarsKeepApart
extends RefCounted
## Vehicles going the same way don't drive through each other, and traffic keeps moving while they keep their distance.
## Crossing paths at junctions without lights are not covered.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = LookCity.build()
	for m: int in range(2):
		world.traffic.step(world)
	var cars: CarSampler = CarSampler.new()
	cars.setup(world)
	var n: int = cars.get_car_count()
	assert_fn.call(n > 100, "Cars apart: the test city has traffic (%d)" % n)
	var driven: float = 0.0
	var seen: int = 0
	var into: int = 0
	var last: PackedFloat32Array = PackedFloat32Array()
	last.resize(n)
	for step: int in range(1500):
		for i: int in range(n):
			last[i] = cars._car_dist[i]
		cars.step_animation(0.1)
		for i: int in range(n):
			driven += maxf(0.0, cars._car_dist[i] - last[i])
		if step < 200 or step % 25 != 0:
			continue
		var on_road: Array[Array] = []
		for i: int in range(n):
			if cars._car_place[i] < 0:
				continue
			var pts: PackedVector3Array = cars._routes[cars._car_route[i]]["pts"]
			var seg: int = cars._car_seg[i]
			on_road.append([cars.get_car_position(i), (pts[seg + 1] - pts[seg]).normalized(), VehicleModels.body_length(cars._car_body[i] as VehicleModels.Body)])
		seen += on_road.size()
		for a: int in range(on_road.size()):
			for b: int in range(a + 1, on_road.size()):
				var off: Vector3 = (on_road[b][0] as Vector3) - (on_road[a][0] as Vector3)
				var fwd: Vector3 = on_road[a][1]
				if off.length_squared() > 100.0 or absf(off.y) > 2.0 or fwd.dot(on_road[b][1] as Vector3) < 0.8:
					continue
				if absf(off.x * fwd.z - off.z * fwd.x) < 1.3 and absf(off.dot(fwd)) < (float(on_road[a][2]) + float(on_road[b][2])) * 0.5 - 0.3:
					into += 1
	var share: float = float(into) / float(maxi(1, seen))
	assert_fn.call(share < 0.01, "Cars apart: fewer than 1 in 100 are ever in the back of another (%.2f in 100)" % (share * 100.0))
	assert_fn.call(driven > float(n) * 500.0, "Cars apart: and the traffic keeps moving (%d m each)" % int(driven / float(n)))
	cars.free()
