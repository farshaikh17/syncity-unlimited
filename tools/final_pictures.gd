extends SceneTree
## Pictures of the big push from the real game: the region map with its four sample plots, each sample city opened from its
## plot, and a tall building going up in its four steps. Run under a display:
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 --script res://tools/final_pictures.gd -- /tmp/fp

var _main: Node
var _out: String = "/tmp/fp"


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	call_deferred("_run")


func _wait(n: int) -> void:
	for i: int in range(n):
		await process_frame


func _shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	await _wait(12)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("[FP] shot ", name)


func _open(host: Node, plot: int) -> void:
	var prev: Object = _main.get("sim_world")
	host.call("open_sample", plot)
	var waited: int = 0
	while (_main.get("sim_world") == prev or bool(_main.get("_loading_in_progress"))) and waited < 6000:
		await process_frame
		waited += 1
	await _wait(10)


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _wait(5)
	var host: Node = _main.get("world_host")
	var region: RegionMap = RegionMap.load_or_create(918276)
	host.set("region", region)
	_main.call("_show_region_home", false)
	await _wait(20)
	await _shot("01-region-map")
	var cam: CameraRig = _main.get_node("CameraRig") as CameraRig
	for p: Dictionary in region.plots:
		if not p.has("sample"):
			continue
		await _open(host, int(p["id"]))
		var w: SimWorld = _main.get("sim_world") as SimWorld
		print("[FP] opened ", p["sample"], " ", w.city_name, " people ", w.demand_model.pop_total, " speed ", _main.get("_sim_speed"))
		var centre: Vector3 = Vector3(float(w.width) * 0.5, 0.0, float(w.height) * 0.5) * w.terrain.tile_size
		cam.look_at_point(centre, 260.0)
		await _shot("02-sample-" + str(p["sample"]))
		if str(p["sample"]) == "big_city":
			var view: BuildingView = _main.get("building_view") as BuildingView
			var best: int = -1
			var best_h: float = 0.0
			for bid_v: Variant in w.buildings.keys():
				var b: Dictionary = w.buildings[bid_v] as Dictionary
				if int(b.get("density", 1)) >= 3 and float(b.get("height_m", 0.0)) > best_h:
					best_h = float(b["height_m"])
					best = int(bid_v)
			if best >= 0 and view != null:
				var b2: Dictionary = w.buildings[best] as Dictionary
				var o: Vector2i = b2["origin"] as Vector2i
				var pt: Vector3 = Vector3(float(o.x), 0.0, float(o.y)) * w.terrain.tile_size
				for step: int in range(4):
					view._construction_end_day[best] = w.tick_count + BuildingView.CONSTRUCTION_DAYS - int(float(step) * 0.26 * float(BuildingView.CONSTRUCTION_DAYS))
					view._on_building_changed(best)
					view._refresh_scaffolding()
					cam.look_at_point(pt, 110.0)
					await _shot("03-rising-step-%d" % (step + 1))
				view._construction_end_day.erase(best)
				view._stage_drawn.erase(best)
				view._on_building_changed(best)
				view._refresh_scaffolding()
				await _shot("03-rising-finished")
	quit()
