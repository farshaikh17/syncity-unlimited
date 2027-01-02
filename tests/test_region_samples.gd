extends RefCounted
## The region holds four ready-made cities on plots (small town, farming town, industrial city, big city); opening one gives
## the player a paused copy on that plot (docs/NEXT-VERSION.md, points 1, 11 and 12).

const TEST_REGION_SEED: int = 918274


static func run(check: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate_natural(TEST_REGION_SEED)
	check.call(RegionSamples.assign(region) and region.samples_done, "Region samples: a new region gets its sample cities")
	var seen: Dictionary = {}
	for p: Dictionary in region.plots:
		if p.has("sample"):
			seen[str(p["sample"])] = int(p["id"])
			check.call(str(p["status"]) == "town" and int(p["pop"]) > 0, "Region samples: %s stands on a town plot with people" % str(p["sample"]))
	check.call(seen.size() == 4 and seen.has("small_town") and seen.has("farming_town") and seen.has("industrial_city") and seen.has("big_city"), "Region samples: all four kinds are on the map, each once")
	check.call(not RegionSamples.assign(region), "Region samples: they are placed only once")
	var again: RegionMap = RegionMap.new()
	again.from_dict(region.to_dict())
	check.call(again.samples_done and RegionSamples.kind_of(again.plots[int(seen["farming_town"])]).get("id", "") == "farming_town", "Region samples: they survive the region's own save")
	for k: Dictionary in RegionSamples.KINDS:
		var world: SimWorld = SaveLoad.load_from_file(str(k["path"]))
		check.call(world != null and world.demand_model.pop_total > 0, "Region samples: the %s file opens with people in it" % str(k["label"]))
		if world != null and str(k["id"]) == "farming_town":
			var report: Dictionary = FarmReport.describe(world)
			check.call(int(report["farms"]) >= 10 and int(report["jobs"]) > 0, "Region samples: the farming town really farms (%d farms)" % int(report["farms"]))
		if world != null and str(k["id"]) == "industrial_city":
			check.call(int(world.demand_model.jobs_by_kind.get("industry", 0)) + int(world.demand_model.jobs_by_kind.get("heavy", 0)) + int(world.demand_model.jobs_by_kind.get("light", 0)) > 0 or world.demand_model.bar_i != 0.0, "Region samples: the industrial city has industry")
	# An older region that was saved before samples existed gets them once, on land nobody has built on.
	var old: RegionMap = RegionMap.new()
	old.generate_natural(TEST_REGION_SEED + 1)
	old.plots[0]["status"] = "player"
	old.plots[0]["name"] = "Kept City"
	check.call(RegionSamples.assign(old) and str(old.plots[0]["status"]) == "player" and not old.plots[0].has("sample"), "Region samples: a city the player already built is never replaced")

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	for i: int in range(5):
		await tree.process_frame
	var host: Node = main.get("world_host")
	var live: RegionMap = RegionMap.new()
	live.generate_natural(TEST_REGION_SEED)
	RegionSamples.assign(live)
	host.set("region", live)
	var plot: int = int(seen["farming_town"])
	var bar: TopBar = main.get("top_bar") as TopBar
	bar.select_speed(1)
	var before: SimWorld = main.get("sim_world") as SimWorld
	host.call("open_sample", plot)
	var waited: int = 0
	while main.get("sim_world") == before and waited < 2000:
		await tree.process_frame
		waited += 1
	waited = 0
	while bool(main.get("_loading_in_progress")) and waited < 2000:
		await tree.process_frame
		waited += 1
	for i: int in range(5):
		await tree.process_frame
	var world: SimWorld = main.get("sim_world") as SimWorld
	check.call(world != before and world != null, "Region samples: opening the farming town plot opens a city")
	if world != before and world != null:
		check.call(world.wide.plot_id == plot and world.wide.region_seed == TEST_REGION_SEED, "Region samples: the copy sits on the plot it was opened from")
		check.call(int(main.get("_sim_speed")) == 0, "Region samples: a sample city opens paused")
		var held: RegionMap = host.get("region") as RegionMap
		check.call(str(held.plots[plot]["status"]) == "player" and str(held.plots[plot].get("save", "")) != "", "Region samples: the plot now holds the player's own city")
		check.call(SaveFiles.list().any(func(e: Dictionary) -> bool: return str(e.get("name", "")) == world.city_name), "Region samples: the copy is among the saved cities")
		var path: String = SaveFiles.path_for(world.city_name)
		for file: String in SaveFiles.newest_paths(path):
			DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RegionMap.store_path(TEST_REGION_SEED)))
	main.free()
