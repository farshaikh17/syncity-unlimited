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
				var ids: Array[int] = _free_ids(host.region, 3)
				screen.debug_mode("road")
				screen.debug_select_plot(ids[0])
				screen.debug_select_plot(ids[1])
				screen.debug_mode("rail")
				screen.debug_select_plot(ids[1])
				screen.debug_select_plot(ids[2])
				screen.debug_mode("select")
				screen.debug_hover_plot(ids[2])
			"tunnel", "tunnel_near":
				# The mouth facing most nearly south, so that the camera looks into it.
				var natural: RegionNatural = RegionNatural.of(host.region.seed_value)
				var at: Vector2 = Vector2(896, 896)
				var into: Vector2 = Vector2(0, -1)
				var best: float = -2.0
				for r: Dictionary in natural.routes:
					var pts: PackedVector2Array = r["pts"]
					for t: Vector2i in r["tunnels"] as Array[Vector2i]:
						for end: Vector2i in [Vector2i(t.x, t.x + 3), Vector2i(t.y, t.y - 3)]:
							if end.x < 12 or end.x > pts.size() - 13:
								continue
							var d: Vector2 = (pts[end.y] - pts[end.x]).normalized()
							var score: float = -d.y + (0.4 if r["kind"] == "road" else 0.0)
							if score > best:
								best = score
								into = d
								at = pts[end.x]
				var yaw: float = rad_to_deg(atan2(-into.x, -into.y)) + 25.0
				screen.debug_camera(Vector3(at.x, 4.0, at.y), 110.0 if shot == "tunnel_near" else 320.0, yaw, 30.0 if shot == "tunnel_near" else 42.0)
			"city":
				var cid: int = _first_free(host.region)
				MainMenu.new_city_plot = cid
				await main.call("_start_new_city", 1, 256, "Shot Town")
				(main.get("main_menu") as MainMenu).close()
				for i: int in range(20):
					await process_frame
				main.call("_return_to_region")
				for i: int in range(20):
					await process_frame
				screen.debug_camera(_centre_of(host.region, cid), 420.0, 0.0, 50.0)
		for i: int in range(12):
			await process_frame
		vp.get_texture().get_image().save_png("%s/region_%s.png" % [out, shot])
		print("saved ", shot)
	CrashLog.end() # so the next picture run does not show the "did not close properly" note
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


func _free_ids(region: RegionMap, n: int) -> Array[int]:
	var land: RegionLand = RegionLand.new(region.seed_value, region.land_version)
	var routes: RegionRoutes = RegionRoutes.new(land)
	var out: Array[int] = []
	for p: Dictionary in region.plots:
		if routes.eligible(region, int(p["id"])) and str(p["status"]) == "free":
			out.append(int(p["id"]))
			if out.size() == n:
				break
	return out
