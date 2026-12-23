extends RefCounted
## The map editor starts from flat, empty land that is still free to shape.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.begin_in_spring()
	TerrainTools.flatten(world)
	var low: float = INF
	var high: float = -INF
	for h: float in world.terrain.heights:
		low = minf(low, h)
		high = maxf(high, h)
	assert_fn.call(is_equal_approx(low, high) and low > world.terrain.sea_level, "Own land starts flat and dry")
	assert_fn.call(world.wide.forest_count == 0, "Own land starts without forests")
	assert_fn.call(not TerrainTools.is_founded(world), "Shaping own land is still free")
	var dug: Dictionary = TerrainTools.apply(world, TerrainTools.Tool.LAKE, Vector2i(20, 20), 3)
	assert_fn.call(bool(dug["ok"]) and world.terrain.is_water_tile(20, 20), "A lake can be dug on it")
