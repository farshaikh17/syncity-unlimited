extends SceneTree
## Pictures of a saved city from the normal playing camera, one for every zoom step, time and weather asked for.
## Run: xvfb-run -a godot --path . --script res://tools/shot_weather.gd -- <save file> <picture folder> [steps, as 1,4,6] [looks, as noon,day,fog,rain,sunset,evening,night,nightfog] [month 0 to 11]

const LOOKS: Dictionary = {
	"noon": [0.50, WeatherSystem.State.CLEAR], "sunset": [0.72, WeatherSystem.State.CLEAR],
	"day": [0.42, WeatherSystem.State.CLEAR], "fog": [0.42, WeatherSystem.State.FOG], "rain": [0.42, WeatherSystem.State.RAIN],
	"evening": [0.80, WeatherSystem.State.CLEAR], "night": [0.92, WeatherSystem.State.CLEAR], "nightfog": [0.92, WeatherSystem.State.FOG],
}


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var world: SimWorld = SaveLoad.load_from_file(args[0])
	if args.size() > 4:
		world.month_count = int(args[4])
		world.wide.weather.season = WeatherSystem.season_for_month(int(args[4]))
	var steps: PackedStringArray = (args[2] if args.size() > 2 else "1,2,3,4,5,6").split(",")
	var looks: PackedStringArray = (args[3] if args.size() > 3 else "day,fog,night").split(",")
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(6):
		await process_frame
	main.call("bind_world", world)
	(main.get_node("MainMenu") as MainMenu).close()
	var settings: GameSettings = main.get("settings") as GameSettings
	settings.apply_preset(GameSettings.QualityPreset.MEDIUM)
	settings.auto_performance = false
	main.call("_apply_settings", settings)
	main.set("_sim_speed", 1)
	for i: int in range(60): # the cars drive out
		await process_frame
	main.set("_sim_speed", 0)
	var day_night: DayNightController = main.get_node("DayNightController") as DayNightController
	day_night.cycle_enabled = false
	var rig: CameraRig = main.get_node("CameraRig") as CameraRig
	rig.set_city_view(true)
	for layer: Node in main.get_children():
		if layer is CanvasLayer:
			(layer as CanvasLayer).visible = false
	var focus: Vector3 = _busiest(world)
	world.wide.weather.enabled = true
	for look: String in looks:
		day_night.apply_time(float((LOOKS[look] as Array)[0]))
		world.wide.weather.state = int((LOOKS[look] as Array)[1]) as WeatherSystem.State
		var weather: WeatherView = main.find_child("WeatherView", true, false) as WeatherView
		for i: int in range(40): # the weather fades in
			weather._process(0.5)
		for step: String in steps:
			rig.start_at(focus, CameraRig.CITY_ZOOMS[int(step) - 1])
			for i: int in range(8):
				await process_frame
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [args[1], look, step])
	quit(0)


## The road tile with the most traffic.
func _busiest(world: SimWorld) -> Vector3:
	var best: Vector2i = Vector2i(world.width / 2, world.height / 2)
	var most: float = -1.0
	for t_v: Variant in world.road_graph.road_tiles.keys():
		var t: Vector2i = t_v as Vector2i
		var load_here: float = world.traffic_layer.get_value(t.x, t.y)
		if load_here > most:
			most = load_here
			best = t
	return world.terrain.tile_to_world(best.x, best.y)
