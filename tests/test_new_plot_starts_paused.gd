extends RefCounted
## A new city on a region plot opens paused (docs/NEXT-VERSION.md, point 12).

const TEST_REGION_SEED: int = 918273


static func run(check: Callable) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	for i: int in range(5):
		await tree.process_frame
	var host: Node = main.get("world_host")
	var region: RegionMap = RegionMap.load_or_create(TEST_REGION_SEED)
	host.set("region", region)
	var plot: int = -1
	for i: int in range(region.plots.size()):
		if str(region.plots[i]["status"]) != "player":
			plot = i
			break
	check.call(plot >= 0, "Paused start: the test region has a free plot")
	var bar: TopBar = main.get("top_bar") as TopBar
	bar.select_speed(1)
	var old: SimWorld = main.get("sim_world") as SimWorld
	MainMenu.new_city_plot = plot
	MainMenu.new_city_own_land = false
	await main.call("_start_new_city", 1, 128, "Paused Start Test")
	var world: SimWorld = main.get("sim_world") as SimWorld
	check.call(world != old and world.wide.plot_id == plot, "Paused start: the new city is on the chosen plot")
	check.call(int(main.get("_sim_speed")) == 0, "Paused start: a new city on a region plot opens paused")
	var path: String = SaveFiles.path_for(world.city_name)
	for file: String in SaveFiles.newest_paths(path):
		DirAccess.remove_absolute(file)
	MainMenu.new_city_plot = -1
	# Freed at once, so its window-resize handler does not outlive it into later tests.
	main.free()
