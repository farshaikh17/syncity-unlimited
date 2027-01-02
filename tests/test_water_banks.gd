class_name TestWaterBanks
extends RefCounted
## A dug river has straight banks and a dug lake a round shore: every corner near the shore is as high as its distance from it says.


static func run(assert_fn: Callable) -> void:
	for case: Array in [["river", Vector2(6, 14), Vector2(56, 44)], ["lake", Vector2(30, 30), Vector2(30, 30)]]:
		var world: SimWorld = SimWorld.new(3, 64, 64)
		world.milestones.unlock_all()
		world.funds = 500000
		world.terrain.heights.fill(2.0)
		var from: Vector2 = case[1]
		var to: Vector2 = case[2]
		var river: bool = str(case[0]) == "river"
		var done: Dictionary = TerrainTools.apply(world, TerrainTools.Tool.RIVER if river else TerrainTools.Tool.LAKE, Vector2i(to), 2 if river else 6, Vector2i(from))
		assert_fn.call(bool(done["ok"]) and world.terrain.is_water_tile(int(to.x), int(to.y)), "Banks: the %s holds water" % str(case[0]))
		# Where the shore lies, read back from the corners just inside and outside it: the same distance all the way round.
		var lo: float = INF
		var hi: float = -INF
		for y: int in range(65):
			for x: int in range(65):
				var h: float = world.terrain.get_corner_height(x, y)
				if absf(h) > 1.5:
					continue
				var at: Vector2 = Vector2(x, y)
				var away: float = at.distance_to(Geometry2D.get_closest_point_to_segment(at, from + Vector2(0.5, 0.5), to + Vector2(0.5, 0.5)))
				var shore: float = away - h / TerrainTools.BANK_SLOPE
				lo = minf(lo, shore)
				hi = maxf(hi, shore)
		assert_fn.call(hi - lo < 0.05, "Banks: the %s shore is even, no saw tooth (%.2f to %.2f tiles out)" % [str(case[0]), lo, hi])
