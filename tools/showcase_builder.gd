class_name ShowcaseBuilder
extends RefCounted
## Builds a fixed deterministic 128x128 showcase city (~15,000 pop) for visual captures and benchmarks.

const MAP_SIZE: int = 128
const SEED_VALUE: int = 2026


static func build_showcase_world() -> SimWorld:
	var world: SimWorld = SimWorld.new(SEED_VALUE, MAP_SIZE, MAP_SIZE)
	world.milestones.unlock_all()
	world.funds = 5000000
	_sculpt_terrain(world)
	_build_roads(world)
	_build_utilities_and_services(world)
	_zone_and_populate(world)
	world.utilities.recompute(world)
	world.services.recompute(world)
	world.traffic.step(world)
	world.demand_model.recompute(world.buildings, world.tuning)
	PollutionSystem.step_month(world)
	LandValueSystem.step_month(world)
	CrimeSystem.step_month(world)
	DesirabilitySystem.step_month(world)
	return world


static func _sculpt_terrain(world: SimWorld) -> void:
	var t: TerrainMap = world.terrain
	var rng: FastNoiseLite = FastNoiseLite.new()
	rng.seed = SEED_VALUE
	rng.frequency = 0.025
	rng.fractal_octaves = 4

	for cy: int in range(t.height + 1):
		for cx: int in range(t.width + 1):
			var h: float = 2.4 + rng.get_noise_2d(float(cx), float(cy)) * 1.4
			# Flat playable neighborhood bowl around (40..88, 40..88)
			var dx_core: float = clampf(maxf(40.0 - float(cx), float(cx) - 88.0), 0.0, 24.0) / 24.0
			var dy_core: float = clampf(maxf(40.0 - float(cy), float(cy) - 88.0), 0.0, 24.0) / 24.0
			var core_fade: float = clampf(maxf(dx_core, dy_core), 0.0, 1.0)
			if core_fade < 1.0:
				var gentle: float = rng.get_noise_2d(float(cx) * 0.8 + 100.0, float(cy) * 0.8) * 0.65
				h = lerpf(2.2 + gentle, h, core_fade)
			# Scenic hill north of the neighborhood
			var dist_hill: Vector2 = Vector2(float(cx) - 66.0, float(cy) - 24.0) / Vector2(28.0, 18.0)
			var hill_w: float = maxf(0.0, 1.0 - dist_hill.length())
			h += hill_w * hill_w * 24.0
			# Distant backdrop hills east/north-west
			var dist_bg: Vector2 = Vector2(float(cx) - 20.0, float(cy) - 18.0) / Vector2(24.0, 22.0)
			var bg_w: float = maxf(0.0, 1.0 - dist_bg.length())
			h += bg_w * bg_w * 20.0
			# Winding river / bay waterfront along south-east (y >= 88..94)
			var river_edge: float = 89.0 + sin(float(cx) * 0.085) * 4.5 + rng.get_noise_2d(float(cx) * 1.3, 50.0) * 2.5
			if float(cy) > river_edge - 4.0:
				var w_t: float = clampf((float(cy) - (river_edge - 4.0)) / 9.0, 0.0, 1.0)
				h = lerpf(h, -7.0, w_t * w_t)
			t.set_corner_height(cx, cy, h)
	world.water_bonus_layer = LandValueSystem.build_water_bonus_layer(t, 40.0, 4)


static func _build_roads(world: SimWorld) -> void:
	var rg: RoadGraph = world.road_graph
	var t: TerrainMap = world.terrain
	# Central avenue spine (E-W at y=60, N-S at x=64)
	rg.place_road_line(Vector2i(36, 60), Vector2i(92, 60), "avenue", t)
	rg.place_road_line(Vector2i(64, 40), Vector2i(64, 86), "avenue", t)
	# Bridge-crossing avenue south across the waterfront river
	rg.place_road_line(Vector2i(64, 86), Vector2i(64, 106), "road", t)
	# Arterial roads bounding districts
	for ry: int in [46, 53, 67, 74, 81]:
		rg.place_road_line(Vector2i(40, ry), Vector2i(88, ry), "road" if (ry == 53 or ry == 67 or ry == 81) else "street", t)
	for rx: int in [40, 48, 56, 72, 80, 88]:
		rg.place_road_line(Vector2i(rx, 46), Vector2i(rx, 81), "road" if (rx == 48 or rx == 80) else "street", t)
	# Small waterfront promenade & suburban cul-de-sac
	rg.place_road_line(Vector2i(48, 81), Vector2i(88, 81), "road", t)
	rg.place_road_line(Vector2i(56, 81), Vector2i(56, 85), "street", t)
	rg.place_road_line(Vector2i(72, 81), Vector2i(72, 85), "street", t)
	rg.place_road_line(Vector2i(40, 46), Vector2i(34, 46), "road", t)
	rg.place_road_line(Vector2i(34, 46), Vector2i(34, 74), "road", t)
	rg.place_road_line(Vector2i(34, 67), Vector2i(40, 67), "road", t)
	rg.place_road_line(Vector2i(34, 74), Vector2i(40, 74), "road", t)
	# Fix lots once roads exist
	world.lot_subdivider.update_region(Rect2i(30, 40, 64, 52), world.zone_layer, rg, t)


static func _build_utilities_and_services(world: SimWorld) -> void:
	# Power: coal plant + gas plants in western industry + wind turbines on north hill + power line grid
	world.utilities.place_utility(Vector2i(28, 62), "coal_plant", world)
	world.utilities.place_utility(Vector2i(30, 56), "gas_plant", world)
	world.utilities.place_utility(Vector2i(30, 68), "gas_plant", world)
	world.utilities.place_utility(Vector2i(30, 74), "gas_plant", world)
	world.utilities.place_utility(Vector2i(28, 50), "gas_plant", world)
	world.utilities.place_utility(Vector2i(58, 30), "wind_turbine", world)
	world.utilities.place_utility(Vector2i(62, 28), "wind_turbine", world)
	world.utilities.place_utility(Vector2i(67, 29), "wind_turbine", world)
	world.utilities.place_utility(Vector2i(71, 31), "wind_turbine", world)
	for px: int in range(28, 89):
		world.utilities.place_utility(Vector2i(px, 60), "power_line", world)
		world.utilities.place_utility(Vector2i(px, 67), "power_line", world)
		world.utilities.place_utility(Vector2i(px, 53), "power_line", world)
		world.utilities.place_utility(Vector2i(px, 74), "power_line", world)
		world.utilities.place_utility(Vector2i(px, 46), "power_line", world)
		world.utilities.place_utility(Vector2i(px, 81), "power_line", world)
	for py: int in range(30, 86):
		world.utilities.place_utility(Vector2i(64, py), "power_line", world)
		if py >= 46 and py <= 82:
			world.utilities.place_utility(Vector2i(34, py), "power_line", world)
			world.utilities.place_utility(Vector2i(40, py), "power_line", world)
			world.utilities.place_utility(Vector2i(48, py), "power_line", world)
			world.utilities.place_utility(Vector2i(56, py), "power_line", world)
			world.utilities.place_utility(Vector2i(72, py), "power_line", world)
			world.utilities.place_utility(Vector2i(80, py), "power_line", world)
			world.utilities.place_utility(Vector2i(88, py), "power_line", world)
	# Short power feeder stubs touching each block corner without slicing zoned street frontages.
	for by: int in [47, 54, 61, 68, 75]:
		for bx: int in [49, 57, 65, 73, 81]:
			world.utilities.place_utility(Vector2i(bx, by), "power_line", world)
	# Water: pumps near river + tower on north edge + pipe grid
	world.utilities.place_utility(Vector2i(82, 85), "water_pump", world)
	world.utilities.place_utility(Vector2i(76, 85), "water_pump", world)
	world.utilities.place_utility(Vector2i(88, 85), "water_pump", world)
	world.utilities.place_utility(Vector2i(50, 42), "water_tower", world)
	for wx: int in range(34, 89):
		world.utilities.place_utility(Vector2i(wx, 60), "water_pipe", world)
		world.utilities.place_utility(Vector2i(wx, 53), "water_pipe", world)
		world.utilities.place_utility(Vector2i(wx, 67), "water_pipe", world)
		world.utilities.place_utility(Vector2i(wx, 74), "water_pipe", world)
		world.utilities.place_utility(Vector2i(wx, 46), "water_pipe", world)
		world.utilities.place_utility(Vector2i(wx, 81), "water_pipe", world)
	for wy: int in range(42, 86):
		world.utilities.place_utility(Vector2i(40, wy), "water_pipe", world)
		world.utilities.place_utility(Vector2i(48, wy), "water_pipe", world)
		world.utilities.place_utility(Vector2i(56, wy), "water_pipe", world)
		world.utilities.place_utility(Vector2i(64, wy), "water_pipe", world)
		world.utilities.place_utility(Vector2i(72, wy), "water_pipe", world)
		world.utilities.place_utility(Vector2i(82, wy), "water_pipe", world)
	# Enough towers on the pipe grid that the finished showcase has running water everywhere
	for wt: Vector2i in [Vector2i(33, 48), Vector2i(33, 52), Vector2i(33, 54), Vector2i(33, 58), Vector2i(33, 65), Vector2i(33, 72)]:
		world.utilities.place_utility(wt, "water_tower", world)
	for wy: int in range(46, 76):
		world.utilities.place_utility(Vector2i(34, wy), "water_pipe", world)
	# Civic services & parks in central/suburb blocks
	world.services.place_service(Vector2i(65, 54), "police_station", world)
	world.services.place_service(Vector2i(57, 68), "fire_station", world)
	world.services.place_service(Vector2i(65, 68), "health_clinic", world)
	world.services.place_service(Vector2i(73, 47), "elementary_school", world)
	# Central park block (x=57..63, y=54..59)
	for pk_y: int in [54, 56, 58]:
		for pk_x: int in [57, 59, 61]:
			world.services.place_service(Vector2i(pk_x, pk_y), "park", world)
	# Waterfront park
	for pk_x: int in [58, 60, 66, 68]:
		world.services.place_service(Vector2i(pk_x, 82), "park", world)


static func _zone_and_populate(world: SimWorld) -> void:
	# Western Industry (x=35..47, y=47..73)
	_paint_zone(world, Rect2i(35, 47, 12, 26), Zones.Type.INDUSTRIAL_MEDIUM)
	_paint_zone(world, Rect2i(35, 68, 12, 5), Zones.Type.INDUSTRIAL_HIGH)
	# Downtown Core (x=57..79, y=61..66 and x=65..79, y=54..59)
	_paint_zone(world, Rect2i(65, 61, 14, 5), Zones.Type.COMMERCIAL_HIGH)
	_paint_zone(world, Rect2i(57, 61, 6, 5), Zones.Type.COMMERCIAL_MEDIUM)
	_paint_zone(world, Rect2i(69, 54, 10, 5), Zones.Type.COMMERCIAL_MEDIUM)
	# Main-street shopping strip along x=49..55 & y=54..66
	_paint_zone(world, Rect2i(49, 54, 6, 5), Zones.Type.COMMERCIAL_LOW)
	_paint_zone(world, Rect2i(49, 61, 6, 5), Zones.Type.COMMERCIAL_LOW)
	_paint_zone(world, Rect2i(49, 68, 6, 5), Zones.Type.RESIDENTIAL_MEDIUM)
	# Mid-rise apartments framing downtown
	_paint_zone(world, Rect2i(73, 68, 6, 5), Zones.Type.RESIDENTIAL_MEDIUM)
	_paint_zone(world, Rect2i(65, 75, 14, 5), Zones.Type.RESIDENTIAL_HIGH)
	# Suburbs north & east & south-west (low-density homes)
	_paint_zone(world, Rect2i(49, 47, 22, 5), Zones.Type.RESIDENTIAL_LOW)
	_paint_zone(world, Rect2i(81, 47, 7, 33), Zones.Type.RESIDENTIAL_LOW)
	_paint_zone(world, Rect2i(49, 75, 14, 5), Zones.Type.RESIDENTIAL_LOW)
	_paint_zone(world, Rect2i(73, 47, 7, 5), Zones.Type.RESIDENTIAL_LOW)

	world.lot_subdivider.update_region(Rect2i(32, 44, 60, 42), world.zone_layer, world.road_graph, world.terrain)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED_VALUE + 99
	var lot_ids: Array[int] = []
	for lid_v: Variant in world.lot_subdivider.lots.keys():
		lot_ids.append(int(lid_v))
	lot_ids.sort()
	for lid: int in lot_ids:
		var lot: Dictionary = world.lot_subdivider.lots[lid] as Dictionary
		if not world.lot_subdivider.lot_touches_road(lot, world.road_graph):
			continue
		var z_type: int = int(lot["zone_type"])
		var cat: int = Zones.category_of(z_type)
		var den: int = Zones.density_of(z_type)
		if cat == Zones.Category.NONE or den <= 0:
			continue
		var tier: int = 1
		var roll: float = rng.randf()
		if roll > 0.72:
			tier = 3
		elif roll > 0.35:
			tier = 2
		var def: Dictionary = world.building_registry.find_best_match(cat, den, tier, lot["size"] as Vector2i, rng)
		if not def.is_empty():
			world.spawn_building(lid, def, false)


static func _paint_zone(world: SimWorld, rect: Rect2i, z_type: int) -> void:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if not world.terrain.in_tile_bounds(x, y):
				continue
			if world.road_graph.has_road(Vector2i(x, y)) or world.terrain.is_water_tile(x, y):
				continue
			if world.utilities.tile_to_utility[y * world.width + x] >= 0:
				continue
			if world.services.tile_to_service[y * world.width + x] >= 0:
				continue
			world.zone_layer.set_value(x, y, float(z_type))
