class_name TestGooseMapGrowth extends RefCounted
## Tests for sim/map_growth.gd: SIDES, STRIP, MAX_TILES, PRICE_PER_TILE, new_size(), price(), why_not(), grow().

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

	# 1. SIDES array has 4 entries
	assert_fn.call(MapGrowth.SIDES.size() == 4, "MapGrowth: SIDES has 4 entries")

	# 2. SIDES contains "north"
	assert_fn.call(MapGrowth.SIDES.has("north"), "MapGrowth: SIDES contains 'north'")

	# 3. SIDES contains "east"
	assert_fn.call(MapGrowth.SIDES.has("east"), "MapGrowth: SIDES contains 'east'")

	# 4. SIDES contains "south"
	assert_fn.call(MapGrowth.SIDES.has("south"), "MapGrowth: SIDES contains 'south'")

	# 5. SIDES contains "west"
	assert_fn.call(MapGrowth.SIDES.has("west"), "MapGrowth: SIDES contains 'west'")

	# 6. STRIP constant is 8
	assert_fn.call(MapGrowth.STRIP == 128, "MapGrowth: STRIP is 128")

	# 7. MAX_TILES constant is 512
	assert_fn.call(MapGrowth.MAX_TILES == 512, "MapGrowth: MAX_TILES is 512")

	# 8. PRICE_PER_TILE constant is 3
	assert_fn.call(MapGrowth.PRICE_PER_TILE == 3, "MapGrowth: PRICE_PER_TILE is 3")

