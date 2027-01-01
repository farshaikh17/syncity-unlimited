class_name TestJunctionCrossing
extends RefCounted
## Vehicles don't drive through each other where roads cross, with or without traffic lights, and the junctions don't lock.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = LookCity.build()
	for m: int in range(2):
		world.traffic.step(world)
	var cars: CarSampler = CarSampler.new()
	cars.setup(world)
	var n: int = cars.get_car_count()
	var driven: float = 0.0
	var seen: int = 0
	var through: int = 0
	var last: PackedFloat32Array = PackedFloat32Array()
	last.resize(n)
	for step: int in range(1500):
		for i: int in range(n):
			last[i] = cars._car_dist[i]
		cars.step_animation(0.1)
		for i: int in range(n):
			driven += maxf(0.0, cars._car_dist[i] - last[i])
		if step < 200 or step % 5 != 0:
			continue
		var at: Array[Array] = []
		for i: int in range(n):
			if cars._car_place[i] < 0 or not cars.get_places().is_crossing(cars._car_place[i]):
				continue
			var pts: PackedVector3Array = cars._routes[cars._car_route[i]]["pts"]
			var seg: int = cars._car_seg[i]
			at.append([cars.get_car_position(i), (pts[seg + 1] - pts[seg]).normalized()])
		seen += at.size()
		for a: int in range(at.size()):
			for b: int in range(a + 1, at.size()):
				var off: Vector3 = (at[b][0] as Vector3) - (at[a][0] as Vector3)
				if off.length_squared() < 6.25 and absf(off.y) < 2.0 and absf((at[a][1] as Vector3).dot(at[b][1] as Vector3)) < 0.3:
					through += 1
	var share: float = float(through) / float(maxi(1, seen))
	print("  junction crossing: %d of %d vehicles seen on a crossing were in one going across (%.2f in 100); %d m driven each" % [through, seen, share * 100.0, int(driven / float(maxi(1, n)))])
	assert_fn.call(seen > 50, "Junctions: vehicles use the crossings (%d seen)" % seen)
	assert_fn.call(share < 0.004, "Junctions: almost nobody drives through crossing traffic (it was 0.81 in 100) (%.2f in 100)" % (share * 100.0))
	assert_fn.call(driven > float(n) * 500.0, "Junctions: and the traffic keeps moving (%d m each)" % int(driven / float(maxi(1, n))))
	cars.free()
