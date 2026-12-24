class_name TestV3_600FlyoverCars
extends RefCounted
## V3-600: Cars drive on slip ramps and flyover decks.
## Cars leave the deck by a slip ramp or join it by one, when their route turns near it.
## They follow the ramp's slope, face the way they move, queue like other cars, and keep left.
## Pictures of traffic only: do not change routes, traffic numbers, costs or saves.

static func run(assert_fn: Callable) -> void:
    _straight_flyover_with_ramp(assert_fn)
    _no_ramp_stays_ground(assert_fn)
    _bending_flyover(assert_fn)
    _crossing_flyover(assert_fn)

static func _make_world() -> SimWorld:
    var world: SimWorld = SimWorld.new(5, 48, 48)
    world.terrain.heights.fill(2.0)
    world.milestones.enforce_unlocks = false
    world.funds = 1000000
    return world

static func _route_pts(world: SimWorld, tiles: Array[Vector2i], key: int) -> PackedVector3Array:
    var cs: CarSampler = CarSampler.new()
    cs.setup(world)
    var route: Dictionary = cs._route_for(tiles, key)
    cs.free()
    return route["pts"]

## A straight flyover with a ramp at the start: cars rise from ground to deck height
## over the ramp tiles, stay at deck height across the deck, then fall back to ground.
static func _straight_flyover_with_ramp(assert_fn: Callable) -> void:
    var world: SimWorld = _make_world()
    var rg: RoadGraph = world.road_graph
    world.command_bus.place_road(Vector2i(5, 20), Vector2i(40, 20), "avenue")
    world.command_bus.build_flyover(Vector2i(8, 20), Vector2i(32, 20))
    world.command_bus.build_flyover(Vector2i(8, 20), Vector2i(8, 20))  # Ramp at start

    var tiles: Array[Vector2i] = []
    for x in range(8, 33):
        tiles.append(Vector2i(x, 20))

    var pts: PackedVector3Array = _route_pts(world, tiles, 12345)

    # Tile 8 is the first flyover tile, start of ramp: enter height = 0
    assert_fn.call(is_equal_approx(pts[0].y, 0.0, 0.01), "Enter of tile 8 at ground: %f" % pts[0].y)
    # Leave of tile 8: rise.y = 2.5 (halfway up 2-tile ramp)
    assert_fn.call(is_equal_approx(pts[1].y, 2.5, 0.01), "Leave of tile 8 at ramp mid: %f" % pts[1].y)
    # Leave of tile 9: rise.y = 5.0 (full deck height)
    assert_fn.call(is_equal_approx(pts[2].y, 5.0, 0.01), "Leave of tile 9 at deck: %f" % pts[2].y)
    # Leave of tile 10: still at deck height
    assert_fn.call(is_equal_approx(pts[3].y, 5.0, 0.01), "Leave of tile 10 at deck: %f" % pts[3].y)
    # Leave of tile 30: ramping down, rise.y = 2.5
    assert_fn.call(is_equal_approx(pts[23].y, 2.5, 0.01), "Leave of tile 30 at ramp down: %f" % pts[23].y)
    # Leave of tile 31: rise.y = 2.5
    assert_fn.call(is_equal_approx(pts[24].y, 2.5, 0.01), "Leave of tile 31 at ramp down: %f" % pts[24].y)
    # Leave of tile 32: rise.y = 0.0 (back to ground)
    assert_fn.call(is_equal_approx(pts[25].y, 0.0, 0.01), "Leave of tile 32 at ground: %f" % pts[25].y)

    world.free()

## No ramp: flyover deck exists but no ramp access, cars stay at ground level.
static func _no_ramp_stays_ground(assert_fn: Callable) -> void:
    var world: SimWorld = _make_world()
    var rg: RoadGraph = world.road_graph
    world.command_bus.place_road(Vector2i(5, 20), Vector2i(40, 20), "avenue")
    world.command_bus.build_flyover(Vector2i(8, 20), Vector2i(32, 20))
    # No ramp click: deck exists but no way to get on it

    var tiles: Array[Vector2i] = []
    for x in range(8, 33):
        tiles.append(Vector2i(x, 20))

    var pts: PackedVector3Array = _route_pts(world, tiles, 12345)

    # All points should be at ground level since there's no ramp to get on the deck
    for i in range(pts.size()):
        assert_fn.call(is_equal_approx(pts[i].y, 0.0, 0.01), "Point %d at ground without ramp: %f" % [i, pts[i].y])

    world.free()

## Bending flyover: cars stay at deck height around the bend.
static func _bending_flyover(assert_fn: Callable) -> void:
    var world: SimWorld = _make_world()
    var rg: RoadGraph = world.road_graph
    world.command_bus.place_road(Vector2i(4, 44), Vector2i(30, 44), "avenue")
    world.command_bus.place_road(Vector2i(30, 44), Vector2i(30, 32), "avenue")
    world.funds = 10000000
    world.command_bus.build_flyover(Vector2i(8, 44), Vector2i(30, 34))
    world.command_bus.build_flyover(Vector2i(18, 44), Vector2i(18, 44))  # Ramp

    var tiles: Array[Vector2i] = []
    for x in range(8, 31):
        tiles.append(Vector2i(x, 44))
    for y in range(43, 31, -1):
        tiles.append(Vector2i(30, y))

    var pts: PackedVector3Array = _route_pts(world, tiles, 999)

    # Points on the deck should be at height 5.0
    var deck_count: int = 0
    for p in pts:
        if is_equal_approx(p.y, 5.0, 0.1):
            deck_count += 1
    assert_fn.call(deck_count > 10, "Multiple points at deck height on bending flyover: %d" % deck_count)

    # Points before and after should be at ground
    assert_fn.call(is_equal_approx(pts[0].y, 0.0, 0.01), "Start at ground: %f" % pts[0].y)
    assert_fn.call(is_equal_approx(pts[pts.size() - 1].y, 0.0, 0.01), "End at ground: %f" % pts[pts.size() - 1].y)

    world.free()

## Crossing flyover: two flyovers crossing at different levels.
static func _crossing_flyover(assert_fn: Callable) -> void:
    var world: SimWorld = _make_world()
    var rg: RoadGraph = world.road_graph
    world.command_bus.place_road(Vector2i(5, 20), Vector2i(40, 20), "avenue")
    world.command_bus.place_road(Vector2i(20, 5), Vector2i(20, 40), "avenue")
    world.command_bus.build_flyover(Vector2i(8, 20), Vector2i(32, 20))  # East-west at level 1
    world.command_bus.build_flyover(Vector2i(8, 20), Vector2i(8, 20))  # Ramp at start
    world.command_bus.build_flyover(Vector2i(20, 8), Vector2i(20, 32))  # North-south at level 2

    var tiles: Array[Vector2i] = []
    for x in range(8, 33):
        tiles.append(Vector2i(x, 20))

    var pts: PackedVector3Array = _route_pts(world, tiles, 4444)

    # At the crossing (tile 20, 20), east-west is at level 1 (5m), north-south at level 2 (9.5m)
    # Cars on east-west should be at 5.0
    var mid_idx: int = 12  # Tile 20 is index 12 (8 + 12 = 20)
    assert_fn.call(is_equal_approx(pts[mid_idx].y, 5.0, 0.1), "East-west at deck height over crossing: %f" % pts[mid_idx].y)

    world.free()
