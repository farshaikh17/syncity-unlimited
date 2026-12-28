class_name LookCity
extends RefCounted
## The sample city for the look pictures: the showcase city's coast, roads, power, water and services, but every block zoned
## the way a player would zone a busy town (towers and shops downtown, flats and rows around it, houses at the edge,
## the waterfront with high flats) and every plot built by the game's own building rules. Nothing is placed by hand.

const SEED_VALUE: int = 2026


## small = true gives a small town: only the low density blocks are zoned, so houses and a few shops and no towers.
static func build(small: bool = false) -> SimWorld:
	var world: SimWorld = SimWorld.new(SEED_VALUE, 128, 128)
	world.milestones.unlock_all()
	world.funds = 5000000
	ShowcaseBuilder._sculpt_terrain(world)
	ShowcaseBuilder._build_roads(world)
	ShowcaseBuilder._build_utilities_and_services(world)
	_zone(world, small)
	world.lot_subdivider.update_region(Rect2i(32, 44, 60, 42), world.zone_layer, world.road_graph, world.terrain)
	_populate(world)
	world.utilities.recompute(world)
	world.services.recompute(world)
	world.traffic.step(world)
	world.demand_model.recompute(world.buildings, world.tuning)
	PollutionSystem.step_month(world)
	LandValueSystem.step_month(world)
	CrimeSystem.step_month(world)
	DesirabilitySystem.step_month(world)
	return world


static func _zone(world: SimWorld, small: bool = false) -> void:
	var xs: Array[int] = [41, 49, 57, 65, 73, 81]
	var ys: Array[int] = [47, 54, 61, 68, 75]
	# Columns 0..5 across, rows 0..4 from the north to the waterfront. Each block is 7 x 5 or 6 tiles.
	var plan: Array = [
		[Zones.Type.RESIDENTIAL_LOW, Zones.Type.RESIDENTIAL_MEDIUM, Zones.Type.RESIDENTIAL_MEDIUM, Zones.Type.RESIDENTIAL_MEDIUM, Zones.Type.RESIDENTIAL_LOW, Zones.Type.RESIDENTIAL_LOW],
		[Zones.Type.INDUSTRIAL_MEDIUM, Zones.Type.COMMERCIAL_LOW, Zones.Type.RESIDENTIAL_HIGH, Zones.Type.COMMERCIAL_MEDIUM, Zones.Type.COMMERCIAL_MEDIUM, Zones.Type.RESIDENTIAL_MEDIUM],
		[Zones.Type.INDUSTRIAL_MEDIUM, Zones.Type.COMMERCIAL_MEDIUM, Zones.Type.COMMERCIAL_HIGH, Zones.Type.COMMERCIAL_HIGH, Zones.Type.COMMERCIAL_MEDIUM, Zones.Type.RESIDENTIAL_MEDIUM],
		[Zones.Type.INDUSTRIAL_HIGH, Zones.Type.RESIDENTIAL_MEDIUM, Zones.Type.COMMERCIAL_HIGH, Zones.Type.RESIDENTIAL_HIGH, Zones.Type.RESIDENTIAL_MEDIUM, Zones.Type.RESIDENTIAL_LOW],
		[Zones.Type.RESIDENTIAL_LOW, Zones.Type.RESIDENTIAL_MEDIUM, Zones.Type.RESIDENTIAL_HIGH, Zones.Type.RESIDENTIAL_HIGH, Zones.Type.COMMERCIAL_MEDIUM, Zones.Type.RESIDENTIAL_LOW],
	]
	for row: int in range(ys.size()):
		var h: int = 6 if row < 4 else 6
		for col: int in range(xs.size()):
			var z: int = plan[row][col] as int
			if small and Zones.density_of(z) > 1:
				continue
			ShowcaseBuilder._paint_zone(world, Rect2i(xs[col], ys[row], 7 if col < 5 else 7, h), z)


static func _populate(world: SimWorld) -> void:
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
