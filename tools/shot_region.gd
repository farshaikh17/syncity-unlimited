extends SceneTree
## Pictures of the region map. xvfb-run -a godot --path . --script res://tools/shot_region.gd -- <outdir> <width> <shots, comma separated>
## Shots: home, hover, select, road, close, turned, night-free list grows with the screen.

func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp"
	var width: int = int(args[1]) if args.size() > 1 else 1920
	var shots: PackedStringArray = (args[2] if args.size() > 2 else "home").split(",")
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(width, width * 9 / 16)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(10):
		await process_frame
	main.call("_show_region_home", false)
	for i: int in range(15):
		await process_frame
	var host: WorldHost = main.get("world_host") as WorldHost
	var screen: RegionWorld = host.region_screen
	for shot: String in shots:
		match shot:
			"hover":
				screen.debug_hover_plot(_first_free(host.region))
			"select":
				screen.debug_select_plot(_first_free(host.region))
			"close":
				screen.debug_camera(_centre_of(host.region, _first_free(host.region)), 330.0, 0.0, 50.0)
			"turned":
				screen.debug_camera(Vector3(512, 0, 384), 900.0, 70.0, 45.0)
			"road":
				screen.debug_mode("road")
		for i: int in range(12):
			await process_frame
		vp.get_texture().get_image().save_png("%s/region_%s.png" % [out, shot])
		print("saved ", shot)
	quit()


func _first_free(region: RegionMap) -> int:
	var land: RegionLand = RegionLand.new(region.seed_value, region.land_version)
	var routes: RegionRoutes = RegionRoutes.new(land)
	for p: Dictionary in region.plots:
		if routes.eligible(region, int(p["id"])) and str(p["status"]) == "free":
			return int(p["id"])
	return 0


func _centre_of(region: RegionMap, id: int) -> Vector3:
	var c: Vector2i = RegionRoutes.centre(region, id)
	return Vector3(c.x, 0, c.y)
