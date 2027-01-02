extends SceneTree
## Pictures of the real-data regions from the real game: the region map, then a city founded on a land of it.
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1600x900 --script res://tools/region_pictures.gd -- /tmp/rp 15010002 [more seeds]

var _main: Node
var _out: String = "/tmp/rp"


func _init() -> void:
	call_deferred("_run")


func _wait(n: int) -> void:
	for i: int in range(n):
		await process_frame


func _shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	await _wait(14)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("[RP] shot ", name)


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _wait(5)
	var host: Node = _main.get("world_host")
	for i: int in range(1, args.size()):
		var seed_value: int = int(args[i])
		var e: Dictionary = RegionCatalog.entry_for_seed(seed_value)
		var tag: String = str(e["id"])
		var region: RegionMap = RegionMap.new()
		region.generate_natural(seed_value)
		RegionCatalog.name_plots(region)
		host.set("region", region)
		_main.call("_show_region_home", false)
		await _wait(20)
		await _shot(tag + "-1-region-map")
		var land: RegionLand = RegionLand.new(seed_value, RegionLand.NATURAL_VERSION)
		var best: int = 0
		var best_share: float = 2.0
		for p: Dictionary in region.plots:
			var share: float = land.buildable_share(region.plot_origin(int(p["id"])), region.plot_dims(int(p["id"])), 16)
			if share >= 0.55 and share < best_share:
				best_share = share
				best = int(p["id"])
		var w: SimWorld = host.call("new_world_on_plot", best, "Probe %s" % tag) as SimWorld
		await _main.call("bind_world", w)
		await _wait(20)
		var cam: CameraRig = _main.get_node("CameraRig") as CameraRig
		cam.look_at_point(Vector3(float(w.width) * 0.5, 0.0, float(w.height) * 0.5) * w.terrain.tile_size, 330.0)
		await _shot(tag + "-2-city-on-plot-%d" % best)
		print("[RP] ", tag, " plot ", best, " land ", region.plots[best]["name"], " buildable ", best_share)
	quit()
