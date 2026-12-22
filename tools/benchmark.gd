extends SceneTree
## Measures real frame rate on this computer for every quality preset at 1920x1080.
## Run: godot --path . --script res://tools/benchmark.gd -- [seconds per shot] [comma-separated presets]
## Results are printed and saved to captures/benchmark/benchmark.json and .txt.

const PRESET_NAMES: Array[String] = ["low", "medium", "high", "ultra"]

var _seconds: float = 4.0
var _presets: Array[String] = PRESET_NAMES.duplicate()
var _main: Node3D
var _lines: PackedStringArray = PackedStringArray()


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].is_valid_float():
		_seconds = clampf(float(args[0]), 0.1, 60.0)
	if args.size() > 1:
		_presets.assign(Array(args[1].split(",", false)).filter(func(n: String) -> bool: return PRESET_NAMES.has(n)))
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# A normal window, so it is clear that a test is running and the player can close it. The picture is always drawn at 1920x1080.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_title("Syncity speed test. The view changes by itself. Please wait about 2 minutes")
	root.size = Vector2i(1920, 1080)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_main)
	await process_frame
	var world: SimWorld = ShowcaseBuilder.build_showcase_world()
	var settings: GameSettings = GameSettings.new()
	settings.auto_performance = false
	_main.set("settings", settings)
	_main.call("bind_world", world)
	_main.set("_sim_speed", 0)
	var rig: CameraRig = _main.get_node("CameraRig") as CameraRig
	var day_night: DayNightController = _main.get_node("DayNightController") as DayNightController
	rig.edge_pan_enabled = false
	day_night.cycle_enabled = false

	var ts: float = world.terrain.tile_size
	var shots: Array[Dictionary] = [
		{"name": "street", "focus": Vector3(84.0 * ts, 2.5, 58.0 * ts), "dist": 25.0, "yaw": -28.0, "pitch": 18.0, "time": 0.50},
		{"name": "suburb", "focus": Vector3(82.0 * ts, 2.5, 62.0 * ts), "dist": 120.0, "yaw": -35.0, "pitch": 40.0, "time": 0.40},
		{"name": "downtown", "focus": Vector3(68.0 * ts, 4.0, 62.0 * ts), "dist": 250.0, "yaw": 38.0, "pitch": 34.0, "time": 0.60},
		{"name": "overview", "focus": Vector3(64.0 * ts, 2.0, 64.0 * ts), "dist": 900.0, "yaw": -30.0, "pitch": 48.0, "time": 0.46},
		{"name": "night", "focus": Vector3(68.0 * ts, 3.0, 62.0 * ts), "dist": 60.0, "yaw": -22.0, "pitch": 22.0, "time": 0.04},
	]
	var report: Dictionary = {
		"gpu": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"window": "%dx%d" % [root.size.x, root.size.y],
		"presets": {},
	}
	_say("GPU: %s   renderer: %s   window: %s" % [report["gpu"], report["renderer"], report["window"]])
	_say("%-8s %-10s %8s %8s %8s %10s" % ["preset", "view", "fps", "1% low", "draws", "triangles"])
	for preset_name: String in _presets:
		settings.apply_preset(PRESET_NAMES.find(preset_name) as GameSettings.QualityPreset)
		_main.call("_apply_settings", settings)
		day_night.cycle_enabled = false
		var rows: Dictionary = {}
		for shot: Dictionary in shots:
			rig.position = shot["focus"] as Vector3
			rig._zoom_distance = float(shot["dist"])
			rig._yaw_rad = deg_to_rad(float(shot["yaw"]))
			rig._pitch_rad = deg_to_rad(float(shot["pitch"]))
			rig._apply_transform()
			day_night.apply_time(float(shot["time"]))
			await _collect(_seconds * 0.5)
			var row: Dictionary = _summarise(await _collect(_seconds))
			rows[shot["name"]] = row
			(report["presets"] as Dictionary)[preset_name] = rows
			_say("%-8s %-10s %8.1f %8.1f %8d %10d" % [preset_name, shot["name"], row["fps"], row["low1"], row["draws"], row["triangles"]])
			_save(report)
	quit(0)


## Called after every view, so closing the window early still leaves usable numbers.
func _save(report: Dictionary) -> void:
	var dir: String = ProjectSettings.globalize_path("res://captures/benchmark")
	DirAccess.make_dir_recursive_absolute(dir)
	var json: FileAccess = FileAccess.open(dir.path_join("benchmark.json"), FileAccess.WRITE)
	json.store_string(JSON.stringify(report, "  "))
	var txt: FileAccess = FileAccess.open(dir.path_join("benchmark.txt"), FileAccess.WRITE)
	txt.store_string("\n".join(_lines) + "\n")


func _say(line: String) -> void:
	_lines.append(line)
	print(line)


func _collect(seconds: float) -> Array[float]:
	var out: Array[float] = []
	var start: int = Time.get_ticks_usec()
	var prev: int = start
	while float(prev - start) < seconds * 1000000.0 or out.is_empty():
		await process_frame
		var now: int = Time.get_ticks_usec()
		out.append(float(now - prev) / 1000.0)
		prev = now
	return out


func _summarise(frame_ms: Array[float]) -> Dictionary:
	frame_ms.sort()
	var total: float = 0.0
	for ms: float in frame_ms:
		total += ms
	# 1% low is the average of the slowest hundredth of the frames.
	var slow_count: int = maxi(1, frame_ms.size() / 100)
	var slow: float = 0.0
	for i: int in range(slow_count):
		slow += frame_ms[frame_ms.size() - 1 - i]
	return {
		"fps": 1000.0 * float(frame_ms.size()) / total,
		"low1": 1000.0 * float(slow_count) / slow,
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"triangles": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
	}
