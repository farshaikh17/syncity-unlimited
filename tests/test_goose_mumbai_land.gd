class_name TestGooseMumbaiLand extends RefCounted
## Tests for sim/mumbai_land.gd: shared, size, height.

static func run(assert_fn: Callable) -> void:
	# 1. shared() returns a MumbaiLand instance.
	var land: MumbaiLand = MumbaiLand.shared()
	assert_fn.call(land != null, "Mumbai Land: shared() returns an instance")

	# 2. shared() returns the same instance (singleton).
	assert_fn.call(MumbaiLand.shared() == land, "Mumbai Land: shared() is a singleton")

	# 3. size.x is positive (map data loaded).
	assert_fn.call(land.size.x > 0, "Mumbai Land: size.x is positive")

	# 4. size.y is positive (map data loaded).
	assert_fn.call(land.size.y > 0, "Mumbai Land: size.y is positive")

	# 5. height(0, 0) returns a finite value.
	var h00: float = land.height(0, 0)
	assert_fn.call(h00 > -1000.0 and h00 < 1000.0, "Mumbai Land: height(0, 0) is finite")

	# 6. height() is deterministic (same input, same output).
	assert_fn.call(land.height(0, 0) == h00, "Mumbai Land: height() is deterministic")

	# 7. height() at a different position is also finite.
	var h11: float = land.height(10, 10)
	assert_fn.call(h11 > -1000.0 and h11 < 1000.0, "Mumbai Land: height(10, 10) is finite")

	# 8. Heights are not all identical (real terrain, not flat).
	var all_same: bool = true
	for y: int in range(0, land.size.y, 16):
		for x: int in range(0, land.size.x, 16):
			if land.height(x, y) != h00:
				all_same = false
				break
		if not all_same:
			break
	assert_fn.call(not all_same, "Mumbai Land: heights are not all identical")
