extends SceneTree
## Counts what the graphics chip has to draw: draw calls and triangles (picture plus shadows) at each of the six zoom steps, over the
## densest part of a city, and the worst of the four directions. The counts are the same on every computer, unlike frame rates.
## Run: xvfb-run -a godot --path . --script res://tools/draw_budget.gd -- <save file> [quality 0-3, normally 1 = Medium] [parts]
## With "parts" it also lists what each part of the picture costs.

const MAX_DRAWS: int = 1000
const MAX_TRIANGLES: int = 700000

var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var world: SimWorld = SaveLoad.load_from_file(args[0]) if args.size() > 0 else ShowcaseBuilder.build_showcase_world()
	_vp = SubViewport.new()
	var width: int = int(OS.get_environment("DRAW_W")) if OS.get_environment("DRAW_W") != "" else 1920
	_vp.size = Vector2i(width, width * 9 / 16)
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
	settings.apply_preset((int(args[1]) if args.size() > 1 else 1) as GameSettings.QualityPreset)
	settings.auto_performance = false
	_main.call("_apply_settings", settings)
	var day_night: DayNightController = _main.get_node("DayNightController") as DayNightController
	day_night.cycle_enabled = false
	day_night.apply_time(0.42)
	var rig: CameraRig = _main.get_node("CameraRig") as CameraRig
	rig.set_city_view(true)
	rig.edge_pan_enabled = false # a mouse parked in a corner of the test window otherwise pans the camera away from the city
	rig.input_enabled = false
	rig.idle_spin = 0.0
	if OS.get_environment("MAXDET") != "":
		(OwnerBuildingTable.data().get("catalogue", {}) as Dictionary)["max_detail_models"] = int(OS.get_environment("MAXDET"))
	var focus: Vector3 = _densest(world)
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), true)
	print("%d people, %d buildings, quality %d, %dx%d" % [world.demand_model.pop_total, world.buildings.size(), int(settings.quality_preset), _vp.size.x, _vp.size.y])
	print("| Zoom step | Draw calls | of which shadows | Triangles | of which shadows | Within budget |")
	print("|---|---:|---:|---:|---:|---|")
	for step: int in range(CameraRig.CITY_ZOOMS.size()):
		var worst: Array[int] = [0, 0, 0, 0]
		for turn: int in range(4):
			rig.start_at(focus, CameraRig.CITY_ZOOMS[step])
			rig._goal_pos = rig.position
			rig._goal_yaw += PI * 0.5 * float(turn)
			rig._yaw_rad = rig._goal_yaw
			rig._apply_transform()
			await _settle()
			var now: Array[int] = _count()
			for k: int in range(4):
				worst[k] = maxi(worst[k], now[k])
		print("| %d (%d m) | %d | %d | %d | %d | %s |" % [step + 1, int(CameraRig.CITY_ZOOMS[step]), worst[0], worst[1], worst[2], worst[3],
				"yes" if worst[0] <= MAX_DRAWS and worst[2] <= MAX_TRIANGLES else "NO"])
		if args.size() > 2:
			await _parts()
	var mb: float = 1048576.0
	print("Memory: video %.0f MB (textures %.0f MB, buffers %.0f MB), engine static %.0f MB, %d objects, %d nodes" % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / mb,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / mb,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / mb,
			Performance.get_monitor(Performance.MEMORY_STATIC) / mb,
			int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	quit(0)


## Waits until the detailed building models that the camera asked for are all loaded (they load one file a frame), so that the counts
## are those of a settled picture and not of one still filling up. At most 900 frames.
func _settle() -> void:
	for i: int in range(6):
		await process_frame
	var layer: Object = (_main.get("building_view") as Object).get("_owner_layer") as Object if _main.get("building_view") != null else null
	if layer == null:
		return
	var quiet: int = 0
	for i: int in range(900):
		await process_frame
		quiet = quiet + 1 if (layer.get("_pending") as Dictionary).is_empty() else 0
		if quiet >= 12:
			break
	for i: int in range(3):
		await process_frame


## Draw calls, shadow draw calls, triangles, shadow triangles.
func _count() -> Array[int]:
	var out: Array[int] = []
	for what: RenderingServer.ViewportRenderInfo in [RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]:
		var rid: RID = _vp.get_viewport_rid()
		var seen: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, what)
		var shadow: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, what)
		out.append(seen + shadow)
		out.append(shadow)
	return out


## Hides one part of the scene at a time and prints how much the count drops.
func _parts() -> void:
	for i: int in range(4):
		await process_frame
	var full: Array[int] = _count()
	for node: Node in _main.get_children():
		if not node is Node3D or not (node as Node3D).visible or node is CameraRig:
			continue
		(node as Node3D).visible = false
		for i: int in range(4):
			await process_frame
		var less: Array[int] = _count()
		(node as Node3D).visible = true
		if full[0] - less[0] > 0:
			print("    %-22s draws %4d (shadow %4d)  triangles %7d (shadow %7d)" % [node.name, full[0] - less[0], full[1] - less[1], full[2] - less[2], full[3] - less[3]])


## The middle of the 24 x 24 tile square with the most building height in it.
func _densest(world: SimWorld) -> Vector3:
	var sums: Dictionary = {}
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var cell: Vector2i = (b["origin"] as Vector2i) / 24
		sums[cell] = float(sums.get(cell, 0.0)) + 6.0 + float(b.get("height_m", 6.0))
	var best: Vector2i = Vector2i(world.width, world.height) / 48
	for cell_v: Variant in sums.keys():
		if float(sums[cell_v]) > float(sums.get(best, 0.0)):
			best = cell_v as Vector2i
	return world.terrain.tile_to_world(best.x * 24 + 12, best.y * 24 + 12)
