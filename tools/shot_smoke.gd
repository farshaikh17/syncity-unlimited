extends SceneTree
## Factory smoke, switched off and on, from one fixed camera over the industry blocks of the look-test city.
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tools/shot_smoke.gd -- <out folder>

var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/owner_shots"
	var world: SimWorld = LookCity.build(false)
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
	settings.apply_preset((1) as GameSettings.QualityPreset)
	settings.auto_performance = false
	_main.call("_apply_settings", settings)
	var day_night: DayNightController = _main.get_node("DayNightController") as DayNightController
	day_night.cycle_enabled = false
	var rig: CameraRig = _main.get_node("CameraRig") as CameraRig
	rig.set_city_view(true)
	# The little warning drops are left out of the pictures: they are a menu aid, not part of the city.
	var icons: Node = _main.get_node_or_null("ProblemIcons")
	if icons != null:
		icons.set("visible", false)
	(_main.get_node("MainMenu") as MainMenu).close()
	day_night.apply_time(0.42)
	for layer: Node in _main.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var at: Vector3 = world.terrain.tile_to_world(45, 66)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	_vp.add_child(cam)
	cam.position = at + Vector3(110.0, 100.0, 120.0)
	cam.look_at(at + Vector3(0.0, 12.0, 0.0))
	cam.make_current()
	for on: bool in [true, false]:
		CityOptions.set_value(world, "smoke", on)
		for i: int in range(30):
			await process_frame
			cam.make_current()
		await RenderingServer.frame_post_draw
		_vp.get_texture().get_image().save_png("%s/%s.png" % [out_dir, "on" if on else "off"])
	quit(0)
