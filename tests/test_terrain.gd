class_name TestTerrain
extends RefCounted
## Unit tests for TerrainMap heightmap generation, chunks, and tile<->world round-trips.


static func run(assert_fn: Callable) -> void:
	_test_tile_world_roundtrip(assert_fn)
	_test_heightmap_and_chunks(assert_fn)
	_test_map_view_builds_chunks(assert_fn)
	_test_water_and_far_views(assert_fn)
	_test_land_types(assert_fn)
	_test_mumbai(assert_fn)


static func _test_tile_world_roundtrip(assert_fn: Callable) -> void:
	var terrain: TerrainMap = TerrainMap.new(256, 256, 8.0, 32, 0.0)
	var samples: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(1, 0),
		Vector2i(0, 255),
		Vector2i(127, 128),
		Vector2i(255, 255),
	]
	for tile: Vector2i in samples:
		var world_pos: Vector3 = terrain.tile_to_world(tile.x, tile.y)
		var back: Vector2i = terrain.world_to_tile(world_pos)
		assert_fn.call(back == tile, "tile<->world round-trips for (%d, %d)" % [tile.x, tile.y])


static func _test_heightmap_and_chunks(assert_fn: Callable) -> void:
	var t_a: TerrainMap = TerrainMap.new(256, 256, 8.0, 32, 0.0)
	var t_b: TerrainMap = TerrainMap.new(256, 256, 8.0, 32, 0.0)
	t_a.generate_from_seed(123)
	t_b.generate_from_seed(123)
	assert_fn.call(t_a.heights.size() == 257 * 257, "256x256 terrain has 257x257 corner heights")
	assert_fn.call(t_a.to_bytes() == t_b.to_bytes(), "Terrain generation is deterministic for same seed")
	assert_fn.call(t_a.get_chunk_count_x() == 8 and t_a.get_chunk_count_y() == 8, "256x256 with 32x32 chunks is 8x8")


static func _test_map_view_builds_chunks(assert_fn: Callable) -> void:
	var terrain: TerrainMap = TerrainMap.new(256, 256, 8.0, 32, 0.0)
	terrain.generate_from_seed(42)
	var view: MapView = MapView.new()
	view.build(terrain)
	assert_fn.call(view.get_chunk_count() == 64, "MapView builds 64 chunks for 256x256 terrain")
	view.free()


static func _test_water_and_far_views(assert_fn: Callable) -> void:
	var terrain: TerrainMap = TerrainMap.new(128, 128, 8.0, 32, 0.0)
	for x: int in range(129):
		for y: int in range(100, 129):
			terrain.set_corner_height(x, y, -6.0)
	var view: MapView = MapView.new()
	view.build(terrain)
	var water_apron_h: float = view._apron_height(64, 160)
	assert_fn.call(water_apron_h < terrain.sea_level, "Water continues below sea level outside the map (%0.1f < %0.1f)" % [water_apron_h, terrain.sea_level])
	var far_water_h: float = view._far_height(Vector2i(64, 200), false, 4000.0)
	assert_fn.call(far_water_h < terrain.sea_level, "Far water reaches the horizon below sea level (%0.1f)" % far_water_h)
	var land_apron_h: float = view._apron_height(64, -20)
	assert_fn.call(land_apron_h >= terrain.sea_level, "Land forms hills above sea level (%0.1f)" % land_apron_h)
	var far_mountain_h: float = view._far_height(Vector2i(64, -200), false, 7000.0)
	assert_fn.call(far_mountain_h > land_apron_h, "Distant ridges rise toward the horizon (%0.1f > %0.1f)" % [far_mountain_h, land_apron_h])
	view.free()


static func _test_land_types(assert_fn: Callable) -> void:
	for type: String in LandGen.TYPES:
		var world: SimWorld = SimWorld.new(11, 256, 256)
		LandGen.apply(world, type)
		var share: float = LandGen.buildable_share(world.terrain)
		assert_fn.call(share >= 0.4, "Land type %s leaves room to build (%.0f%%)" % [type, share * 100.0])
		assert_fn.call(AmbientView.find_waterway(world.terrain).size() > 8, "Land type %s has a waterway ships can travel" % type)
	var city: SimWorld = SimWorld.new(11, 128, 128)
	LandGen.apply(city, "mountains")
	var back: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(city))
	assert_fn.call(back.terrain.heights == city.terrain.heights and back.terrain.max_build_rise == LandGen.MAX_BUILD_RISE, "A saved city keeps its land and its slope rule")
	var old: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(SimWorld.new(11, 128, 128)))
	assert_fn.call(old.terrain.max_build_rise == INF, "A city from before has no slope rule")
	var grown: SimWorld = MapGrowth.grow(city, "west")
	var origin: Vector2i = grown.wide.land_gen["origin"] as Vector2i
	var h: float = float(LandGen.source(grown.wide.land_gen).call("height", 20 + origin.x, 60 + origin.y))
	assert_fn.call(absf(grown.terrain.get_corner_height(20, 60) - h) < 0.01, "Bought land carries on the same landscape")


static func _test_mumbai(assert_fn: Callable) -> void:
	var land: MumbaiLand = MumbaiLand.shared()
	assert_fn.call(land.size == Vector2i(512, 960), "The Mumbai map data loads")
	var terrain: TerrainMap = TerrainMap.new(land.size.x, land.size.y)
	land.fill(terrain, Vector2i.ZERO)
	# The Arabian Sea in the west, Sanjay Gandhi National Park's hills in the north, the built-up south.
	assert_fn.call(terrain.is_water_tile(20, 500) and terrain.get_tile_height(300, 150) > 20.0 and not terrain.is_water_tile(140, 780), "Mumbai has its sea, hills and south city where they belong")
