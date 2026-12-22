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
	if _want("ui"):
		var panel: WorldPanel = host.panel
		panel.toggle()
		for tab: int in range(WorldPanel.TABS.size()):
			panel._tabs.current_tab = tab
			await _frames(6)
			_shot("12_panel_%s" % WorldPanel.TABS[tab].to_lower())
		panel.close()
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
