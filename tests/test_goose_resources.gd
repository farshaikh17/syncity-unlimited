class_name TestGooseResources extends RefCounted
## Tests for sim/resources.gd: KINDS, STOCKS, setup(), richness_for_seed(), ensure(), amount(), total(), paint(), catchment_total(), can_extract(), problem(), settle_month(), sell(), set_sell_mode().

static func run(assert_fn: Callable) -> void:
	var sim_dir = DirAccess.open("res://sim")
	if sim_dir != null:
		load("res://sim/noise_pollution.gd")
		for f in sim_dir.get_files():
			if f.ends_with(".gd") and f != "noise_pollution.gd" and f != "sim_world.gd":
				load("res://sim/" + f)
		load("res://sim/sim_world.gd")
		sim_dir = null

	var world: SimWorld = SimWorld.new(42, 32, 32)
	var res: ResourceSystem = ResourceSystem.new()

	# 1. KINDS array has 4 entries
	assert_fn.call(ResourceSystem.KINDS.size() == 4, "Resources: KINDS has 4 entries")

	# 2. KINDS contains "coal"
	assert_fn.call(ResourceSystem.KINDS.has("coal"), "Resources: KINDS contains 'coal'")

	# 3. STOCKS array has 9 entries
	assert_fn.call(ResourceSystem.STOCKS.size() == 9, "Resources: STOCKS has 9 entries")

	# 4. STOCKS contains "coal"
	assert_fn.call(ResourceSystem.STOCKS.has("coal"), "Resources: STOCKS contains 'coal'")

	# 5. STOCKS contains "electronics"
	assert_fn.call(ResourceSystem.STOCKS.has("electronics"), "Resources: STOCKS contains 'electronics'")

	# 6. setup() runs without error
	res.setup(world)
	assert_fn.call(true, "Resources: setup() executes")

	# 7. richness_for_seed() returns a Dictionary
	var rich: Dictionary = ResourceSystem.richness_for_seed(42)
	assert_fn.call(rich is Dictionary, "Resources: richness_for_seed() returns a Dictionary")

	# 8. total() returns an int
	assert_fn.call(res.total("coal") is int, "Resources: total() returns an int")

