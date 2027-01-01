extends SceneTree
## A pedestrian street: a footpath that joins a road, with homes and shops facing it. For the owner to judge.
## Run like shot_look.gd: -- <out folder>

var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _build() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.cheats.set_flag(world, "unlimited_power", true)
	world.cheats.set_flag(world, "unlimited_water", true)
	world.command_bus.place_road(Vector2i(6, 10), Vector2i(40, 10), "road")
	# A pedestrian street from the road, homes on one side, shops on the other, and a small park at its end.
	WalkPaths.apply(world, {"kind": "footpath", "from": Vector2i(22, 11), "to": Vector2i(22, 22)})
	world.command_bus.zone_area(Rect2i(23, 12, 4, 10), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(18, 12, 4, 10), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.place_service(Vector2i(21, 23), "park")
	for lid_v: Variant in world.lot_subdivider.lots.keys():
		var lot: Dictionary = world.lot_subdivider.lots[lid_v] as Dictionary
		var home: bool = Zones.category_of(int(lot["zone_type"])) == Zones.Category.RESIDENTIAL
		var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2" if home else "com_l_t1_2x2")
		var sz: Variant = def.get("size", Vector2i.ZERO)
		var def_size: Vector2i = sz as Vector2i if sz is Vector2i else Vector2i(int((sz as Array)[0]), int((sz as Array)[1]))
		if def_size == (lot["size"] as Vector2i):
			world.spawn_building(int(lot["id"]), def, false)
	print("lots %d buildings %d street %s" % [world.lot_subdivider.lots.size(), world.buildings.size(), str(WalkPaths.is_street(world, Vector2i(22, 15)))])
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
	for view: Array in [["street_close", Vector2i(31, 24), 40.0], ["street_far", Vector2i(31, 24), 85.0]]:
		rig.start_at(world.terrain.tile_to_world((view[1] as Vector2i).x, (view[1] as Vector2i).y), float(view[2]))
		for i: int in range(20):
			await process_frame
		await RenderingServer.frame_post_draw
		_vp.get_texture().get_image().save_png("%s/%s.png" % [out_dir, view[0]])
		print("saved ", view[0])
	quit()
