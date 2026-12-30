class_name TestServiceGaps
extends RefCounted
## The service views say who is covered and, if not, why.

const AT: Vector2i = Vector2i(4, 8)


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 256, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 100000000
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(250, 10), "street")
	var near: Vector2i = _home(world, 8)
	var far: Vector2i = _home(world, 120)
	var gaps: ServiceGaps = ServiceGaps.new()
	check.call(_why(gaps, world, near) == ServiceGaps.Reason.TOO_FAR, "Gaps: with no station a home is too far")

	world.command_bus.place_service(AT, "police_station")
	var station: Dictionary = world.services.service_buildings.values()[0] as Dictionary
	check.call(_why(gaps, world, near) == ServiceGaps.Reason.COVERED, "Gaps: a home next door is covered")
	check.call(_why(gaps, world, far) == ServiceGaps.Reason.TOO_FAR, "Gaps: a home across the map is too far")
	check.call(ServiceGaps.typical_minutes(world, station) >= 0.0, "Gaps: a station knows its usual drive")

	station["capacity"] = 1
	check.call(_why(gaps, world, near) == ServiceGaps.Reason.FULL, "Gaps: a station with no room is full")
	station["capacity"] = 100000
	station["radius_tiles"] = 10
	var edge: Vector2i = _home(world, 12)
	station["staffed"] = 0.0
	check.call(_why(gaps, world, edge) == ServiceGaps.Reason.SHORT_STAFF, "Gaps: a station with no staff does not reach as far")
	station.erase("staffed")
	check.call(_why(gaps, world, edge) == ServiceGaps.Reason.COVERED, "Gaps: with staff it does")

	station["radius_tiles"] = 100
	var across: Vector2i = _home(world, 60)
	check.call(_why(gaps, world, across) == ServiceGaps.Reason.COVERED, "Gaps: a long reach covers it on empty roads")
	world.traffic.edge_volumes[world.road_graph.get_edge_for_tile(Vector2i(across.x, 10))] = 6000.0
	world.traffic.counted += 1
	check.call(_why(gaps, world, across) == ServiceGaps.Reason.JAM, "Gaps: a jam is named as the reason")

	var view: InfoViewOverlay = InfoViewOverlay.new()
	view.setup(world)
	view.set_mode(InfoViewOverlay.ViewMode.POLICE)
	check.call(view.get_pixel_color(across.x, across.y).is_equal_approx(_eight_bit(InfoViewOverlay.REASON_COLORS[ServiceGaps.Reason.JAM] as Color)), "Gaps: the police view paints the home with its reason")
	view.free()

	# A station in a field, too far from any road to get out.
	world = SimWorld.new(42, 256, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 100000000
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(250, 10), "street")
	world.command_bus.place_service(Vector2i(8, 3), "police_station")
	near = _home(world, 8)
	check.call(_why(gaps, world, near) == ServiceGaps.Reason.NO_ROAD, "Gaps: a station with no road helps nobody")


## A house with people in it, its lot beginning at this x beside the road.
static func _home(world: SimWorld, x: int) -> Vector2i:
	world.command_bus.zone_area(Rect2i(x, 8, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var id: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(x, 8)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	world.aging.set_mix(world.buildings[id], world.aging.split_residents(40))
	return Vector2i(x, 9)


static func _why(gaps: ServiceGaps, world: SimWorld, tile: Vector2i) -> ServiceGaps.Reason:
	world.services.recompute(world)
	gaps.prepare(world, "police")
	return gaps.reason_at(world, tile.x, tile.y)


static func _eight_bit(c: Color) -> Color:
	return Color8(c.r8, c.g8, c.b8, c.a8)
