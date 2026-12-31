extends SceneTree
## Founds a city on a land of the random region and takes pictures inside it, next to the same land on the region map.
## xvfb-run -a godot --path . --script res://tools/shot_region_city.gd -- <outdir>

func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp"
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(10):
		await process_frame
	(main.get("camera_rig") as CameraRig).edge_pan_enabled = false
	var host: WorldHost = main.get("world_host") as WorldHost
	var natural: RegionNatural = RegionNatural.of(host.region.seed_value)
	# The free land whose ground comes closest to a river, so the picture shows water, road and rail.
	var best: int = 0
	var most: int = -1
	for p: Dictionary in host.region.plots:
		if str(p["status"]) != "free":
			continue
		var cells: Rect2i = natural.plots[int(p["id"])]["rect"] as Rect2i
		var poly: PackedVector2Array = natural.plots[int(p["id"])]["poly"] as PackedVector2Array
		var wet: int = 0
		for y: int in range(cells.position.y * 128, cells.end.y * 128, 4):
			for x: int in range(cells.position.x * 128, cells.end.x * 128, 4):
				if natural.river_distance(x, y) < 0.0 and Geometry2D.is_point_in_polygon(Vector2(x, y), poly):
					wet += 1
		if wet > most:
			most = wet
			best = int(p["id"])
	var rect: Rect2i = natural.plots[best]["rect"] as Rect2i
	print("land ", best, " cells ", rect, " river samples inside ", most, " seed ", host.region.seed_value)
	var screen: RegionWorld = host.region_screen
	var mid: Vector2 = (Vector2(rect.position) + Vector2(rect.size) * 0.5) * RegionLand.CELL_TILES
	screen.debug_camera(Vector3(mid.x, 0, mid.y), float(maxi(rect.size.x, rect.size.y)) * 210.0, 0.0, 85.0)
	for i: int in range(20):
		await process_frame
	vp.get_texture().get_image().save_png(out + "/land_region.png")
	MainMenu.new_city_plot = best
	var t0: int = Time.get_ticks_msec()
	await main.call("_start_new_city", 1, 256, "Shot Town")
	print("founded in ms ", Time.get_ticks_msec() - t0)
	(main.get("main_menu") as MainMenu).close()
	for i: int in range(40):
		await process_frame
	vp.get_texture().get_image().save_png(out + "/city_start.png")
	var rig: Node = main.get("camera_rig") as Node
	var world: SimWorld = main.get("sim_world") as SimWorld
	var w: float = world.width
	var h: float = world.height
	var ts: float = world.terrain.tile_size
	print("tile size ", ts, " world ", w, " x ", h, " zoom max ", rig.get("zoom_max"))
	print("road tiles ", world.road_graph.road_tiles.size(), " rail lines ", world.transit.historic_rail.size())
	var lo: Vector2i = Vector2i(9999, 9999)
	var hi: Vector2i = Vector2i(-1, -1)
	for t: Variant in world.road_graph.road_tiles:
		var tile: Vector2i = t if t is Vector2i else Vector2i(int(t) % world.width, int(t) / world.width)
		lo = Vector2i(mini(lo.x, tile.x), mini(lo.y, tile.y))
		hi = Vector2i(maxi(hi.x, tile.x), maxi(hi.y, tile.y))
	print("road bounds ", lo, hi, " type ", typeof(world.road_graph.road_tiles))
	print("camera ", vp.get_camera_3d().global_position, " bounds ", rig.get("map_bounds_meters"), " view ", rig.get("city_view"))
	for child: Node in main.get_children():
		if child is Node3D:
			print("node ", child.name, " ", (child as Node3D).position, " ", (child as Node3D).visible, " ", child.get_child_count())
	# The loose end of the highway in the middle of the city: the road tile nearest the centre.
	var road_at: Vector2 = Vector2(w, h) * ts * 0.5
	var near: float = INF
	for t: Variant in world.road_graph.road_tiles:
		var tile: Vector2i = t if t is Vector2i else Vector2i(int(t) % world.width, int(t) / world.width)
		if Vector2(tile).distance_to(Vector2(w, h) * 0.5) < near:
			near = Vector2(tile).distance_to(Vector2(w, h) * 0.5)
			road_at = Vector2(tile) * ts
	print("nearest road to centre, tiles ", near)
	(rig as CameraRig).edge_pan_enabled = false
	for shot: Array in [["city_wide", 1500.0, 89.0], ["city_play", 330.0, 55.0]]:
		rig.call("set_view", {"city": false, "x": road_at.x, "z": road_at.y, "zoom": shot[1], "yaw": 0.0, "pitch": deg_to_rad(shot[2])})
		# Only the last frames are drawn (needs --fixed-fps; remove if the game gets GPU particles).
		RenderingServer.render_loop_enabled = false
		for i: int in range(90):
			await process_frame
		RenderingServer.render_loop_enabled = true
		for i: int in range(5):
			await process_frame
		print(shot[0], " camera ", vp.get_camera_3d().global_position)
		vp.get_texture().get_image().save_png(out + "/" + str(shot[0]) + ".png")
	quit()
