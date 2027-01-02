extends SceneTree
## Pictures of a giant project at every stage, near, middle and far, by day and by night, with the real renderer.
## godot --path . --script res://tools/mega_pictures.gd -- <project id> <folder> [width]
## Needs a display: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot ...

const FRAMES: int = 14

var _project: String = "skyspire_mega"
var _folder: String = "mega"
var _width: int = 1280
var _vp: SubViewport
var _main: Node3D
var _world: SimWorld
var _rig: CameraRig
var _day_night: DayNightController


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_project = args[0]
	if args.size() > 1:
		_folder = args[1]
	if args.size() > 2:
		_width = clampi(int(args[2]), 320, 3840)
	call_deferred("_run")


func _wait(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(_width, _width * 9 / 16)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	_vp.add_child(_main)
	await _wait(3)
	_world = SimWorld.new(11, 96, 96)
	_world.milestones.unlock_all()
	_world.terrain.heights.fill(2.0)
	_world.funds = 500000000
	_world.command_bus.place_shaped_road(Vector2i(4, 40), Vector2i(86, 40), "road", "straight")
	var at: Vector2i = Vector2i(40, 30)
	MegaProjects.instant_build = true
	_world.services.place_service(at, _project, _world)
	MegaProjects.instant_build = false
	var site: Dictionary = MegaProjects.site(_world, _project)
	var gs: GameSettings = GameSettings.new()
	gs.apply_preset(GameSettings.QualityPreset.MEDIUM)
	gs.auto_performance = false
	_main.set("settings", gs)
	_main.call("bind_world", _world)
	_rig = _main.get_node("CameraRig") as CameraRig
	_day_night = _main.get_node("DayNightController") as DayNightController
	_day_night.cycle_enabled = false
	_main.set("_sim_speed", 0)
	_rig.edge_pan_enabled = false
	for child_name: String in ["TopBar", "BottomToolbar", "InfoViewBar", "TransitPanel", "GuidePanel", "Notices", "ToolHint"]:
		var cl: CanvasLayer = _main.get_node_or_null(child_name) as CanvasLayer
		if cl != null:
			cl.visible = false
	var out_dir: String = ProjectSettings.globalize_path("res://captures/%s" % _folder)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var list: Array = MegaProjects.stages(_world, _project)
	var ts: float = _world.terrain.tile_size
	var size: Vector2i = site["size"] as Vector2i
	var centre: Vector2 = Vector2(float(at.x) + float(size.x) * 0.5, float(at.y) + float(size.y) * 0.5) * ts
	for stage: int in range(list.size() + 1):
		site["stage"] = stage
		if stage >= list.size():
			site.erase("unfinished")
		_world.services.dirty = true
		_world.services_changed.emit()
		var tall: float = 1.0
		if stage >= 1:
			var mid_id: String = str((_world.services.get_def(_project).get("stage_models", []) as Array)[mini(stage, list.size()) - 1])
			tall = maxf(1.0, float((OwnerModels.street_building(mid_id).get("base_size", Vector3(1, 1, 1)) as Vector3).y) / 60.0)
		for view: Array in [["near", 90.0 * tall, 0.30, 0.5], ["mid", 260.0 * tall, 0.42, 0.5], ["far", 700.0 * tall, 0.55, 0.5], ["night", 200.0 * tall, 0.35, 0.0]]:
			_rig.position = Vector3(centre.x, 3.0 + tall * 6.0, centre.y)
			_rig._zoom_distance = minf(float(view[1]), 2300.0)
			_rig._yaw_rad = deg_to_rad(-25.0)
			_rig._pitch_rad = deg_to_rad(38.0)
			_rig._apply_transform()
			_day_night.apply_time(float(view[3]))
			await _wait(FRAMES)
			var img: Image = _vp.get_texture().get_image()
			var name: String = "%s_stage%d_%s.png" % [_project, stage, str(view[0])]
			img.save_png(out_dir.path_join(name))
			print("[CAPTURE] ", name)
	quit(0)
