extends SceneTree
## Pictures of a saved city at three zoom steps over its densest part: -- <save file> <quality> <out folder>. (Based on draw_budget.gd.)
## Counts what the graphics chip has to draw: draw calls and triangles (picture plus shadows) at each of the six zoom steps, over the
## densest part of a city, and the worst of the four directions. The counts are the same on every computer, unlike frame rates.
## Run: xvfb-run -a godot --path . --script res://tools/draw_budget.gd -- <save file> [quality 0-3, normally 1 = Medium] [parts]
## With "parts" it also lists what each part of the picture costs.

var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var world: SimWorld = SaveLoad.load_from_file(args[0]) if args.size() > 0 else ShowcaseBuilder.build_showcase_world()
	_vp = SubViewport.new()
	var width: int = int(OS.get_environment("DRAW_W")) if OS.get_environment("DRAW_W") != "" else 1920
	_vp.size = Vector2i(width, width * 9 / 16)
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
	settings.apply_preset((int(args[1]) if args.size() > 1 else 1) as GameSettings.QualityPreset)
	settings.auto_performance = false
	_main.call("_apply_settings", settings)
	var day_night: DayNightController = _main.get_node("DayNightController") as DayNightController
	day_night.cycle_enabled = false
	day_night.apply_time(0.42)
	var rig: CameraRig = _main.get_node("CameraRig") as CameraRig
	rig.set_city_view(true)
	var focus: Vector3 = _densest(world)
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), true)
	var out_dir: String = args[2] if args.size() > 2 else "/tmp/far_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	for icons: Node in [_main.get_node_or_null("ProblemIcons")]:
		if icons != null:
			icons.set("visible", false)
	for layer: Node in _main.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	for step: int in [1, 3, 4]:
		rig.start_at(focus, CameraRig.CITY_ZOOMS[step])
		for i: int in range(16):
			await process_frame
		await RenderingServer.frame_post_draw
		_vp.get_texture().get_image().save_png("%s/zoom%d.png" % [out_dir, step + 1])
		print("saved zoom ", step + 1)
	quit(0)


## The middle of the 24 x 24 tile square with the most building height in it.
func _densest(world: SimWorld) -> Vector3:
	var sums: Dictionary = {}
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var cell: Vector2i = (b["origin"] as Vector2i) / 24
		sums[cell] = float(sums.get(cell, 0.0)) + 6.0 + float(b.get("height_m", 6.0))
	var best: Vector2i = Vector2i(world.width, world.height) / 48
	for cell_v: Variant in sums.keys():
		if float(sums[cell_v]) > float(sums.get(best, 0.0)):
			best = cell_v as Vector2i
	return world.terrain.tile_to_world(best.x * 24 + 12, best.y * 24 + 12)
