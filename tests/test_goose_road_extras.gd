class_name TestGooseRoadExtras extends RefCounted
## Tests for sim/road_extras.gd: erase_tile, is_empty, inside_roundabout, drop_broken_roundabouts, tile_state, add_changes, set_tile_state, copy.

static func run(assert_fn: Callable) -> void:
	var re: RoadExtras = RoadExtras.new()
	var t: Vector2i = Vector2i(10, 5)

	# A fresh RoadExtras is empty.
	assert_fn.call(re.is_empty(), "RoadExtras: new instance is empty")

	# tile_state on an untouched tile returns all nulls.
	var state: Array = re.tile_state(t)
	assert_fn.call(state.size() == 13, "RoadExtras: tile_state returns 13 entries")
	var all_null: bool = true
	for s in state:
		if s != null:
			all_null = false
	assert_fn.call(all_null, "RoadExtras: tile_state on untouched tile returns all nulls")

	# Set one-way via set_tile_state (index 0 = one_way).
	var one_state: Array = [1, null, null, null, null, null, null, null, null, null, null, null, null]
	re.set_tile_state(t, one_state)
	assert_fn.call(not re.is_empty(), "RoadExtras: not empty after set_tile_state")
	var state2: Array = re.tile_state(t)
	assert_fn.call(state2[0] == 1, "RoadExtras: tile_state returns the one_way value set")

	# erase_tile removes a specific tile's data.
	re.erase_tile(t)
	assert_fn.call(re.is_empty(), "RoadExtras: erase_tile clears the tile")

	# copy produces an independent equal copy.
	re.set_tile_state(t, one_state)
	re.toll_price = 5
	var copy: RoadExtras = re.copy()
	assert_fn.call(copy.toll_price == 5, "RoadExtras: copy preserves toll_price")
	assert_fn.call(copy.tile_state(t)[0] == 1, "RoadExtras: copy preserves tile state")
	# Modify the copy; original unchanged.
	copy.toll_price = 99
	assert_fn.call(re.toll_price == 5, "RoadExtras: original unaffected by copy changes")

	# Roundabout inside check: center (0,0), radius 3.
	re.centers = [{"c": Vector2i(0, 0), "r": 3}]
	assert_fn.call(re.inside_roundabout(Vector2i(2, 0)), "RoadExtras: inside_roundabout true within radius")
	assert_fn.call(not re.inside_roundabout(Vector2i(5, 0)), "RoadExtras: inside_roundabout false outside radius")
	assert_fn.call(not re.inside_roundabout(Vector2i(3, 0)), "RoadExtras: inside_roundabout false on the boundary (distance == radius)")

	# drop_broken_roundabouts removes a center whose ring is not complete.
	re.roundabout[Vector2i(1, 0)] = true
	re.roundabout[Vector2i(2, 0)] = true
	var before: int = re.centers.size()
	re.drop_broken_roundabouts()
	assert_fn.call(re.centers.size() < before, "RoadExtras: incomplete ring is dropped by drop_broken_roundabouts")

	# A complete ring survives drop_broken_roundabouts.
	var re2: RoadExtras = RoadExtras.new()
	re2.centers = [{"c": Vector2i(0, 0), "r": 3}]
	var ring_tiles: Array[Vector2i] = RoadShapes.ring(Vector2i(0, 0), 3, Rect2i(-100000, -100000, 200000, 200000))
	for rt in ring_tiles:
		re2.roundabout[rt] = true
	var before2: int = re2.centers.size()
	re2.drop_broken_roundabouts()
	assert_fn.call(re2.centers.size() == before2, "RoadExtras: complete ring survives drop_broken_roundabouts")

	# add_changes detects differences between two RoadExtras instances.
	var re3: RoadExtras = RoadExtras.new()
	re3.set_tile_state(Vector2i(20, 20), one_state)
	var changes: Dictionary = {}
	re.add_changes(re3, changes)
	assert_fn.call(changes.has(Vector2i(20, 20)), "RoadExtras: add_changes records differing tile")
