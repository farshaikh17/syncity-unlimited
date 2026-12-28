extends SceneTree
## Runs the speed test's "what is slow" run on a saved city and prints the result. Frame rates on a cloud machine mean nothing for
## the owner's laptop; draw calls and triangles do carry over.
## xvfb-run -a godot --path . --script res://tools/perf_details.gd -- <save file> [quality 0-3, default 1] [renderer note]
## Use `-- empty 1` for a reproducible unbuilt 128x128 map (seed 801), Medium.
## Make the busy test city first: godot --headless --path . --script res://tools/busy_city.gd -- /tmp/busy.city
## Other renderers: add  --rendering-method mobile  or  gl_compatibility  before --path.

var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless":
		printerr("Rendering benchmark requires a display; headless FPS and draw counts are not valid.")
		quit(2)
		return
	var world: SimWorld = benchmark_world(args)
	if world == null:
		printerr("Cannot load benchmark city.")
		quit(2)
		return
	_vp = SubViewport.new()
	_vp.size = Vector2i(1920, 1009)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	_vp.add_child(_main)
	for i: int in range(6):
		await process_frame
	world.wide.weather.enabled = false
	_main.call("bind_world", world)
	(_main.get_node("MainMenu") as MainMenu).close()
	var rig: CameraRig = _main.get_node("CameraRig") as CameraRig
	rig.set_city_view(true)
	for i: int in range(6):
		await process_frame
	var env: Environment = (_main.get_node("WorldEnvironment") as WorldEnvironment).environment
	var flags: Array = [env.fog_enabled, env.ssao_enabled, env.glow_enabled, env.ssr_enabled, _vp.msaa_3d, _main.get_node("NatureView").visible]
	var test: SpeedTest = SpeedTest.new()
	root.add_child(test)
	var quality: int = int(args[1]) if args.size() > 1 else 1
	test.start_details(_main, quality)
	var details: Dictionary = (await test.details_finished) as Dictionary
	print("%d people, %d buildings, map %dx%d" % [world.demand_model.pop_total, world.buildings.size(), world.width, world.height])
	print(SpeedTest.details_text(RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), "1920x1009", world.buildings.size(), details))
	var after: Array = [env.fog_enabled, env.ssao_enabled, env.glow_enabled, env.ssr_enabled, _vp.msaa_3d, _main.get_node("NatureView").visible]
	print("Everything put back: %s" % ("yes" if after == flags else "NO, before %s after %s" % [flags, after]))
	quit(0 if after == flags else 1)


## Same seed and map size across revisions to compare empty-map rendering rather than growth.
static func benchmark_world(args: PackedStringArray) -> SimWorld:
	if args.is_empty():
		return ShowcaseBuilder.build_showcase_world()
	if args[0] == "empty":
		return SimWorld.new(801, 128, 128)
	return SaveLoad.load_from_file(args[0])
