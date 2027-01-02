class_name SpeedTest
extends Node
## The in-game speed test: for each picture quality it looks at the player's own city from three heights, measures the real
## frame rate, then reports and picks the best quality that stays smooth. The player's camera, settings and speed come back afterwards.

signal progress(text: String)
signal finished(results: Dictionary, best: int)
signal details_finished(details: Dictionary)

const PRESETS: Array[String] = ["Low", "Medium", "High", "Very high"]
const VIEWS: Array[Dictionary] = [
	{"name": "street", "dist": 40.0, "yaw": -28.0, "pitch": 28.0},
	{"name": "neighbourhood", "dist": 140.0, "yaw": -35.0, "pitch": 40.0},
	{"name": "whole city", "dist": 520.0, "yaw": 38.0, "pitch": 46.0},
]
const GOOD_FPS: float = 30.0 ## the average a quality must keep in every view
const GOOD_LOW: float = 20.0 ## and the slowest hundredth of frames must not drop below this
const WARMUP: float = 0.6
const CAM_NAMES: Array[String] = ["position", "_zoom_distance", "_yaw_rad", "_pitch_rad", "_goal_pos", "_goal_zoom", "_goal_yaw", "_goal_pitch"]
const SECONDS: float = 1.6
const DETAIL_WARMUP: float = 0.4
const DETAIL_SECONDS: float = 1.0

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


## The short result the panel shows, small enough for one screenshot: the recommended quality first, then one line per quality with its
## worst view. `report_text` (every view) is what "Copy result" copies.
static func summary_text(gpu: String, window: String, buildings: int, by_preset: Dictionary, best_idx: int) -> String:
	var lines: PackedStringArray = PackedStringArray()
	var slow: Dictionary = slowest(by_preset, best_idx)
	if by_preset.has(best_idx) and float(slow["fps"]) < GOOD_FPS:
		lines.append("Recommended: %s. Below %d fps in some views: this city is heavy for this computer." % [PRESETS[best_idx], int(GOOD_FPS)])
	else:
		lines.append("Recommended: %s (%.0f fps or more in every view)" % [PRESETS[best_idx], float(slow["fps"])])
	lines.append("%s, %s, %d buildings" % [gpu, window, buildings])
	lines.append("")
	lines.append("%-10s %9s %12s" % ["Quality", "Slowest view", "Slowest moments"])
	var keys: Array = by_preset.keys()
	keys.sort()
	for idx_v: Variant in keys:
		var w: Dictionary = slowest(by_preset, int(idx_v))
		var ok: bool = float(w["fps"]) >= GOOD_FPS and float(w["low1"]) >= GOOD_LOW
		lines.append("%-10s %7.0f fps %9.0f fps   %s" % [PRESETS[int(idx_v)], float(w["fps"]), float(w["low1"]), "smooth" if ok else "not smooth"])
	return "\n".join(lines)



static func _aim(rig: CameraRig, focus: Vector3, v: Dictionary) -> void:
	rig.position = focus
	rig.set("_goal_pos", focus)
	rig.set("_zoom_distance", float(v["dist"]))
	rig.set("_goal_zoom", float(v["dist"]))
	rig.set("_yaw_rad", deg_to_rad(float(v["yaw"])))
	rig.set("_goal_yaw", deg_to_rad(float(v["yaw"])))
	rig.set("_pitch_rad", deg_to_rad(float(v["pitch"])))
	rig.set("_goal_pitch", deg_to_rad(float(v["pitch"])))
	rig.call("_apply_transform")


## Draw calls and triangles of the last frame, shadows included (the same counts as tools/draw_budget.gd).
static func render_counts(vp: Viewport) -> Dictionary:
	var rid: RID = vp.get_viewport_rid()
	var out: Dictionary = {}
	for pair: Array in [["draws", RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME], ["triangles", RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]]:
		var seen: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, pair[1] as RenderingServer.ViewportRenderInfo)
		var shadow: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, pair[1] as RenderingServer.ViewportRenderInfo)
		out[pair[0]] = seen + shadow
	return out


## `details`: {"quality": int, "views": {view -> {"base": {fps, low1, draws, triangles}, "off": {switch id -> same}}}}.
## Lists the parts by how many frames per second the first view gains when that part alone is switched off, biggest first.
static func details_text(gpu: String, renderer: String, window: String, buildings: int, details: Dictionary) -> String:
	var views: Dictionary = details.get("views", {}) as Dictionary
	var names: Array = views.keys()
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Syncity speed test: what is slow (%s quality)" % PRESETS[int(details.get("quality", 1))])
	lines.append("Graphics: %s (%s), window %s, %d buildings in the city" % [gpu, renderer, window, buildings])
	lines.append("Each line: frames per second gained when only that part is switched off.")
	var head: String = "%-30s" % "Part"
	for n: String in names:
		head += " %13s" % n
	head += " %11s %11s" % ["draws saved", "tris saved"]
	lines.append(head)
	var base_row: String = "%-30s" % "(all on) fps"
	for n: String in names:
		base_row += " %13.1f" % float(((views[n] as Dictionary)["base"] as Dictionary)["fps"])
	var mid: String = str(names[mini(1, names.size() - 1)]) if not names.is_empty() else ""
	if mid != "":
		var b: Dictionary = (views[mid] as Dictionary)["base"] as Dictionary
		base_row += " %11d %11d" % [int(b["draws"]), int(b["triangles"])]
	lines.append(base_row)
	var order: Array = []
	if not names.is_empty():
		var first: Dictionary = (views[names[0]] as Dictionary)["off"] as Dictionary
		order = first.keys()
		var base_fps: float = float(((views[names[0]] as Dictionary)["base"] as Dictionary)["fps"])
		order.sort_custom(func(a: Variant, b: Variant) -> bool: return float((first[a] as Dictionary)["fps"]) - base_fps > float((first[b] as Dictionary)["fps"]) - base_fps)
	for id_v: Variant in order:
		var id: String = str(id_v)
		var row: String = "%-30s" % PerfSwitches.label_of(id).left(30)
		for n: String in names:
			var v: Dictionary = views[n] as Dictionary
			row += " %+13.1f" % (float(((v["off"] as Dictionary)[id] as Dictionary)["fps"]) - float((v["base"] as Dictionary)["fps"]))
		if mid != "":
			var vm: Dictionary = views[mid] as Dictionary
			var o: Dictionary = (vm["off"] as Dictionary)[id] as Dictionary
			row += " %11d %11d" % [int((vm["base"] as Dictionary)["draws"]) - int(o["draws"]), int((vm["base"] as Dictionary)["triangles"]) - int(o["triangles"])]
		lines.append(row)
	if not names.is_empty():
		lines.append("Draws and triangles (shadows included) are for the %s view; the (all on) line shows the full count. Frame rates on a different computer will differ; the order of the parts is what to look at." % mid)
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
	var cam: Dictionary = {}
	for n: String in CAM_NAMES:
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
			_aim(rig, focus, v)
			day_night.apply_time(0.5)
			await _collect(WARMUP)
			var frames: Array[float] = await _collect(SECONDS)
			if not cancelled:
				rows[str(v["name"])] = summarise(frames)
			done += 1
		if not cancelled:
			results[p] = rows
	for n: String in CAM_NAMES:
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


## The "details" run: at one quality, in each view, measures the city as it is and then with each heavy part switched off alone.
func start_details(main: Node3D, preset: int = 1) -> void:
	if running:
		return
	running = true
	cancelled = false
	_run_details(main, preset)


func _run_details(main: Node3D, preset: int) -> void:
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
	var cam: Dictionary = {}
	for n: String in CAM_NAMES:
		cam[n] = rig.get(n)
	var focus: Vector3 = _city_focus(world)
	main.set("_sim_speed", 0)
	settings.auto_performance = false
	rig.edge_pan_enabled = false
	rig.input_enabled = false
	day_night.cycle_enabled = false
	settings.apply_preset(preset as GameSettings.QualityPreset)
	main.call("_apply_settings", settings)
	var switches: PerfSwitches = PerfSwitches.new(main)
	var ids: Array[String] = PerfSwitches.ids()
	var total: int = VIEWS.size() * (ids.size() + 2)
	var done: int = 0
	var views: Dictionary = {}
	for v: Dictionary in VIEWS:
		if cancelled:
			break
		_aim(rig, focus, v)
		day_night.apply_time(0.5)
		var entry: Dictionary = {"off": {}}
		for step: int in range(ids.size() + 2):
			if cancelled:
				break
			var closing: bool = step == ids.size() + 1
			var label: String = "everything on" if step == 0 or closing else "without " + PerfSwitches.label_of(ids[step - 1])
			progress.emit("Finding what is slow: %s, looking at the %s (%d of %d)" % [label, v["name"], done + 1, total])
			if step > 0 and not closing:
				switches.turn_off(ids[step - 1])
			# The first measurement of a view also waits for things to load in, so it does not count the loading as a part.
			await _collect(DETAIL_WARMUP if step > 0 else DETAIL_WARMUP * 3.0)
			var frames: Array[float] = await _collect(DETAIL_SECONDS)
			var row: Dictionary = summarise(frames)
			row.merge(render_counts(main.get_viewport()))
			if step == 0:
				entry["base"] = row
			elif closing:
				# The count of parts drawn settles a little after a view is reached, so the closing run, not the first, is the one to compare with.
				var first: Dictionary = entry["base"] as Dictionary
				row["fps"] = (float(row["fps"]) + float(first["fps"])) * 0.5
				row["low1"] = minf(float(row["low1"]), float(first["low1"]))
				entry["base"] = row
			else:
				(entry["off"] as Dictionary)[ids[step - 1]] = row
				switches.restore(ids[step - 1])
			done += 1
		if not cancelled:
			views[str(v["name"])] = entry
	switches.restore_all()
	for n: String in CAM_NAMES:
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
		details_finished.emit({})
		return
	details_finished.emit({"quality": preset, "views": views})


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
