extends SceneTree
## A busy test city for the speed test: the residential sample's land, but a 100 x 100 tile block of streets and zones of every kind
## and density, grown for a few years. Used with tools/perf_details.gd to measure a city that is heavy to draw.
## godot --headless --path . --script res://tools/busy_city.gd -- <output .city> [months, default 600]

const REGION_SEED: int = 801
const BLOCK: Vector2i = Vector2i(100, 100)


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty() or args[0].get_extension() != "city":
		printerr("Pass the output .city path after --")
		quit(2)
		return
	var world: SimWorld = build(int(args[1]) if args.size() > 1 else 600)
	if world == null or not SaveLoad.save_to_file(world, args[0]):
		printerr("Could not build or save the busy test city")
		quit(1)
		return
	var abandoned: int = 0
	var unpowered: int = 0
	for b_v: Variant in world.buildings.values():
		abandoned += 1 if bool((b_v as Dictionary).get("abandoned", false)) else 0
		unpowered += 0 if bool((b_v as Dictionary).get("has_power", false)) else 1
	print("Saved %d people, %d buildings (%d abandoned, %d without power) to %s" % [world.demand_model.pop_total, world.buildings.size(), abandoned, unpowered, args[0]])
	quit(0)


static func build(months: int) -> SimWorld:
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
		world.city_name = "Busy Test"
		world.wide.land_from_region = true
		world.wide.region_seed = REGION_SEED
		world.wide.plot_id = id
		region.apply_to_world(world)
		world.funds = 50000000
		world.milestones.unlock_all()
		_lay_out(world, site)
		for i: int in range(months):
			world.tick(30)
			world.funds = maxi(world.funds, 5000000)
		return world
	return null


## The flattest 100 x 100 square: fewest water or too-steep tiles.
static func _site(terrain: TerrainMap) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_bad: int = 1 << 30
	for y: int in range(4, terrain.height - BLOCK.y - 4, 4):
		for x: int in range(4, terrain.width - BLOCK.x - 4, 4):
			var bad: int = 0
			for yy: int in range(y, y + BLOCK.y, 2):
				for xx: int in range(x, x + BLOCK.x, 2):
					if terrain.is_water_tile(xx, yy) or terrain.is_too_steep(xx, yy):
						bad += 1
			if bad < best_bad:
				best_bad = bad
				best = Vector2i(x, y)
	return best


static func _lay_out(world: SimWorld, site: Vector2i) -> void:
	var bus: CommandBus = world.command_bus
	# Streets every 10 tiles, both ways; avenues through the middle.
	for k: int in range(0, 100, 10):
		bus.place_road(site + Vector2i(0, k), site + Vector2i(99, k), "avenue" if k == 50 else "street")
		bus.place_road(site + Vector2i(k, 0), site + Vector2i(k, 99), "avenue" if k == 50 else "street")
	# Each 9-tile band between streets gets a zone: dense in the middle, industry at one edge.
	for by: int in range(0, 90, 10):
		for bx: int in range(0, 90, 10):
			var rect: Rect2i = Rect2i(site + Vector2i(bx + 1, by + 1), Vector2i(9, 9))
			var ring: int = maxi(absi(bx + 5 - 50), absi(by + 5 - 50)) / 10
			var zone: int
			if bx >= 80:
				zone = Zones.Type.INDUSTRIAL_MEDIUM if ring > 1 else Zones.Type.INDUSTRIAL_LOW
			elif ring <= 1:
				zone = Zones.Type.COMMERCIAL_HIGH if (bx + by) % 20 == 0 else Zones.Type.RESIDENTIAL_HIGH
			elif ring <= 3:
				zone = Zones.Type.COMMERCIAL_MEDIUM if (bx / 10 + by / 10) % 3 == 0 else Zones.Type.RESIDENTIAL_MEDIUM
			else:
				zone = Zones.Type.RESIDENTIAL_LOW
			bus.zone_area(rect, zone)
	# Power and water spread through the buildings around them, so put a few in every row of blocks.
	for by: int in range(0, 90, 30):
		for bx: int in range(0, 90, 30):
			bus.place_service(site + Vector2i(bx + 2, by + 2), "wind_turbine")
			bus.place_service(site + Vector2i(bx + 4, by + 2), "wind_turbine")
			bus.place_service(site + Vector2i(bx + 6, by + 2), "water_tower")
