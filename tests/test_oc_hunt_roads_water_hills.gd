class_name TestOCHuntRoadsWaterHills
extends RefCounted
## Fault hunt: roads must not be placeable on water or on terrain too steep to build on.
## A new player expects roads to stop at the shoreline and at cliff faces.

static func run(assert_fn: Callable) -> void:
	_test_road_on_water_is_rejected(assert_fn)
	_test_road_on_steep_land_is_rejected(assert_fn)


## Sets all four corners of a tile to a given height, making the tile read at that height.
static func _set_tile_height(world: SimWorld, tx: int, ty: int, h: float) -> void:
	world.terrain.set_corner_height(tx, ty, h)
	world.terrain.set_corner_height(tx + 1, ty, h)
	world.terrain.set_corner_height(tx, ty + 1, h)
	world.terrain.set_corner_height(tx + 1, ty + 1, h)


static func _test_road_on_water_is_rejected(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 48, 48)
	world.terrain.heights.fill(2.0) # dry land everywhere
	# Flood a rectangle: below sea_level (0.0) becomes water.
	for y: int in range(20, 28):
		for x: int in range(10, 38):
			_set_tile_height(world, x, y, -1.0)
	assert_fn.call(world.terrain.is_water_tile(20, 24), "Flooded tiles read as water")
	world.funds = 1000000
	var ok: bool = world.command_bus.place_road(Vector2i(10, 24), Vector2i(37, 24), "street")
	assert_fn.call(not ok, "A road along a flooded row is rejected (water tiles)")
	# A road that only touches water at one end should also fail.
	ok = world.command_bus.place_road(Vector2i(5, 24), Vector2i(15, 24), "street")
	assert_fn.call(not ok, "A road crossing into water is rejected")


static func _test_road_on_steep_land_is_rejected(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 48, 48, Tuning.DEFAULT_PATH)
	world.terrain.heights.fill(2.0)
	# Make a steep ridge: center tile high, neighbours low.
	_set_tile_height(world, 24, 24, 2.0)
	_set_tile_height(world, 23, 24, -10.0)
	_set_tile_height(world, 25, 24, -10.0)
	_set_tile_height(world, 24, 23, -10.0)
	_set_tile_height(world, 24, 25, -10.0)
	world.funds = 1000000
	var ok: bool = world.command_bus.place_road(Vector2i(23, 24), Vector2i(25, 24), "street")
	assert_fn.call(not ok, "A road over a steep ridge is rejected")
