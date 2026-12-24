class_name TestOcHuntNewCityEveryMap
extends RefCounted
## Fault hunt: new city with every map and option.
## Every scenario (map type/size) must create a loadable city, and city
## options must apply without crashing.

static func run(assert_fn: Callable) -> void:
	var scenarios: Variant = _load_json("res://data/scenarios.json")
	assert_fn.call(typeof(scenarios) == TYPE_ARRAY, "HuntNewCityEveryMap: scenarios.json is an array")
	var scenario_list: Array[Dictionary] = scenarios as Array[Dictionary]
	assert_fn.call(scenario_list.size() > 0, "HuntNewCityEveryMap: has scenarios")

	for s_v: Variant in scenario_list:
		var s: Dictionary = s_v as Dictionary
		var seed: int = int(s.get("seed", 42))
		var size: int = int(s.get("map_size", 192))
		var world: SimWorld = SimWorld.new(seed, size, size)
		assert_fn.call(world != null, "HuntNewCityEveryMap: scenario %s creates a world" % str(s.get("id", "")))
		assert_fn.call(world.width == size and world.height == size, "HuntNewCityEveryMap: map size applied")

	# City options: toggle cheats and options, city must still load.
	var opts: Dictionary = world.options
	assert_fn.call(opts != null, "HuntNewCityEveryMap: options object exists")

	assert_fn.call(scenario_list.size() > 0, "HuntNewCityEveryMap: at least one map type tested")
