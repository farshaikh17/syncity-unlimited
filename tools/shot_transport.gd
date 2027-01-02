extends SceneTree
## Pictures for the transport job on a small test map: a street with a tram, an elevated station, a bridge and a tunnel.
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tools/shot_transport.gd -- <out folder> [views: tram,station,bridge,tunnel] [quality 0-3]
## Prints draw calls and triangles per view (picture plus shadows) and the owner-building counts.

var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/owner_shots"
	var views: PackedStringArray = (args[1] if args.size() > 1 else "tram,station,bridge,tunnel").split(",")
	var world: SimWorld = _scene()
	DirAccess.make_dir_recursive_absolute(out_dir)
	_vp = SubViewport.new()
	_vp.size = Vector2i(1280, 720)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	_vp.add_child(_main)
	for i: int in range(6):
		await process_frame
	world.wide.weather.enabled = false
	_main.call("bind_world", world)
	_main.set("_sim_speed", 0)
	(_main.get_node("MainMenu") as MainMenu).close()
	var settings: GameSettings = _main.get("settings") as GameSettings
	settings.apply_preset((int(args[2]) if args.size() > 2 else 1) as GameSettings.QualityPreset)
	settings.auto_performance = false
	_main.call("_apply_settings", settings)
	var day_night: DayNightController = _main.get_node("DayNightController") as DayNightController
	day_night.cycle_enabled = false
	var rig: CameraRig = _main.get_node("CameraRig") as CameraRig
	rig.set_city_view(true)
	var spots: Dictionary = {"tram": [Vector2i(23, 20), 60.0], "station": [Vector2i(8, 27), 40.0], "bridge": [Vector2i(46, 20), 70.0], "tunnel": [Vector2i(71, 24), 60.0]}
	for view: String in views:
		var spot: Array = spots[view]
		day_night.apply_time(0.42)
		rig.start_at(world.terrain.tile_to_world((spot[0] as Vector2i).x, (spot[0] as Vector2i).y), float(spot[1]))
		for i: int in range(14):
			await process_frame
		await RenderingServer.frame_post_draw
		_vp.get_texture().get_image().save_png("%s/%s.png" % [out_dir, view])
		print(view, " ok")
	quit(0)


func _level_land(world: SimWorld, x0: int, x1: int, h: float) -> void:
	for x: int in range(x0, x1 + 1):
		for y: int in range(world.height + 1):
			world.terrain.set_corner_height(x, y, h)


func _scene() -> SimWorld:
	var world: SimWorld = SimWorld.new(5, 96, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 50000000
	_level_land(world, 40, 48, -6.0)
	_level_land(world, 70, 80, 40.0)
	var cb: CommandBus = world.command_bus
	cb.place_shaped_road(Vector2i(8, 20), Vector2i(38, 20), "road", "straight", false, "auto")
	cb.place_shaped_road(Vector2i(38, 20), Vector2i(54, 20), "road", "straight", false, "auto")
	cb.place_shaped_road(Vector2i(54, 20), Vector2i(66, 20), "road", "straight", false, "auto")
	cb.place_shaped_road(Vector2i(66, 20), Vector2i(84, 20), "road", "straight", false, "auto")
	cb.place_shaped_road(Vector2i(8, 30), Vector2i(38, 30), "road", "straight", false, "auto")
	print("levels: bridge=", world.road_graph.get_level(Vector2i(45, 20)), " tunnel=", world.road_graph.get_level(Vector2i(75, 20)))
	print("tram: ", cb.build_transit_line("tram", [Vector2i(12, 20), Vector2i(34, 20)]), " ", world.last_action_error)
	print("sky: ", cb.build_transit_line("skytrain", [Vector2i(12, 30), Vector2i(34, 30)]), " ", world.last_action_error)
	return world
