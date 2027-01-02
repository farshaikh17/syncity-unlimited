extends SceneTree
## Three streets side by side, homes of one wealth on each: poor at the top, middle, rich at the bottom. For the owner to judge.
## Run like shot_look.gd: -- <out folder>

var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _build() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	var lot_id: int = 1
	for tier: int in [1, 2, 3]:
		var road_y: int = 6 + tier * 9
		for x: int in range(8, 56):
			world.road_graph.road_tiles[Vector2i(x, road_y)] = "road"
		world.road_graph.rebuild_graph()
		for x: int in range(10, 52, 3):
			for side: int in [road_y - 2, road_y + 1]:
				var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2").duplicate()
				def["tier"] = tier
				var yard_y: int = side - 1 if side < road_y else side + 2
				world.lot_subdivider.lots[lot_id] = {"id": lot_id, "origin": Vector2i(x, side), "size": Vector2i(2, 2), "zone_type": Zones.Type.RESIDENTIAL_LOW, "road_tile": Vector2i(x, road_y), "facing": Vector2i(0, 1 if side < road_y else -1), "building_id": -1}
				world.spawn_building(lot_id, def, false)
				for dx: int in range(3):
					var i: int = yard_y * world.width + x + dx
					world.lot_subdivider.tile_to_yard[i] = lot_id
				lot_id += 1
	return world


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/owner_shots"
	var world: SimWorld = _build()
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
	settings.apply_preset(1 as GameSettings.QualityPreset)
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
	day_night.apply_time(0.42)
	for layer: Node in _main.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	for view: Array in [["poor", Vector2i(30, 15), 62.0], ["middle", Vector2i(30, 24), 62.0], ["rich", Vector2i(30, 33), 62.0]]:
		rig.start_at(world.terrain.tile_to_world((view[1] as Vector2i).x, (view[1] as Vector2i).y), float(view[2]))
		for i: int in range(20):
			await process_frame
		await RenderingServer.frame_post_draw
		_vp.get_texture().get_image().save_png("%s/%s.png" % [out_dir, view[0]])
		print("saved ", view[0])
	quit()
