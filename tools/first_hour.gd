extends SceneTree
## A plain new player on a fresh region city, played headless for a few game years with only player commands: one street off the
## starting highway, a few zones, power, water, then (in variant "services") police, fire, a clinic, a school and a park.
## Prints money, people, buildings and the reasons lots give for not growing, every 3 months. Used for balancing the first hour.
## Run: godot --headless --path . --script res://tools/first_hour.gd -- <variant: bare|services|rich> <months> [region seed]

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var variant: String = args[0] if args.size() > 0 else "services"
	var months: int = int(args[1]) if args.size() > 1 else 36
	var seed_value: int = int(args[2]) if args.size() > 2 else 7
	var map: RegionMap = RegionMap.new()
	map.generate(seed_value)
	var plot: int = -1
	var best: float = -1.0
	for p: Dictionary in map.plots:
		if str(p["status"]) != "free":
			continue
		var d: Vector2i = map.plot_dims(int(p["id"]))
		if d.x * d.y > best:
			best = d.x * d.y
			plot = int(p["id"])
	var dims: Vector2i = map.plot_dims(plot)
	var world: SimWorld = SimWorld.new(int(map.plots[plot]["seed"]), dims.x, dims.y)
	RegionLand.new(map.seed_value, map.land_version).apply(world, map.plot_origin(plot))
	world.wide.land_from_region = true
	world.wide.region_seed = map.seed_value
	world.wide.plot_id = plot
	world.apply_land_rules()
	CityStart.setup_region(world, RegionLand.new(map.seed_value, map.land_version), map.plot_origin(plot))
	MegaProjects.instant_build = false
	print("[FH] variant=%s plot=%d size=%s start funds=%d" % [variant, plot, str(dims), world.funds])
	var bus: CommandBus = world.command_bus
	if variant == "idle":
		# A new city left alone keeps its money (CHATGPT-LIST-2 job 9).
		for m: int in range(months):
			for d: int in range(30):
				world.tick(1)
			if (m + 1) % 6 == 0:
				_report(world, m + 1)
		quit()
		return
	var from: Vector2i = Vector2i(-1, -1)
	var dir: Vector2i = Vector2i.ZERO
	var bestd: float = INF
	var middle: Vector2 = Vector2(world.width, world.height) * 0.5
	for t_v: Variant in world.road_graph.extras.historic.keys():
		var t: Vector2i = t_v
		if world.transit.is_historic_rail(t):
			continue
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if world.road_graph.extras.historic.has(t + d):
				continue
			var clear: bool = true
			for i: int in range(1, 30):
				for s: int in range(-4, 5):
					var q: Vector2i = t + d * i + Vector2i(d.y, d.x) * s
					if not world.terrain.in_tile_bounds(q.x, q.y) or world.terrain.is_water_tile(q.x, q.y) or (i > 1 and world.road_graph.has_road(q)) or (q != t and world.transit.is_historic_rail(q)):
						clear = false
						break
				if not clear:
					break
			if clear and Vector2(t).distance_to(middle) < bestd:
				bestd = Vector2(t).distance_to(middle)
				from = t
				dir = d
	if from.x < 0:
		print("[FH] no clear strip beside the highway")
		quit(1)
		return
	var side: Vector2i = Vector2i(absi(dir.y), absi(dir.x))
	var k: int = 2 if variant == "big" else 1 # "big": a street twice as long and twice the zoned land
	print("[FH] street from ", from, " dir ", dir, " main street: ", bus.place_road(from, from + dir * 20 * k, "road"), " ", world.last_action_error if "last_action_error" in world else "")
	for i: int in [6 * k, 13 * k, 20 * k]:
		bus.place_road(from + dir * i - side * 3, from + dir * i + side * 3, "street")
	var zones: Array = [Zones.Type.RESIDENTIAL_LOW, Zones.Type.COMMERCIAL_LOW, Zones.Type.INDUSTRIAL_LOW]
	var spans: Array = [[2, 12 * k], [13 * k, 17 * k], [18 * k, 20 * k]]
	for z: int in range(3):
		var a: Vector2i = from + dir * int(spans[z][0])
		var b: Vector2i = from + dir * int(spans[z][1])
		for s: int in [-3, 1]:
			var r: Rect2i = Rect2i(a + side * s, Vector2i.ONE).expand(b + side * (s + 2))
			r.size += Vector2i.ONE
			bus.zone_area(r, zones[z])
	if variant == "rich":
		world.funds += 400000
	var ids: Array = ["coal_plant", "water_tower"]
	if variant != "bare":
		ids.append_array(["police_station", "fire_station", "health_clinic", "elementary_school", "park"])
	for id: String in ids:
		var done: bool = false
		for i: int in range(2, 20 * k):
			for s: int in [-8, 5, -10, 7, -6, 4]:
				if not done and world.get_placement_problem(id, from + dir * i + side * s) == "":
					done = bus.place_service(from + dir * i + side * s, id)
		print("[FH] ", id, " placed: ", done, " funds ", world.funds)
	for m: int in range(months):
		for d: int in range(30):
			world.tick(1)
		if (m + 1) % 3 == 0 or m < 3:
			_report(world, m + 1)
	quit()


func _report(world: SimWorld, month: int) -> void:
	var dm: DemandModel = world.demand_model
	print("[FH] month %2d funds %8d net %6d pop %5d bld %3d jobs c%d i%d bars R%.2f C%.2f I%.2f held %s empty %s" % [month, world.funds, int(world.budget.last_net), dm.pop_total, world.buildings.size(), dm.jobs_c, dm.jobs_i, dm.bar_r, dm.bar_c, dm.bar_i, str(dm.held_back), str(dm.empty_plots)])
