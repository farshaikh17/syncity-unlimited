class_name TestUtilities
extends RefCounted
## Unit tests for UtilitiesSystem flood-fill connectivity and distance-based capacity limits.


static func run(assert_fn: Callable) -> void:
	_shared_out_in_parts(assert_fn)
	_test_connectivity_and_bridging(assert_fn)
	_test_roads_carry_both(assert_fn)
	_test_over_capacity_drops_farthest(assert_fn)
	_test_inactive_sources(assert_fn)
	_test_nonresidential_sewage(assert_fn)
	_test_staffed_landfill_intake(assert_fn)
	_test_finished_plant_starts_network(assert_fn)
	_test_mended_plant_rejoins_network(assert_fn)


static func _test_connectivity_and_bridging(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	# Roads carry power and water, so the two streets must not touch for there to be a gap.
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(4, 4), "street")
	world.command_bus.place_road(Vector2i(8, 4), Vector2i(14, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(8, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot_near: Dictionary = world.lot_subdivider.get_lot_at(2, 5)
	var lot_far: Dictionary = world.lot_subdivider.get_lot_at(8, 5)
	var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2")
	var bid_near: int = world.spawn_building(int(lot_near["id"]), def)
	var bid_far: int = world.spawn_building(int(lot_far["id"]), def)

	world.command_bus.place_service(Vector2i(2, 7), "wind_turbine")
	world.command_bus.place_service(Vector2i(3, 7), "water_tower")

	assert_fn.call(bool(world.buildings[bid_near]["has_power"]) and bool(world.buildings[bid_near]["has_water"]), "Adjacent connected building has power and water")
	assert_fn.call(not bool(world.buildings[bid_far]["has_power"]) and not bool(world.buildings[bid_far]["has_water"]), "Disconnected building across gap lacks power and water")

	for x: int in range(4, 8):
		world.command_bus.place_service(Vector2i(x, 5), "power_line")
		world.command_bus.place_service(Vector2i(x, 5), "water_pipe")
	assert_fn.call(bool(world.buildings[bid_far]["has_power"]) and bool(world.buildings[bid_far]["has_water"]), "Power lines and pipes bridge gap to restore service")


static func _test_roads_carry_both(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.command_bus.zone_area(Rect2i(20, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.place_service(Vector2i(2, 5), "wind_turbine")
	world.command_bus.place_service(Vector2i(3, 5), "water_tower")
	assert_fn.call(not world.lot_has_power(Vector2i(20, 5)), "Zoned land far from the plant has no power before the road is built")
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(24, 4), "street")
	assert_fn.call(world.lot_has_power(Vector2i(20, 5)) and world.lot_has_water(Vector2i(20, 5)), "One road brings power and water to every lot along it")
	world.command_bus.bulldoze(Rect2i(10, 4, 1, 1))
	assert_fn.call(not world.lot_has_power(Vector2i(20, 5)) and not world.lot_has_water(Vector2i(20, 5)), "Cutting the road cuts power and water beyond the cut")


static func _test_over_capacity_drops_farthest(assert_fn: Callable) -> void:
	var def_heavy: Dictionary = BuildingRegistry.new().get_def("res_h_t1_2x2").duplicate()
	def_heavy["power_use"] = 20
	var w2: SimWorld = SimWorld.new(42, 32, 32)
	w2.terrain.heights.fill(2.0)
	w2.command_bus.place_road(Vector2i(2, 4), Vector2i(20, 4), "street")
	w2.command_bus.zone_area(Rect2i(2, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	w2.command_bus.zone_area(Rect2i(6, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	w2.command_bus.zone_area(Rect2i(10, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var b1: int = w2.spawn_building(int(w2.lot_subdivider.get_lot_at(2, 5)["id"]), def_heavy) # 20 use
	var b2: int = w2.spawn_building(int(w2.lot_subdivider.get_lot_at(6, 5)["id"]), def_heavy) # 20 use
	var b3: int = w2.spawn_building(int(w2.lot_subdivider.get_lot_at(10, 5)["id"]), def_heavy) # 20 use
	for x: int in range(4, 10):
		w2.command_bus.place_service(Vector2i(x, 5), "power_line")
	w2.command_bus.place_service(Vector2i(2, 7), "wind_turbine") # capacity = 50 < 60 demand

	assert_fn.call(bool(w2.buildings[b1]["has_power"]), "Over-capacity keeps closest building powered (20/50)")
	assert_fn.call(bool(w2.buildings[b2]["has_power"]), "Over-capacity keeps second building powered (40/50)")
	assert_fn.call(not bool(w2.buildings[b3]["has_power"]), "Over-capacity drops farthest building first (60 > 50)")


## A running city shares out power and water in small steps. The result must be the same as doing it at once.
static func _shared_out_in_parts(assert_fn: Callable) -> void:
	var world: SimWorld = ShowcaseBuilder.build_showcase_world()
	# Too little for everybody, so the order matters too.
	for b_v: Variant in world.buildings.values():
		(b_v as Dictionary)["power_use"] = 40
		(b_v as Dictionary)["water_use"] = 40
	world.utilities.recompute(world)
	var before: Array = _supplied(world)
	world.utilities.power_layer.fill(0.0)
	world.utilities.water_layer.fill(0.0)
	for b_v: Variant in world.buildings.values():
		(b_v as Dictionary)["has_power"] = false
		(b_v as Dictionary)["has_water"] = false
	world.utilities.dirty = true
	for day: int in range(2):
		assert_fn.call(world.utilities.begin_share_if_dirty(world), "Power one day, water the next")
		for part: int in range(1, SimWorld.DAY_PARTS):
			world.utilities.step_share(world, part)
	assert_fn.call(_supplied(world) == before, "Power and water shared out in parts reach the same buildings")
	assert_fn.call(not world.utilities.begin_share_if_dirty(world) and not world.utilities.is_sharing(), "Nothing is left to share out afterwards")


static func _supplied(world: SimWorld) -> Array:
	var on: Array = []
	for bid_v: Variant in world.buildings.keys():
		var b: Dictionary = world.buildings[bid_v] as Dictionary
		on.append([bid_v, b["has_power"], b["has_water"]])
	return [on, world.utilities.power_layer.to_bytes(), world.utilities.water_layer.to_bytes()]


static func _test_inactive_sources(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	for kind: String in ["power_plant", "water_source"]:
		var source: Dictionary = {"kind": kind, "origin": Vector2i(2, 2), "size": Vector2i.ONE}
		var remote: Dictionary = {"kind": kind, "origin": Vector2i(26, 26), "size": Vector2i.ONE}
		world.utilities.utility_buildings = {1: source, 2: remote}
		var conduit: GridLayer = world.utilities.power_lines if kind == "power_plant" else world.utilities.water_pipes
		for inactive: String in ["broken", "unfinished"]:
			source[inactive] = true
			var dist: PackedInt32Array = world.utilities._find_reach(world, kind, conduit)
			check.call(dist.size() == world.width * world.height and dist[2 * world.width + 2] == -1 and dist[26 * world.width + 26] == 0, "%s %s cannot seed an isolated network" % [inactive, kind])
			source.erase(inactive)
		var restored: PackedInt32Array = world.utilities._find_reach(world, kind, conduit)
		check.call(restored[2 * world.width + 2] == 0, "Operational %s seeds its own network" % kind)


static func _test_nonresidential_sewage(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	world.buildings = {
		1: {"zone_cat": Zones.Category.RESIDENTIAL, "origin": Vector2i(2, 2), "density": 1, "residents": 10, "jobs": 0, "water_use": 3, "abandoned": false},
		2: {"zone_cat": Zones.Category.COMMERCIAL, "origin": Vector2i(3, 3), "density": 1, "residents": 0, "jobs": 10, "water_use": 5, "abandoned": false},
		3: {"zone_cat": Zones.Category.INDUSTRIAL, "origin": Vector2i(4, 4), "density": 1, "residents": 0, "jobs": 10, "water_use": 7, "abandoned": false},
		4: {"zone_cat": Zones.Category.COMMERCIAL, "origin": Vector2i(5, 5), "density": 1, "residents": 0, "jobs": 10, "water_use": 99, "abandoned": true},
		5: {"zone_cat": Zones.Category.RESIDENTIAL, "origin": Vector2i(6, 6), "density": 1, "residents": 0, "jobs": 0, "water_use": 99, "abandoned": false},
	}
	world.civics._step_dirty_water(world, 10.0)
	check.call(is_equal_approx(world.civics.sewage_made, 15.0), "Homes, occupied shops and industry all make sewage; empty and abandoned buildings do not")


static func _test_staffed_landfill_intake(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	var site: Dictionary = {"id": 1, "def_id": "landfill", "staffed": 0.25, "landfill_fill": 0.0}
	world.services.service_buildings[1] = site
	var intake: float = float(world.services.get_def("landfill").get("garbage", 0.0))
	var staffed: float = intake * ServicesSystem.strength(site)
	var other_treatment: float = 40.0
	world.civics.garbage_capacity = world.services.sum_bonus("garbage") + other_treatment
	var remaining: float = world.civics._fill_landfills(world, staffed + other_treatment + 10.0, 1.0, 0.0)
	check.call(intake > 0.0 and staffed < intake, "Landfill fixture is understaffed")
	check.call(is_equal_approx(float(site["landfill_fill"]), staffed), "Landfill accepts only its staffed intake")
	check.call(is_equal_approx(remaining, 10.0) and is_equal_approx(world.civics.garbage_capacity, staffed + other_treatment), "Understaffed landfill does not steal other treatment capacity")


## A plant built over months is not a source while it is a construction site. Once it opens, the homes along its road get power,
## even though the player built nothing that day (the daily sharing keeps the network it found earlier).
static func _test_finished_plant_starts_network(check: Callable) -> void:
	var was_instant: bool = MegaProjects.instant_build
	MegaProjects.instant_build = false
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(14, 4), "street")
	world.command_bus.zone_area(Rect2i(8, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var placed: bool = world.command_bus.place_service(Vector2i(2, 5), "wind_turbine")
	MegaProjects.instant_build = was_instant
	var plant: Dictionary = {}
	for u_v: Variant in world.utilities.utility_buildings.values():
		if str((u_v as Dictionary)["kind"]) == "power_plant":
			plant = u_v as Dictionary
	check.call(placed and plant.has("unfinished"), "A new plant starts as a construction site")
	world.utilities.recompute(world)
	check.call(not world.lot_has_power(Vector2i(8, 5)), "A plant still being built gives no power")
	for m: int in range(36):
		if not plant.has("unfinished"):
			break
		MegaProjects.step_month(world)
	check.call(not plant.has("unfinished"), "The plant is finished after its building months")
	if world.utilities.begin_share_if_dirty(world):
		for part: int in range(1, 4):
			world.utilities.step_share(world, part)
	check.call(world.lot_has_power(Vector2i(8, 5)), "Once the plant opens, the zoned land along its road has power")


## A broken plant is left out when the network is found again; once the crews mend it, it feeds the homes again.
static func _test_mended_plant_rejoins_network(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(14, 4), "street")
	world.command_bus.zone_area(Rect2i(8, 5, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.place_service(Vector2i(2, 5), "wind_turbine")
	var uid: int = -1
	for id_v: Variant in world.utilities.utility_buildings.keys():
		if str((world.utilities.utility_buildings[id_v] as Dictionary)["kind"]) == "power_plant":
			uid = int(id_v)
	world.utilities.recompute(world)
	check.call(uid >= 0 and world.lot_has_power(Vector2i(8, 5)), "A working plant powers the street")
	(world.utilities.utility_buildings[uid] as Dictionary)["broken"] = true
	world.utilities.recompute(world)
	check.call(not world.lot_has_power(Vector2i(8, 5)), "A broken plant gives no power")
	check.call(RepairCrews.new()._mend(world, {"what": "utility", "id": uid}), "The crews mend the plant")
	if world.utilities.begin_share_if_dirty(world):
		for part: int in range(1, 4):
			world.utilities.step_share(world, part)
	check.call(world.lot_has_power(Vector2i(8, 5)), "A mended plant powers the street again")
