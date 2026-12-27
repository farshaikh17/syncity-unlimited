extends SceneTree
## Pictures and draw cost of the sample city (the showcase city) with the owner buildings: high, middle, close and night.
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tools/shot_owner.gd -- <out folder> [views: high,mid,close,night] [quality 0-3]
## Prints draw calls and triangles per view (picture plus shadows) and the owner-building counts.

var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/owner_shots"
	var views: PackedStringArray = (args[1] if args.size() > 1 else "high,mid,close,night").split(",")
	var world: SimWorld = ShowcaseBuilder.build_showcase_world()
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
	var focus: Vector3 = _densest(world)
	var layer: OwnerBuildingLayer = (_main.find_child("OwnerBuildings", true, false)) as OwnerBuildingLayer
	print("| View | Draw calls | Triangles | near / mid / far buildings |")
	print("|---|---:|---:|---|")
	for view: String in views:
		var zoom: float = {"high": 340.0, "mid": 95.0, "close": 50.0, "night": 95.0}.get(view, 95.0)
		day_night.apply_time(0.04 if view == "night" else 0.42)
		rig.start_at(focus, zoom)
		for i: int in range(10):
			await process_frame
		var c: Array[int] = _count()
		print("| %s (%d m) | %d | %d | %d / %d / %d |" % [view, int(zoom), c[0], c[2], int(layer.stats["near"]), int(layer.stats["mid"]), int(layer.stats["far"])])
		await RenderingServer.frame_post_draw
		_vp.get_texture().get_image().save_png("%s/%s.png" % [out_dir, view])
	quit(0)


func _count() -> Array[int]:
	var out: Array[int] = []
	for what: RenderingServer.ViewportRenderInfo in [RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]:
		var rid: RID = _vp.get_viewport_rid()
		out.append(RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, what) + RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, what))
		out.append(0)
	return out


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
