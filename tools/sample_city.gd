extends SceneTree
## Rebuild the residential sample on land from its own region.
## godot --headless --path . --script res://tools/sample_city.gd -- <output .city>

const REGION_SEED: int = 801
const CITY_NAME: String = "Alder Vale"
const BLOCK: Vector2i = Vector2i(26, 18)


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1 or args[0].get_extension() != "city":
		printerr("Pass the output .city path after --")
		quit(2)
		return
	var world: SimWorld = build()
	if world == null or not SaveLoad.save_to_file(world, args[0]):
		printerr("Could not build or save the residential sample city")
		quit(1)
		return
	print("Saved %s with %d people and $%d to %s" % [world.city_name, world.demand_model.pop_total, world.funds, args[0]])
	quit(0)


static func build() -> SimWorld:
	var region: RegionMap = RegionMap.new()
	region.generate(REGION_SEED)
	var land: RegionLand = RegionLand.new(REGION_SEED, region.land_version)
	for plot: Dictionary in region.plots:
		var id: int = int(plot["id"])
		if str(plot["status"]) != "free" or region.plot_dims(id) != Vector2i(128, 128):
			continue
		var world: SimWorld = SimWorld.new(int(plot["seed"]), 128, 128)
		land.apply(world, region.plot_origin(id))
		var site: Vector2i = _site(world.terrain)
		if site == Vector2i(-1, -1):
			continue
		world.city_name = CITY_NAME
		world.wide.land_from_region = true
		world.wide.region_seed = REGION_SEED
		world.wide.plot_id = id
		region.apply_to_world(world)
		if not _build_neighbourhood(world, site):
			printerr(world.last_action_error)
			return null
		world.tick(360)
		if world.demand_model.pop_total <= 0 or world.funds <= 0 or world.budget.bankruptcy_triggered:
			return null
		return world
	return null


static func _site(terrain: TerrainMap) -> Vector2i:
	var start: Vector2i = terrain.find_start_tile() - BLOCK / 2
	var best: Vector2i = Vector2i(-1, -1)
	var best_distance: int = 128 * 128
	for y: int in range(12, terrain.height - BLOCK.y - 12, 6):
		for x: int in range(12, terrain.width - BLOCK.x - 12, 6):
			var at: Vector2i = Vector2i(x, y)
			var distance: int = at.distance_squared_to(start)
			if distance < best_distance and _buildable(terrain, Rect2i(at, BLOCK)):
				best = at
				best_distance = distance
	return best


static func _buildable(terrain: TerrainMap, rect: Rect2i) -> bool:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if terrain.is_water_tile(x, y) or terrain.is_too_steep(x, y):
				return false
	return true


static func _build_neighbourhood(world: SimWorld, site: Vector2i) -> bool:
	var bus: CommandBus = world.command_bus
	for y: int in [2, 7, 12]:
		if not bus.place_road(site + Vector2i(2, y), site + Vector2i(23, y), "street"):
			return false
	for x: int in [2, 23]:
		if not bus.place_road(site + Vector2i(x, 2), site + Vector2i(x, 12), "street"):
			return false
	if not bus.zone_area(Rect2i(site + Vector2i(3, 3), Vector2i(20, 4)), Zones.Type.RESIDENTIAL_LOW):
		return false
	if not bus.zone_area(Rect2i(site + Vector2i(3, 8), Vector2i(20, 4)), Zones.Type.RESIDENTIAL_LOW):
		return false
	if not bus.zone_area(Rect2i(site + Vector2i(3, 13), Vector2i(8, 3)), Zones.Type.COMMERCIAL_LOW):
		return false
	if not bus.zone_area(Rect2i(site + Vector2i(15, 13), Vector2i(8, 3)), Zones.Type.INDUSTRIAL_LOW):
		return false
	for at: Vector2i in [Vector2i(5, 1), Vector2i(11, 1), Vector2i(17, 1)]:
		if not bus.place_service(site + at, "wind_turbine"):
			return false
	for at: Vector2i in [Vector2i(6, 1), Vector2i(18, 1)]:
		if not bus.place_service(site + at, "water_tower"):
			return false
	return bus.place_service(site + Vector2i(1, 8), "park")
