extends SceneTree
## Rebuild sample cities on land from their own region or map types (V3-882).
## godot --headless --path . --script res://tools/sample_city.gd -- <output .city> [map_type]
## godot --headless --path . --script res://tools/sample_city.gd -- all [output_directory]

const REGION_SEED: int = 801
const CITY_NAME: String = "Alder Vale"
const BLOCK: Vector2i = Vector2i(26, 18)

const MAP_TYPES: Array[String] = [
	"residential",
	"valley",
	"coast",
	"islands",
	"mountains",
	"lakes",
	"plains",
	"mumbai",
	"industrial",
]

const SAMPLE_CITIES: Dictionary = {
	"residential": {
		"name": "Alder Vale",
		"file": "sample_residential.city",
		"is_region": true,
		"seed": 801,
	},
	"valley": {
		"name": "Riverdale Valley",
		"file": "sample_valley.city",
		"is_region": false,
		"seed": 8821,
	},
	"coast": {
		"name": "Port Haven",
		"file": "sample_coast.city",
		"is_region": false,
		"seed": 8822,
	},
	"islands": {
		"name": "Coral Isles",
		"file": "sample_islands.city",
		"is_region": false,
		"seed": 8823,
	},
	"mountains": {
		"name": "Highland Peak",
		"file": "sample_mountains.city",
		"is_region": false,
		"seed": 8824,
	},
	"lakes": {
		"name": "Clearwater Lakes",
		"file": "sample_lakes.city",
		"is_region": false,
		"seed": 8825,
	},
	"plains": {
		"name": "Grand Plains",
		"file": "sample_plains.city",
		"is_region": false,
		"seed": 8826,
	},
	"mumbai": {
		"name": "Mumbai South",
		"file": "sample_mumbai.city",
		"is_region": false,
		"seed": 8827,
	},
	"industrial": {
		"name": "Ironworks District",
		"file": "sample_industrial.city",
		"is_region": false,
		"seed": 8828,
	},
}


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Pass the output .city path or 'all' after --")
		quit(2)
		return
	if args[0] == "all":
		var out_dir: String = args[1] if args.size() > 1 else "res://assets/showcase"
		var ok: bool = build_all_to_dir(out_dir)
		quit(0 if ok else 1)
		return
	if args[0].get_extension() != "city":
		printerr("Pass the output .city path after --")
		quit(2)
		return
	var type_key: String = args[1] if args.size() > 1 else "residential"
	var world: SimWorld = build_tier(type_key) if type_key in ["medium", "large"] else build_for_type(type_key)
	if world == null or not SaveLoad.save_to_file(world, args[0]):
		printerr("Could not build or save sample city: " + type_key)
		quit(1)
		return
	print("Saved %s with %d people and $%d to %s" % [world.city_name, world.demand_model.pop_total, world.funds, args[0]])
	quit(0)


static func build() -> SimWorld:
	return build_for_type("residential")


static func build_for_type(type_key: String) -> SimWorld:
	if not SAMPLE_CITIES.has(type_key):
		printerr("Unknown sample map type: " + type_key)
		return null
	var sample_info: Dictionary = SAMPLE_CITIES[type_key] as Dictionary
	if bool(sample_info.get("is_region", false)):
		return build_region_sample(int(sample_info.get("seed", REGION_SEED)), str(sample_info.get("name", CITY_NAME)))
	if type_key == "industrial":
		return build_industrial_sample(int(sample_info.get("seed", 8828)), str(sample_info.get("name", "Sample City")))
	return build_generated_sample(type_key, int(sample_info.get("seed", 8820)), str(sample_info.get("name", "Sample City")))


static func build_industrial_sample(base_seed: int, city_name: String) -> SimWorld:
	for seed_offset: int in range(12):
		var test_seed: int = base_seed + seed_offset
		var world: SimWorld = SimWorld.new(test_seed, 128, 128)
		LandGen.apply(world, "plains")
		var site: Vector2i = _site(world.terrain)
		if site == Vector2i(-1, -1):
			continue
		world.city_name = city_name
		world.begin_in_spring()
		if not _build_industrial_neighbourhood(world, site):
			continue
		world.tick(360)
		if world.demand_model.pop_total <= 0 or world.funds <= 0 or world.budget.bankruptcy_triggered:
			continue
		return world
	printerr("Failed to find suitable buildable site for industrial sample")
	return null


static func build_region_sample(region_seed: int = REGION_SEED, city_name: String = CITY_NAME) -> SimWorld:
	var region: RegionMap = RegionMap.new()
	region.generate(region_seed)
	var land: RegionLand = RegionLand.new(region_seed, region.land_version)
	for plot: Dictionary in region.plots:
		var id: int = int(plot["id"])
		if str(plot["status"]) != "free" or region.plot_dims(id) != Vector2i(128, 128):
			continue
		var world: SimWorld = SimWorld.new(int(plot["seed"]), 128, 128)
		land.apply(world, region.plot_origin(id))
		var site: Vector2i = _site(world.terrain)
		if site == Vector2i(-1, -1):
			continue
		world.city_name = city_name
		world.wide.land_from_region = true
		world.wide.region_seed = region_seed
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


static func build_generated_sample(type_key: String, base_seed: int, city_name: String) -> SimWorld:
	for seed_offset: int in range(12):
		var test_seed: int = base_seed + seed_offset
		var world: SimWorld = SimWorld.new(test_seed, 128, 128)
		LandGen.apply(world, type_key)
		var site: Vector2i = _site(world.terrain)
		if site == Vector2i(-1, -1):
			continue
		world.city_name = city_name
		world.begin_in_spring()
		if not _build_neighbourhood(world, site):
			continue
		world.tick(360)
		if world.demand_model.pop_total <= 0 or world.funds <= 0 or world.budget.bankruptcy_triggered:
			continue
		return world
	printerr("Failed to find suitable buildable site for sample: " + type_key)
	return null


static func build_all_to_dir(dir_path: String) -> bool:
	var all_ok: bool = true
	for type_key: String in SAMPLE_CITIES:
		var info: Dictionary = SAMPLE_CITIES[type_key] as Dictionary
		var file_name: String = str(info["file"])
		var file_path: String = dir_path.path_join(file_name)
		var world: SimWorld = build_for_type(type_key)
		if world == null:
			printerr("Failed to build sample: " + type_key)
			all_ok = false
			continue
		if not SaveLoad.save_to_file(world, file_path):
			printerr("Failed to save sample: " + file_path)
			all_ok = false
			continue
		print("Saved sample [%s] %s with %d people to %s" % [type_key, world.city_name, world.demand_model.pop_total, file_path])
	return all_ok


## Rebuild the two larger playable examples through the same public commands as
## the residential sample. Only the starting treasury differs (a New City option).
static func build_tier(tier: String) -> SimWorld:
	if tier not in ["medium", "large"]:
		return null
	var count: int = 2 if tier == "medium" else 4
	var size: int = 128 if count == 2 else 256
	var world: SimWorld = SimWorld.new(8826, size, size)
	LandGen.apply(world, "plains")
	world.city_name = "Maple Junction" if tier == "medium" else "Grand Plains"
	world.begin_in_spring()
	StartingCities.apply_setup(world, "temperate", 500000 if count == 2 else 1000000)
	var site: Vector2i = _site(world.terrain, BLOCK * count)
	if site == Vector2i(-1, -1):
		return null
	for y: int in range(count):
		for x: int in range(count):
			var block: Vector2i = site + Vector2i(x, y) * BLOCK
			if not _build_neighbourhood(world, block):
				printerr(world.last_action_error)
				return null
			if x > 0 and not world.command_bus.place_road(block + Vector2i(-3, 7), block + Vector2i(2, 7), "street"):
				return null
			if y > 0 and not world.command_bus.place_road(block + Vector2i(2, -6), block + Vector2i(2, 2), "street"):
				return null
	world.tick(720)
	# At this point the ordinary population milestones have made denser zones
	# and basic civic services available. Stay on the regular command path.
	for y: int in range(count):
		for x: int in range(count):
			var block: Vector2i = site + Vector2i(x, y) * BLOCK
			var zone: int = Zones.Type.RESIDENTIAL_HIGH if count > 2 else Zones.Type.RESIDENTIAL_MEDIUM
			if not world.command_bus.zone_area(Rect2i(block + Vector2i(3, 3), Vector2i(20, 4)), zone):
				printerr(world.last_action_error)
				return null
			var jobs: int = Zones.Type.COMMERCIAL_HIGH if count > 2 else Zones.Type.COMMERCIAL_MEDIUM
			if not world.command_bus.zone_area(Rect2i(block + Vector2i(3, 13), Vector2i(8, 3)), jobs):
				return null
			var civic: String = ["police_station", "fire_station", "health_clinic", "elementary_school"][(y * count + x) % 4]
			if not world.command_bus.place_service(block + Vector2i(8, 0), civic):
				printerr(world.last_action_error)
				return null
	world.tick(1440 if count == 2 else 2160)
	return world if world.demand_model.pop_total > 0 and world.funds > 0 and not world.budget.bankruptcy_triggered else null


static func _site(terrain: TerrainMap, footprint: Vector2i = BLOCK) -> Vector2i:
	var start: Vector2i = terrain.find_start_tile() - footprint / 2
	var best: Vector2i = Vector2i(-1, -1)
	var best_distance: int = 1000000000
	for step: int in [4, 2, 1]:
		for y: int in range(10, terrain.height - footprint.y - 10, step):
			for x: int in range(10, terrain.width - footprint.x - 10, step):
				var at: Vector2i = Vector2i(x, y)
				var distance: int = at.distance_squared_to(start)
				if distance < best_distance and _buildable(terrain, Rect2i(at, footprint)):
					best = at
					best_distance = distance
		if best != Vector2i(-1, -1):
			return best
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


static func _build_industrial_neighbourhood(world: SimWorld, site: Vector2i) -> bool:
	var bus: CommandBus = world.command_bus
	for y: int in [2, 7, 12]:
		if not bus.place_road(site + Vector2i(2, y), site + Vector2i(23, y), "street"):
			return false
	for x: int in [2, 23]:
		if not bus.place_road(site + Vector2i(x, 2), site + Vector2i(x, 12), "street"):
			return false
	# Industrial focus: more industrial zones, less residential
	if not bus.zone_area(Rect2i(site + Vector2i(3, 3), Vector2i(20, 4)), Zones.Type.RESIDENTIAL_LOW):
		return false
	if not bus.zone_area(Rect2i(site + Vector2i(3, 8), Vector2i(20, 4)), Zones.Type.INDUSTRIAL_LOW):
		return false
	if not bus.zone_area(Rect2i(site + Vector2i(3, 13), Vector2i(8, 3)), Zones.Type.INDUSTRIAL_LOW):
		return false
	if not bus.zone_area(Rect2i(site + Vector2i(15, 13), Vector2i(8, 3)), Zones.Type.INDUSTRIAL_LOW):
		return false
	# Power and water for industry
	for at: Vector2i in [Vector2i(5, 1), Vector2i(11, 1), Vector2i(17, 1), Vector2i(23, 1)]:
		if not bus.place_service(site + at, "wind_turbine"):
			return false
	for at: Vector2i in [Vector2i(6, 1), Vector2i(18, 1)]:
		if not bus.place_service(site + at, "water_tower"):
			return false
	# Basic services for workers
	if not bus.place_service(site + Vector2i(1, 8), "fire_station"):
		return false
	if not bus.place_service(site + Vector2i(1, 12), "health_clinic"):
		return false
	return bus.place_service(site + Vector2i(22, 8), "police_station")
