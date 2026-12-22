class_name TestFrontageFill
extends RefCounted
## Verifies LotSubdivider packs >= 85% of zoned road frontage and prefers wider roads for corner lots.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(36, 10), "road")
	world.command_bus.place_road(Vector2i(4, 16), Vector2i(36, 16), "street")
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(4, 16), "avenue")
	world.command_bus.zone_area(Rect2i(5, 11, 30, 5), Zones.Type.RESIDENTIAL_LOW)

	var frontage_tiles: int = 0
	var covered_tiles: int = 0
	for x: int in range(5, 35):
		frontage_tiles += 2 # North edge (y=11) and south edge (y=15)
		if world.lot_subdivider.tile_to_lot[11 * world.width + x] >= 0:
			covered_tiles += 1
		if world.lot_subdivider.tile_to_lot[15 * world.width + x] >= 0:
			covered_tiles += 1
	var pct: float = (float(covered_tiles) / float(maxi(1, frontage_tiles))) * 100.0
	assert_fn.call(pct >= 85.0, "Zoned road frontage coverage >= 85%% (%.1f%%)" % pct)

	# Corner tile (5, 11) touches avenue (x=4) and road (y=10): must face avenue (-1, 0).
	var corner_lot: Dictionary = world.lot_subdivider.get_lot_at(5, 11)
	assert_fn.call(corner_lot.get("facing", Vector2i.ZERO) == Vector2i(-1, 0), "Corner lot faces higher-rank avenue road (%s)" % str(corner_lot.get("facing", Vector2i.ZERO)))
