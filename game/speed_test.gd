class_name SpeedTest
extends Node
## The in-game speed test: for each picture quality it looks at the player's own city from three heights, measures the real
## frame rate, then reports and picks the best quality that stays smooth. The player's camera, settings and speed come back afterwards.

signal progress(text: String)
signal finished(results: Dictionary, best: int)

const PRESETS: Array[String] = ["Low", "Medium", "High", "Very high"]
const VIEWS: Array[Dictionary] = [
	{"name": "street", "dist": 40.0, "yaw": -28.0, "pitch": 28.0},
	{"name": "neighbourhood", "dist": 140.0, "yaw": -35.0, "pitch": 40.0},
	{"name": "whole city", "dist": 520.0, "yaw": 38.0, "pitch": 46.0},
]
const GOOD_FPS: float = 30.0 ## the average a quality must keep in every view
const GOOD_LOW: float = 20.0 ## and the slowest hundredth of frames must not drop below this
const WARMUP: float = 0.6
const SECONDS: float = 1.6

var running: bool = false
var cancelled: bool = false
var results: Dictionary = {}
var best: int = 0


## Average frame rate and the "1% low" (the average of the slowest hundredth of frames), from frame times in milliseconds.
static func summarise(frame_ms: Array[float]) -> Dictionary:
	if frame_ms.is_empty():
		return {"fps": 0.0, "low1": 0.0}
	var sorted: Array[float] = frame_ms.duplicate()
	sorted.sort()
	var total: float = 0.0
	for ms: float in sorted:
		total += ms
	var slow_count: int = maxi(1, sorted.size() / 100)
	var slow: float = 0.0
	for i: int in range(slow_count):
		slow += sorted[sorted.size() - 1 - i]
	return {"fps": 1000.0 * float(sorted.size()) / maxf(total, 0.001), "low1": 1000.0 * float(slow_count) / maxf(slow, 0.001)}


## `by_preset`: preset index -> {view name -> {"fps", "low1"}}. Returns the highest quality that is smooth in every view, else Low.
static func choose(by_preset: Dictionary) -> int:
	var best_idx: int = 0
	for idx_v: Variant in by_preset.keys():
		var idx: int = int(idx_v)
		var ok: bool = true
		for row_v: Variant in (by_preset[idx_v] as Dictionary).values():
			var row: Dictionary = row_v as Dictionary
			if float(row["fps"]) < GOOD_FPS or float(row["low1"]) < GOOD_LOW:
				ok = false
		if ok and idx > best_idx:
			best_idx = idx
	return best_idx


static func slowest(by_preset: Dictionary, idx: int) -> Dictionary:
	var fps: float = INF
	var low: float = INF
	for row_v: Variant in (by_preset.get(idx, {}) as Dictionary).values():
		fps = minf(fps, float((row_v as Dictionary)["fps"]))
		low = minf(low, float((row_v as Dictionary)["low1"]))
	return {"fps": 0.0 if fps == INF else fps, "low1": 0.0 if low == INF else low}


static func report_text(gpu: String, renderer: String, window: String, buildings: int, by_preset: Dictionary, best_idx: int) -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Syncity speed test")
	lines.append("Graphics: %s (%s), window %s, %d buildings in the city" % [gpu, renderer, window, buildings])
	lines.append("%-8s %-14s %8s %8s" % ["Quality", "View", "FPS", "1% low"])
	var keys: Array = by_preset.keys()
	keys.sort()
	for idx_v: Variant in keys:
		var views: Dictionary = by_preset[idx_v] as Dictionary
		for view_name: String in views.keys():
			var row: Dictionary = views[view_name] as Dictionary
			lines.append("%-8s %-14s %8.1f %8.1f" % [PRESETS[int(idx_v)], view_name, float(row["fps"]), float(row["low1"])])
	var slow: Dictionary = slowest(by_preset, best_idx)
	if by_preset.has(best_idx) and (float(slow["fps"]) < GOOD_FPS):
		lines.append("Best choice: %s. It is below %d fps in some views, so this computer finds the city heavy." % [PRESETS[best_idx], int(GOOD_FPS)])
	else:
		lines.append("Best choice: %s (at least %.0f fps in every view)." % [PRESETS[best_idx], float(slow["fps"])])
	return "\n".join(lines)


func start(main: Node3D) -> void:
	if running:
		return
	running = true
	cancelled = false
	results = {}
	_run(main)


func cancel() -> void:
	cancelled = true


func _collect(seconds: float) -> Array[float]:
	var out: Array[float] = []
	var start_us: int = Time.get_ticks_usec()
	var prev: int = start_us
	while (float(prev - start_us) < seconds * 1000000.0 or out.is_empty()) and not cancelled:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		out.append(float(now - prev) / 1000.0)
		prev = now
	return out


func _run(main: Node3D) -> void:
	var settings: GameSettings = main.get("settings") as GameSettings
	var world: SimWorld = main.get("sim_world") as SimWorld
	var rig: CameraRig = main.get_node("CameraRig") as CameraRig
	var day_night: DayNightController = main.get_node("DayNightController") as DayNightController
	var saved_preset: int = int(settings.quality_preset)
	var saved_auto: bool = settings.auto_performance
	var saved_speed: Variant = main.get("_sim_speed")
	var saved_edge: bool = rig.edge_pan_enabled
	var saved_input: bool = rig.input_enabled
	var saved_cycle: bool = day_night.cycle_enabled
	var cam_names: Array[String] = ["position", "_zoom_distance", "_yaw_rad", "_pitch_rad", "_goal_pos", "_goal_zoom", "_goal_yaw", "_goal_pitch"]
	var cam: Dictionary = {}
	for n: String in cam_names:
		cam[n] = rig.get(n)
	var focus: Vector3 = _city_focus(world)
	main.set("_sim_speed", 0)
	settings.auto_performance = false
	rig.edge_pan_enabled = false
	rig.input_enabled = false
	day_night.cycle_enabled = false
	var total: int = PRESETS.size() * VIEWS.size()
	var done: int = 0
	for p: int in range(PRESETS.size()):
		if cancelled:
			break
		settings.apply_preset(p as GameSettings.QualityPreset)
		main.call("_apply_settings", settings)
		var rows: Dictionary = {}
		for v: Dictionary in VIEWS:
			if cancelled:
				break
			progress.emit("Testing %s quality, looking at the %s (%d of %d)" % [PRESETS[p], v["name"], done + 1, total])
			rig.position = focus
			rig.set("_goal_pos", focus)
			rig.set("_zoom_distance", float(v["dist"]))
			rig.set("_goal_zoom", float(v["dist"]))
			rig.set("_yaw_rad", deg_to_rad(float(v["yaw"])))
			rig.set("_goal_yaw", deg_to_rad(float(v["yaw"])))
			rig.set("_pitch_rad", deg_to_rad(float(v["pitch"])))
			rig.set("_goal_pitch", deg_to_rad(float(v["pitch"])))
			rig.call("_apply_transform")
			day_night.apply_time(0.5)
			await _collect(WARMUP)
			var frames: Array[float] = await _collect(SECONDS)
			if not cancelled:
				rows[str(v["name"])] = summarise(frames)
			done += 1
		if not cancelled:
			results[p] = rows
	for n: String in cam_names:
		rig.set(n, cam[n])
	rig.call("_apply_transform")
	rig.edge_pan_enabled = saved_edge
	rig.input_enabled = saved_input
	day_night.cycle_enabled = saved_cycle
	settings.auto_performance = saved_auto
	settings.apply_preset(saved_preset as GameSettings.QualityPreset)
	main.call("_apply_settings", settings)
	main.set("_sim_speed", saved_speed)
	running = false
	if cancelled:
		progress.emit("Speed test stopped. Nothing was changed.")
		finished.emit({}, saved_preset)
		return
	best = choose(results)
	finished.emit(results, best)


## The middle of the buildings, so the test looks at the city and not at empty land.
static func _city_focus(world: SimWorld) -> Vector3:
	var sum: Vector2 = Vector2.ZERO
	var n: int = 0
	for b_v: Variant in world.buildings.values():
		var o: Vector2i = (b_v as Dictionary)["origin"] as Vector2i
		sum += Vector2(o)
		n += 1
	var centre: Vector2 = sum / float(n) if n > 0 else Vector2(world.width, world.height) * 0.5
	var ts: float = world.terrain.tile_size
	return Vector3(centre.x * ts, world.terrain.get_tile_height(int(centre.x), int(centre.y)), centre.y * ts)
