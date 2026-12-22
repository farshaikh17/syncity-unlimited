extends SceneTree
## Captures 10 fixed 1920x1080 showcase screenshots using the real Forward+ renderer.
## Run: godot --path . --script res://tools/capture.gd -- <task-id>

const WIDTH: int = 1920
const HEIGHT: int = 1080
const FRAMES_PER_SHOT: int = 4

var _task_id: String = "baseline"
var _out_png_dir: String = ""
var _out_jpg_dir: String = ""
var _vp: SubViewport
var _main: Node3D
var _world: SimWorld
var _cam_rig: CameraRig
var _day_night: DayNightController
var _toolbar: BottomToolbar
var _info_overlay: InfoViewOverlay


func _init() -> void:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if not user_args.is_empty():
		_task_id = user_args[0]
	_out_png_dir = ProjectSettings.globalize_path("res://captures/%s" % _task_id)
	_out_jpg_dir = ProjectSettings.globalize_path("res://docs/captures/%s" % _task_id)
	DirAccess.make_dir_recursive_absolute(_out_png_dir)
	DirAccess.make_dir_recursive_absolute(_out_jpg_dir)
	call_deferred("_run_captures")


func _run_captures() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(WIDTH, HEIGHT)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(_vp)

	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_main = scene.instantiate() as Node3D
	_vp.add_child(_main)
	await _wait_frames(3)

	_world = ShowcaseBuilder.build_showcase_world()
	_main.call("bind_world", _world)
	_cam_rig = _main.get_node("CameraRig") as CameraRig
	_day_night = _main.get_node("DayNightController") as DayNightController
	_toolbar = _main.get_node("BottomToolbar") as BottomToolbar
	_info_overlay = _main.get_node("InfoViewOverlay") as InfoViewOverlay
	_day_night.cycle_enabled = false
	_main.set("_sim_speed", 0)
	_cam_rig.edge_pan_enabled = false
	await _wait_frames(6)

	var ts: float = _world.terrain.tile_size
	var shots: Array[Dictionary] = [
		{"name": "street", "focus": Vector3(84.0 * ts, 2.5, 58.0 * ts), "dist": 25.0, "yaw": -28.0, "pitch": 18.0, "time": 0.50, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "suburb", "focus": Vector3(82.0 * ts, 2.5, 62.0 * ts), "dist": 120.0, "yaw": -35.0, "pitch": 40.0, "time": 0.36, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "suburb_noon", "focus": Vector3(82.0 * ts, 2.5, 62.0 * ts), "dist": 120.0, "yaw": -35.0, "pitch": 40.0, "time": 0.50, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "downtown", "focus": Vector3(68.0 * ts, 4.0, 62.0 * ts), "dist": 250.0, "yaw": 38.0, "pitch": 34.0, "time": 0.65, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "overview", "focus": Vector3(64.0 * ts, 2.0, 64.0 * ts), "dist": 900.0, "yaw": -30.0, "pitch": 48.0, "time": 0.46, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "waterfront", "focus": Vector3(66.0 * ts, 1.0, 84.0 * ts), "dist": 150.0, "yaw": 155.0, "pitch": 26.0, "time": 0.72, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "industry", "focus": Vector3(38.0 * ts, 2.5, 62.0 * ts), "dist": 180.0, "yaw": -125.0, "pitch": 34.0, "time": 0.56, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "night_street", "focus": Vector3(68.0 * ts, 3.0, 62.0 * ts), "dist": 60.0, "yaw": -22.0, "pitch": 22.0, "time": 0.04, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "night_overview", "focus": Vector3(64.0 * ts, 2.0, 64.0 * ts), "dist": 700.0, "yaw": -32.0, "pitch": 44.0, "time": 0.04, "ui": false, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_build", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 240.0, "yaw": -30.0, "pitch": 40.0, "time": 0.44, "ui": true, "info": InfoViewOverlay.ViewMode.NONE},
		{"name": "ui_data", "focus": Vector3(66.0 * ts, 2.5, 64.0 * ts), "dist": 320.0, "yaw": -30.0, "pitch": 48.0, "time": 0.48, "ui": true, "info": InfoViewOverlay.ViewMode.LAND_VALUE},
	]

	var report: Dictionary = {
		"task_id": _task_id,
		"gpu": RenderingServer.get_video_adapter_name(),
		"pop": _world.demand_model.pop_total,
		"jobs": _world.demand_model.jobs_c + _world.demand_model.jobs_i,
		"buildings": _world.buildings.size(),
		"shots": {},
	}

	var bench_mode: bool = OS.get_cmdline_user_args().has("--bench")
	var frames_per_bench: int = 18 if bench_mode else FRAMES_PER_SHOT
	var gs: GameSettings = GameSettings.new()
	gs.apply_preset(GameSettings.QualityPreset.HIGH)
	_main.call("_apply_settings", gs)
	_vp.msaa_3d = Viewport.MSAA_4X

	for shot: Dictionary in shots:
		_apply_shot(shot)
		await _wait_frames(3)
		var frame_ms: Array[float] = []
		var t_prev: int = Time.get_ticks_usec()
		for _f: int in range(frames_per_bench):
			await process_frame
			var t_now: int = Time.get_ticks_usec()
			frame_ms.append(float(t_now - t_prev) / 1000.0)
			t_prev = t_now
		var img: Image = _vp.get_texture().get_image()
		var shot_name: String = str(shot["name"])
		var png_path: String = _out_png_dir.path_join(shot_name + ".png")
		img.save_png(png_path)
		if shot_name != "suburb_noon":
			img.save_jpg(_out_jpg_dir.path_join(shot_name + ".jpg"), 0.88)
		var stats: Dictionary = _measure_exposure(img)
		var sorted_ms: Array[float] = frame_ms.duplicate()
		sorted_ms.sort()
		var sum_ms: float = 0.0
		for v: float in sorted_ms:
			sum_ms += v
		var avg_ms: float = sum_ms / float(maxi(1, sorted_ms.size()))
		var p99_ms: float = sorted_ms[mini(sorted_ms.size() - 1, maxi(0, int(ceil(float(sorted_ms.size()) * 0.99)) - 1))]
		var avg_fps: float = 1000.0 / maxf(0.01, avg_ms)
		var low1_fps: float = 1000.0 / maxf(0.01, p99_ms)
		var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		stats["avg_fps"] = avg_fps
		stats["low1_fps"] = low1_fps
		stats["draw_calls"] = draw_calls
		stats["triangles"] = prims
		(report["shots"] as Dictionary)[shot_name] = stats
		var g_arr: Array = stats["grass_avg_rgb"] as Array
		var extra: String = ""
		if shot_name == "suburb_noon":
			var g_ok: bool = int(g_arr[0]) >= 85 and int(g_arr[0]) <= 125 and int(g_arr[1]) >= 105 and int(g_arr[1]) <= 145 and int(g_arr[2]) >= 50 and int(g_arr[2]) <= 85
			var a_ok: bool = float(stats["asphalt_avg_luma"]) >= 60.0 and float(stats["asphalt_avg_luma"]) <= 100.0
			var w_ok: bool = float(stats["white_pct"]) < 1.0
			var s_ok: bool = float(stats["luma_p5"]) > 15.0
			extra = " | CHECKS grass=%s asphalt=%s white=%s shadow=%s" % [str(g_ok), str(a_ok), str(w_ok), str(s_ok)]
		print("[CAPTURE] %s | fps=%.1f (1%%low=%.1f) | dc=%d | tris=%d | white%%=%.2f | p5=%.1f | p99=%.1f | grass_avg=%s | asphalt=%.1f%s" % [
			shot_name, avg_fps, low1_fps, draw_calls, prims,
			float(stats["white_pct"]),
			float(stats["luma_p5"]),
			float(stats["luma_p99"]),
			str(g_arr),
			float(stats["asphalt_avg_luma"]),
			extra,
		])

	var f_doc: FileAccess = FileAccess.open(_out_jpg_dir.path_join("perf_report.json"), FileAccess.WRITE)
	if f_doc != null:
		f_doc.store_string(JSON.stringify(report, "  "))

	var f: FileAccess = FileAccess.open(_out_png_dir.path_join("metrics.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
	print("[CAPTURE] Complete: %s (pop=%d, jobs=%d, blds=%d, gpu=%s)" % [
		_out_png_dir, int(report["pop"]), int(report["jobs"]), int(report["buildings"]), str(report["gpu"])
	])
	quit(0)


func _apply_shot(shot: Dictionary) -> void:
	_cam_rig.position = shot["focus"] as Vector3
	_cam_rig._zoom_distance = float(shot["dist"])
	_cam_rig._yaw_rad = deg_to_rad(float(shot["yaw"]))
	_cam_rig._pitch_rad = deg_to_rad(float(shot["pitch"]))
	_cam_rig._apply_transform()
	_day_night.set_overcast(0.82 if str(shot["name"]) == "industry" else 0.0)
	_day_night.apply_time(float(shot["time"]))
	_day_night._update_shadow_distance()
	var show_ui: bool = bool(shot["ui"])
	for child_name: String in ["TopBar", "BottomToolbar", "InfoViewBar", "BudgetPanel", "BuildingInfoPanel"]:
		var cl: CanvasLayer = _main.get_node_or_null(child_name) as CanvasLayer
		if cl != null:
			cl.visible = show_ui and (child_name != "BudgetPanel" and child_name != "BuildingInfoPanel")
	_info_overlay.set_mode(int(shot["info"]) as InfoViewOverlay.ViewMode)
	var tc: ToolController = _main.get_node_or_null("ToolController") as ToolController
	if tc != null:
		tc.tool_state.set_mode(ToolState.Mode.ZONE if str(shot["name"]) == "ui_build" else ToolState.Mode.NONE)
	_main.call("_sync_zone_overlay_visibility")


func _measure_exposure(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var step: int = 4
	var hist: PackedInt32Array = PackedInt32Array()
	hist.resize(256)
	hist.fill(0)
	var total: int = 0
	var white_count: int = 0
	var grass_sum: Vector3 = Vector3.ZERO
	var grass_n: int = 0
	var asphalt_sum: float = 0.0
	var asphalt_n: int = 0
	for y: int in range(0, h, step):
		for x: int in range(0, w, step):
			var c: Color = img.get_pixel(x, y)
			var r: int = clampi(roundi(c.r * 255.0), 0, 255)
			var g: int = clampi(roundi(c.g * 255.0), 0, 255)
			var b: int = clampi(roundi(c.b * 255.0), 0, 255)
			var luma: int = clampi(roundi(0.2126 * float(r) + 0.7152 * float(g) + 0.0722 * float(b)), 0, 255)
			hist[luma] += 1
			total += 1
			if r >= 253 and g >= 253 and b >= 253:
				white_count += 1
			if g > r + 8 and g > b + 12 and g > 50 and g < 220 and y > h / 4:
				grass_sum += Vector3(float(r), float(g), float(b))
				grass_n += 1
			var spread: int = maxi(r, maxi(g, b)) - mini(r, mini(g, b))
			if spread <= 18 and luma >= 35 and luma <= 130 and y > h / 3:
				asphalt_sum += float(luma)
				asphalt_n += 1
	var p5: int = _hist_percentile(hist, total, 0.05)
	var p99: int = _hist_percentile(hist, total, 0.99)
	var grass_rgb: Array[int] = [0, 0, 0]
	if grass_n > 0:
		grass_rgb = [roundi(grass_sum.x / float(grass_n)), roundi(grass_sum.y / float(grass_n)), roundi(grass_sum.z / float(grass_n))]
	return {
		"white_pct": (float(white_count) * 100.0) / float(maxi(1, total)),
		"luma_p5": p5,
		"luma_p99": p99,
		"grass_avg_rgb": grass_rgb,
		"asphalt_avg_luma": (asphalt_sum / float(asphalt_n)) if asphalt_n > 0 else 0.0,
	}


func _hist_percentile(hist: PackedInt32Array, total: int, pct: float) -> int:
	var target: int = roundi(float(total) * pct)
	var acc: int = 0
	for i: int in range(256):
		acc += hist[i]
		if acc >= target:
			return i
	return 255


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame
