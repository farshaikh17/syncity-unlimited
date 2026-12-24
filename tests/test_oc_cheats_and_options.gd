class_name TestOCCheatsAndOptions
extends RefCounted
## V3-832 each cheat and city option works on and off: every cheat flag flips through the command
## bus, and every city option can be set and read back.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 64, 64)
	assert_fn.call(not world.cheats.any_on() and not world.cheats.used, "Cheats: a new city has no cheat on")

	# Every cheat flag flips on and off through set_flag.
	for flag: String in ["unlimited_money", "unlimited_power", "unlimited_water", "high_demand"]:
		assert_fn.call(world.cheats.set_flag(world, flag, true), "Cheats: %s can be switched on" % flag)
		assert_fn.call(world.cheats.any_on(), "Cheats: something is on after switching %s" % flag)
		assert_fn.call(world.cheats.set_flag(world, flag, false), "Cheats: %s can be switched off" % flag)
	assert_fn.call(not world.cheats.any_on(), "Cheats: all flags are off again")

	# Unlimited money keeps the city rich.
	assert_fn.call(world.cheats.set_flag(world, "unlimited_money", true), "Cheats: unlimited money switches on")
	world.cheats.apply(world)
	assert_fn.call(world.funds >= 500_000_000, "Cheats: unlimited money makes the city rich (%d)" % world.funds)
	world.cheats.set_flag(world, "unlimited_money", false)

	# Every city option can be set and read back through CityOptions.
	var option_keys: Array[String] = ["growth", "future", "resources_run_out", "small_streets", "homelessness", "slums", "road_wear", "parking", "beginner"]
	for key: String in option_keys:
		var before: Dictionary = CityOptions.read(world)
		var old: Variant = before.get(key)
		var new_value: Variant
		if key == "future":
			var modes: Array[String] = ["later", "now", "never"]
			var idx: int = modes.find(old)
			new_value = modes[(idx + 1) % 3]
		else:
			new_value = not old if old is bool else (1 if int(old) == 0 else 0)
		CityOptions.set_value(world, key, new_value)
		var after: Dictionary = CityOptions.read(world)
		assert_fn.call(after.get(key) != old, "Options: %s flips (%s -> %s)" % [key, str(old), str(after.get(key))])
		CityOptions.set_value(world, key, old)

	# Disasters, weather and resign are options too.
	CityOptions.set_value(world, "disasters", 3)
	assert_fn.call(CityOptions.read(world).get("disasters") == 3, "Options: disasters can be set to 3")
	CityOptions.set_value(world, "disasters", 0)
	CityOptions.set_value(world, "weather", false)
	assert_fn.call(CityOptions.read(world).get("weather") == false, "Options: weather can be switched off")
	CityOptions.set_value(world, "weather", true)
	CityOptions.set_value(world, "can_resign", false)
	assert_fn.call(CityOptions.read(world).get("can_resign") == false, "Options: resign can be switched off")
	CityOptions.set_value(world, "can_resign", true)
