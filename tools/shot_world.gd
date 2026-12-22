extends SceneTree
## Pictures of the wider world: weather, seasons, disasters, districts, terrain and the region screen. Run:
## VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a godot --path . --script res://tools/shot_world.gd -- <out dir> [width] [shot names]

var _vp: SubViewport
var _main: Node3D
var _world: SimWorld
var _out: String = "/tmp/world_shots"
var _only: PackedStringArray = PackedStringArray()


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	var width: int = int(args[1]) if args.size() > 1 else 1280
	if args.size() > 2:
		_only = args[2].split(",", false)
	DirAccess.make_dir_recursive_absolute(_out)
	_vp = SubViewport.new()
	_vp.size = Vector2i(width, width * 9 / 16)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	_vp.add_child(_main)
	for i: int in range(10):
		await process_frame
	_world = ShowcaseBuilder.build_showcase_world()
	_main.call("bind_world", _world)
	_main.set("_sim_speed", 0)
	(_main.get_node("MainMenu") as MainMenu).close()
	(_main.get_node("DayNightController") as DayNightController).cycle_enabled = false
	await _frames(8)
	var cam: CameraRig = _main.get_node("CameraRig") as CameraRig
	var mid: Vector3 = _world.terrain.tile_to_world(_world.width / 2, _world.height / 2)
	var host: WorldHost = _main.get("world_host") as WorldHost
	var w: WeatherSystem = _world.wide.weather

	if _want("clear"):
		cam.look_at_point(mid, 190.0)
		await _frames(30)
		_shot("01_clear")
	if _want("rain"):
		w.state = WeatherSystem.State.RAIN
		w.wetness = 1.0
		await _frames(50)
		_shot("02_rain")
		cam.look_at_point(mid, 90.0)
		await _frames(40)
		_shot("02b_rain_street")
	if _want("storm"):
		w.state = WeatherSystem.State.STORM
		cam.look_at_point(mid, 220.0)
		await _frames(50)
		_shot("03_storm")
		cam.look_at_point(mid, 40.0)
		await _frames(50)
		_shot("03b_storm_closest")
		cam.look_at_point(mid, 850.0)
		await _frames(60)
		_shot("03c_storm_far")
	if _want("fog"):
		w.state = WeatherSystem.State.FOG
		w.wetness = 0.2
		await _frames(60)
		_shot("04_fog")
	if _want("snow"):
		w.state = WeatherSystem.State.SNOW
		w.snow_cover = 1.0
		w.wetness = 0.0
		cam.look_at_point(mid, 140.0)
		await _frames(60)
		_shot("05_snow")
	if _want("autumn"):
		w.state = WeatherSystem.State.CLEAR
		w.snow_cover = 0.0
		_world.month_count = 9
		_world.tick_count = 9 * 30 + 15
		cam.look_at_point(mid, 170.0)
		await _frames(70)
		_shot("06_autumn")
		_world.month_count = 4
		_world.tick_count = 4 * 30 + 15
	if _want("tornado"):
		w.state = WeatherSystem.State.CLOUDY
		var d: DisasterSystem = _world.wide.disasters
		d.frequency = 1
		d.schedule(_world, "tornado", Vector2i(_world.width / 2, _world.height / 2))
		_world.tick(4)
		_world.tick(2)
		cam.look_at_point(mid, 300.0)
		await _frames(40)
		_shot("07_tornado")
		_world.tick(10)
		await _frames(20)
		_shot("07b_after_tornado")
		d.events.clear()
	if _want("meteor"):
		var d2: DisasterSystem = _world.wide.disasters
		d2.schedule(_world, "meteor", Vector2i(_world.width / 2 + 10, _world.height / 2))
		_world.tick(3)
		await _frames(25)
		_shot("08_meteor_falling")
		await _frames(60)
		_shot("08b_crater")
		d2.events.clear()
	if _want("quake"):
		var d4: DisasterSystem = _world.wide.disasters
		d4.frequency = 1
		d4.schedule(_world, "earthquake", Vector2i(_world.width / 2, _world.height / 2))
		_world.tick(4)
		cam.look_at_point(mid, 220.0)
		await _frames(6)
		_shot("10_quake_shaking")
		await _frames(90)
		_shot("10b_quake_after")
		d4.events.clear()
	if _want("flood"):
		var d3: DisasterSystem = _world.wide.disasters
		d3.schedule(_world, "flood")
		_world.tick(4)
		cam.look_at_point(mid, 380.0)
		await _frames(40)
		_shot("09_flood")
		cam.look_at_point(mid, 150.0)
		await _frames(30)
		_shot("09b_flood_close")
		d3.events.clear()
		d3.flood_level = 0.0
		d3.flood_tiles = PackedInt32Array()
	if _want("districts"):
		var ds: DistrictsSystem = _world.wide.districts
		var a: int = ds.create("Old Town")
		var b: int = ds.create("Harbour Quarter")
		ds.paint(Rect2i(_world.width / 2 - 20, _world.height / 2 - 14, 24, 24), a)
		ds.paint(Rect2i(_world.width / 2 + 6, _world.height / 2 - 10, 20, 18), b)
		ds.set_style(a, "classic")
		(_main.get("world_host") as WorldHost).district_view.set_overlay(true)
		cam.look_at_point(mid, 300.0)
		await _frames(40)
		_shot("10_districts")
	if _want("terrain"):
		var res: Dictionary = TerrainTools.apply(_world, TerrainTools.Tool.LAKE, Vector2i(_world.width / 2 - 40, _world.height / 2 + 30), 5)
		var res2: Dictionary = TerrainTools.apply(_world, TerrainTools.Tool.RAISE, Vector2i(_world.width / 2 + 40, _world.height / 2 + 30), 5)
		TerrainTools.apply(_world, TerrainTools.Tool.RAISE, Vector2i(_world.width / 2 + 40, _world.height / 2 + 30), 5)
		TerrainTools.apply(_world, TerrainTools.Tool.FOREST, Vector2i(_world.width / 2 - 10, _world.height / 2 + 45), 6)
		print("terrain tools: ", res["ok"], " ", res["reason"], " ", res2["ok"])
		cam.look_at_point(_world.terrain.tile_to_world(_world.width / 2, _world.height / 2 + 36), 260.0)
		await _frames(50)
		_shot("11_terrain")
	if _want("resources"):
		var dep: ResourceSystem = _world.deposits
		dep.richness = {"coal": 3, "oil": 3, "ore": 3, "farmland": 3}
		var pad: Vector2i = Vector2i(_world.width / 2 - 38, _world.height / 2 - 30)
		for k: String in ResourceSystem.KINDS:
			dep.paint(k, pad, 0, 0.0)
		dep.paint("coal", pad, 7, 150.0)
		dep.paint("oil", pad + Vector2i(22, 3), 6, 140.0)
		dep.paint("ore", pad + Vector2i(8, 20), 6, 150.0)
		_world.funds = 900000
		var placed: Array[String] = []
		for entry: Array in [["coal_mine", pad - Vector2i(1, 1)], ["oil_well", pad + Vector2i(21, 2)], ["ore_mine", pad + Vector2i(7, 19)], ["farm_estate", pad + Vector2i(-14, 6)]]:
			var at: Vector2i = entry[1] as Vector2i
			var kind_of: String = str(_world.utilities.get_def(str(entry[0])).get("resource", ""))
			dep.paint(kind_of, at + Vector2i(1, 1), 4, 150.0)
			placed.append("%s=%s" % [entry[0], _world.command_bus.place_service(at, str(entry[0]))])
		print("mines: ", placed)
		_world.wide.resources.settle_month(_world)
		host.resource_view.forced_on = true
		cam.look_at_point(_world.terrain.tile_to_world(pad.x + 12, pad.y + 10), 120.0)
		await _frames(60)
		_shot("14_resources_overlay")
		host.resource_view.forced_on = false
		await _frames(30)
		_shot("14b_resources_mines")
		var spots: Array = [["coal", pad - Vector2i(1, 1)], ["oil", pad + Vector2i(21, 2)], ["farm", pad + Vector2i(-14, 6)]]
		for sp: Array in spots:
			var spot_tile: Vector2i = sp[1] as Vector2i
			cam.look_at_point(_world.terrain.tile_to_world(spot_tile.x + 1, spot_tile.y + 1), 34.0)
			await _frames(25)
			_shot("14d_close_%s" % sp[0])
		var rpanel: WorldPanel = host.panel
		rpanel.toggle()
		rpanel._tabs.current_tab = WorldPanel.TABS.find("Resources")
		await _frames(10)
		_shot("14c_resources_tab")
		rpanel.close()
	if _want("ui"):
		var panel: WorldPanel = host.panel
		panel.toggle()
		for tab: int in range(WorldPanel.TABS.size()):
			panel._tabs.current_tab = tab
			await _frames(6)
			_shot("12_panel_%s" % WorldPanel.TABS[tab].to_lower())
		panel.close()
	if _want("plot"):
		# A fresh city on a medium plot, cut from the region's one landscape.
		var reg: RegionMap = host.region
		if reg.plots.is_empty():
			reg.generate(1)
		var mid_plot: int = 0
		for pl: Dictionary in reg.plots:
			if int(pl["class"]) == 1 and not reg.neighbours_of(int(pl["id"])).is_empty():
				mid_plot = int(pl["id"])
				break
		var dims: Vector2i = reg.plot_dims(mid_plot)
		var fresh: SimWorld = SimWorld.new(3, dims.x, dims.y)
		RegionLand.new(1).apply(fresh, reg.plot_origin(mid_plot))
		fresh.wide.land_from_region = true
		fresh.wide.region_seed = 1
		fresh.wide.plot_id = mid_plot
		_main.call("bind_world", fresh)
		await _frames(10)
		cam.look_at_point(fresh.terrain.tile_to_world(dims.x / 2, dims.y / 2), 700.0)
		await _frames(60)
		_shot("15_medium_plot")
		var look_at: Vector2i = Vector2i(dims.x - 20, dims.y / 2)
		for nb: Dictionary in reg.neighbours_of(mid_plot):
			if int(nb["pop"]) >= 300:
				match str(nb["side"]):
					"east": look_at = Vector2i(dims.x - 20, dims.y / 2)
					"west": look_at = Vector2i(20, dims.y / 2)
					"north": look_at = Vector2i(dims.x / 2, 20)
					"south": look_at = Vector2i(dims.x / 2, dims.y - 20)
				break
		cam.look_at_point(fresh.terrain.tile_to_world(look_at.x, look_at.y), 1400.0)
		await _frames(40)
		_shot("16_plot_edge")
	if _want("region"):
		host.open_region()
		await _frames(10)
		_shot("13_region")
	quit()


func _want(shot: String) -> bool:
	return _only.is_empty() or _only.has(shot)


func _frames(n: int) -> void:
	for i: int in range(n):
		await process_frame


func _shot(name: String) -> void:
	_vp.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("shot ", name)
