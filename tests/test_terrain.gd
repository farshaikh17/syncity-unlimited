class_name TestTerrain
extends RefCounted
## Unit tests for TerrainMap heightmap generation, chunks, and tile<->world round-trips.


static func run(assert_fn: Callable) -> void:
	_test_tile_world_roundtrip(assert_fn)
	_test_heightmap_and_chunks(assert_fn)
	_test_map_view_builds_chunks(assert_fn)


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
