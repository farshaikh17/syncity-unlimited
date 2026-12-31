extends SceneTree
## Pictures of the road and transit work, taken in a small test city with the real renderer.
## Run: godot --path . --script res://tools/capture_roads.gd -- <folder name> [width] [shot names, or all]

const FRAMES_PER_SHOT: int = 12

var _folder: String = "roads"
var _width: int = 1600
var _only: PackedStringArray = PackedStringArray()
var _vp: SubViewport
var _main: Node3D
var _world: SimWorld
var _cam_rig: CameraRig
var _day_night: DayNightController


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_folder = args[0]
	if args.size() > 1:
		_width = clampi(int(args[1]), 320, 3840)
	if args.size() > 2 and args[2] != "all":
		_only = args[2].split(",", false)
	call_deferred("_run")


func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(_width, _width * 9 / 16)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	_vp.add_child(_main)
	await _wait(3)
	_world = _build_world()
	var gs: GameSettings = GameSettings.new()
	gs.apply_preset(GameSettings.QualityPreset.MEDIUM)
	gs.auto_performance = false
	_main.set("settings", gs)
	_main.call("bind_world", _world)
	_cam_rig = _main.get_node("CameraRig") as CameraRig
	_day_night = _main.get_node("DayNightController") as DayNightController
	_day_night.cycle_enabled = false
	_main.set("_sim_speed", 0)
	_cam_rig.edge_pan_enabled = false
	await _wait(6)
	var ts: float = _world.terrain.tile_size
	var shots: Array[Dictionary] = [
		{"name": "overview", "at": Vector2(48, 44), "dist": 520.0, "yaw": -30.0, "pitch": 52.0, "ui": false},
		{"name": "curves", "at": Vector2(24, 52), "dist": 150.0, "yaw": -25.0, "pitch": 55.0, "ui": false},
		{"name": "roundabout", "at": Vector2(46, 44), "dist": 90.0, "yaw": -20.0, "pitch": 50.0, "ui": false},
		{"name": "oneway", "at": Vector2(60, 70), "dist": 70.0, "yaw": -15.0, "pitch": 55.0, "ui": false},
		{"name": "bridge", "at": Vector2(73, 38), "dist": 110.0, "yaw": 35.0, "pitch": 32.0, "ui": false},
		{"name": "bridge_close", "at": Vector2(73, 38), "dist": 48.0, "yaw": 30.0, "pitch": 24.0, "ui": false},
		{"name": "trumpet", "at": Vector2(12, 70), "dist": 95.0, "yaw": 25.0, "pitch": 45.0, "ui": false},
		{"name": "cloverleaf", "at": Vector2(84, 61), "dist": 110.0, "yaw": 25.0, "pitch": 45.0, "ui": false},
		{"name": "interchange", "at": Vector2(58, 86), "dist": 85.0, "yaw": 25.0, "pitch": 38.0, "ui": false},
		{"name": "overpass", "at": Vector2(40, 84), "dist": 70.0, "yaw": 25.0, "pitch": 30.0, "ui": false},
		{"name": "vehicle", "at": Vector2(46, 44), "dist": 90.0, "yaw": -20.0, "pitch": 50.0, "ui": false, "vehicle": true},
		{"name": "highway", "at": Vector2(40, 18), "dist": 110.0, "yaw": -25.0, "pitch": 40.0, "ui": false},
		{"name": "tunnel", "at": Vector2(14, 76), "dist": 120.0, "yaw": -40.0, "pitch": 30.0, "ui": false},
		{"name": "transit_bus", "at": Vector2(30, 33), "dist": 90.0, "yaw": -30.0, "pitch": 42.0, "ui": false},
		{"name": "transit_all", "at": Vector2(48, 50), "dist": 640.0, "yaw": -35.0, "pitch": 50.0, "ui": false},
		{"name": "airport", "at": Vector2(9, 86), "dist": 110.0, "yaw": -25.0, "pitch": 38.0, "ui": false},
		{"name": "seaport", "at": Vector2(82, 88), "dist": 90.0, "yaw": 25.0, "pitch": 38.0, "ui": false},
		{"name": "ui_roads", "at": Vector2(46, 44), "dist": 260.0, "yaw": -30.0, "pitch": 48.0, "ui": true, "category": "roads"},
		{"name": "ui_transit", "at": Vector2(46, 44), "dist": 260.0, "yaw": -30.0, "pitch": 48.0, "ui": true, "category": "transit", "panel": true},
	]
	var out_dir: String = ProjectSettings.globalize_path("res://captures/%s" % _folder)
	DirAccess.make_dir_recursive_absolute(out_dir)
	for shot: Dictionary in shots:
		if not _only.is_empty() and not _only.has(str(shot["name"])):
			continue
		var at: Vector2 = shot["at"] as Vector2
		_cam_rig.position = Vector3(at.x * ts, 3.0, at.y * ts)
		_cam_rig._zoom_distance = float(shot["dist"])
		_cam_rig._yaw_rad = deg_to_rad(float(shot["yaw"]))
		_cam_rig._pitch_rad = deg_to_rad(float(shot["pitch"]))
		_cam_rig._apply_transform()
		_day_night.apply_time(0.5)
		var ui: bool = bool(shot["ui"])
		for child_name: String in ["TopBar", "BottomToolbar", "InfoViewBar", "TransitPanel", "GuidePanel", "Notices", "ToolHint"]:
			var cl: CanvasLayer = _main.get_node_or_null(child_name) as CanvasLayer
			if cl != null:
				cl.visible = ui and child_name != "GuidePanel"
		if ui:
			var tb: BottomToolbar = _main.get_node("BottomToolbar") as BottomToolbar
			tb.open_category(str(shot.get("category", "roads")))
			if bool(shot.get("panel", false)):
				(_main.get_node("TransitPanel") as TransitPanel).toggle_visible()
		await _wait(FRAMES_PER_SHOT)
		if bool(shot.get("vehicle", false)):
			var vp_panel: VehiclePanel = _main.get("vehicle_panel") as VehiclePanel
			var cs: CarSampler = _main.get_node("CarSampler") as CarSampler
			if cs.get_car_count() == 0:
				var pts: PackedVector3Array = PackedVector3Array()
				var trip: Array[Vector2i] = []
				for x: int in range(30, 60):
					pts.append(Vector3((float(x) + 0.5) * ts, 2.4, 44.5 * ts))
					trip.append(Vector2i(x, 44))
				cs.populate_synthetic(6, pts)
				cs._routes[0]["tiles"] = trip
			if vp_panel != null and cs.get_car_count() > 0:
				vp_panel.show_vehicle(0)
				vp_panel.visible = true
		await _wait(4)
		var img: Image = _vp.get_texture().get_image()
		img.save_png(out_dir.path_join(str(shot["name"]) + ".png"))
		print("[CAPTURE] ", shot["name"])
		if ui and bool(shot.get("panel", false)):
			(_main.get_node("TransitPanel") as TransitPanel).toggle_visible()
	quit(0)


func _wait(frames: int) -> void:
	for _i: int in range(frames):
		await process_frame


func _build_world() -> SimWorld:
	var w: SimWorld = SimWorld.new(11, 96, 96)
	w.milestones.unlock_all()
	w.terrain.heights.fill(2.0)
	w.funds = 50000000
	# A river down the east side, and a hill in the south-west.
	for x: int in range(70, 76):
		for y: int in range(0, 97):
			w.terrain.set_corner_height(x, y, -8.0)
	for x: int in range(6, 24):
		for y: int in range(68, 86):
			var d: float = Vector2(x - 14, y - 77).length()
			w.terrain.set_corner_height(x, y, maxf(2.0, 26.0 - d * 2.4))
	var bus: CommandBus = w.command_bus
	# Highway across the north with two interchanges.
	bus.place_shaped_road(Vector2i(4, 18), Vector2i(66, 18), "highway", "straight")
	bus.place_shaped_road(Vector2i(30, 19), Vector2i(30, 44), "avenue", "straight")
	bus.place_shaped_road(Vector2i(60, 19), Vector2i(60, 44), "avenue", "straight")
	bus.place_ramp(Vector2i(30, 18))
	bus.place_ramp(Vector2i(60, 18))
	# Main street with a roundabout in the middle.
	bus.place_shaped_road(Vector2i(8, 44), Vector2i(66, 44), "road", "straight")
	bus.place_roundabout(Vector2i(46, 44), 3, "road")
	bus.place_shaped_road(Vector2i(46, 28), Vector2i(46, 40), "road", "straight")
	bus.place_shaped_road(Vector2i(46, 48), Vector2i(46, 62), "road", "straight")
	# Curved streets in the west.
	bus.place_shaped_road(Vector2i(8, 44), Vector2i(26, 60), "street", "curve")
	bus.place_shaped_road(Vector2i(26, 60), Vector2i(10, 54), "street", "curve_flip")
	bus.place_shaped_road(Vector2i(8, 44), Vector2i(20, 30), "street", "free")
	# One-way pair in the south.
	bus.place_shaped_road(Vector2i(46, 62), Vector2i(66, 62), "street", "straight", true)
	bus.place_shaped_road(Vector2i(66, 66), Vector2i(46, 66), "street", "straight", true)
	bus.place_shaped_road(Vector2i(46, 62), Vector2i(46, 66), "street", "straight")
	bus.place_shaped_road(Vector2i(66, 62), Vector2i(66, 66), "street", "straight")
	# A bridge over the river and a tunnel under the hill.
	# BRIDGE_STYLE=<type> in the environment draws this bridge in another type (see data/bridge_models.json); the default is the road class's look.
	var bridge_style: String = OS.get_environment("BRIDGE_STYLE") if not OS.get_environment("BRIDGE_STYLE").is_empty() else "beam"
	bus.place_shaped_road(Vector2i(66, 38), Vector2i(80, 38), "road", "straight", false, "bridge", Vector2i(-1, -1), false, bridge_style)
	bus.place_shaped_road(Vector2i(2, 77), Vector2i(26, 77), "road", "straight", false, "tunnel")
	# A highway flying over a street.
	bus.place_shaped_road(Vector2i(30, 88), Vector2i(50, 88), "street", "straight")
	bus.place_shaped_road(Vector2i(40, 80), Vector2i(40, 95), "street", "straight")
	bus.place_shaped_road(Vector2i(32, 84), Vector2i(48, 84), "highway", "straight", false, "bridge")
	# A diamond interchange.
	bus.place_shaped_road(Vector2i(58, 76), Vector2i(58, 95), "road", "straight")
	bus.place_interchange(Vector2i(58, 86), 0)
	# A cloverleaf.
	bus.place_shaped_road(Vector2i(84, 50), Vector2i(84, 72), "road", "straight")
	bus.place_interchange(Vector2i(84, 61), 0, "cloverleaf")
	# A trumpet at the end of a highway.
	bus.place_shaped_road(Vector2i(12, 50), Vector2i(12, 66), "highway", "straight")
	bus.place_interchange(Vector2i(12, 66), 0, "trumpet")
	# Homes and shops beside the roads.
	for rect: Rect2i in [Rect2i(32, 40, 12, 3), Rect2i(50, 40, 10, 3), Rect2i(32, 46, 12, 3), Rect2i(50, 46, 10, 3)]:
		w.command_bus.zone_area(rect, Zones.Type.RESIDENTIAL_LOW)
	w.command_bus.zone_area(Rect2i(32, 22, 6, 12), Zones.Type.COMMERCIAL_LOW)
	w.command_bus.zone_area(Rect2i(62, 22, 6, 12), Zones.Type.INDUSTRIAL_LOW)
	w.command_bus.place_service(Vector2i(4, 22), "wind_turbine")
	w.tick(100)
	# Transit.
	bus.build_transit_line("bus", [Vector2i(12, 44), Vector2i(30, 44), Vector2i(46, 36), Vector2i(60, 44)], 4, "Main Street Bus")
	bus.build_transit_line("tram", [Vector2i(30, 22), Vector2i(30, 40)], 2)
	bus.build_transit_line("metro", [Vector2i(34, 52), Vector2i(58, 52)], 2)
	bus.build_transit_line("train", [Vector2i(10, 8), Vector2i(60, 8)], 2)
	bus.build_transit_line("ferry", [Vector2i(69, 55), Vector2i(76, 55)], 1)
	w.tick(35)
	w.milestones.enforce_unlocks = false
	print("airport ", w.command_bus.place_service(Vector2i(6, 84), "airport"), " seaport ", w.command_bus.place_service(Vector2i(80, 86), "seaport"))
	return w
