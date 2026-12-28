extends SceneTree
## One building with its own model, standing by a street in the showcase city, from near, from the usual height and at night.
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tools/shot_landmark.gd -- <out folder> <service id> [quality 0-3]
## Prints draw calls and triangles for each view, with the building and without it.

const VIEWS: Array = [["near", 75.0, 0.42], ["usual", 150.0, 0.42], ["far", 340.0, 0.42], ["night", 90.0, 0.04]]
const NEAR_TILE: Vector2i = Vector2i(68, 76)

var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0]
	var id: String = args[1]
	var world: SimWorld = LookCity.build(false)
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
	settings.apply_preset((int(args[2]) if args.size() > 2 else 1) as GameSettings.QualityPreset)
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
	var spot: Vector2i = _spot(world)
	var size: Vector2i = Vector2i(4, 4)
	var focus: Vector3 = world.terrain.tile_to_world(spot.x + size.x / 2, spot.y + size.y / 2)
	print("plot ", spot)
	for placed: bool in [false, true]:
		if placed:
			world.command_bus.bulldoze(Rect2i(spot, size))
			assert(world.services.place_service(spot, id, world) >= 0)
			world.services_changed.emit()
		for view: Array in VIEWS:
			day_night.apply_time(float(view[2]))
			rig.start_at(focus, float(view[1]))
			for i: int in range(12):
				await process_frame
			await RenderingServer.frame_post_draw
			var c: Array[int] = _count()
			print("%s %s (%d m): %d draw calls, %d triangles" % ["with" if placed else "without", view[0], int(view[1]), c[0], c[1]])
			if placed:
				_vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out_dir, id, view[0]])
	quit(0)


## The 4 by 4 plot closest to NEAR_TILE that is dry and has a road along one side.
func _spot(world: SimWorld) -> Vector2i:
	var best: Vector2i = NEAR_TILE
	var best_d: float = INF
	for y: int in range(NEAR_TILE.y - 30, NEAR_TILE.y + 20):
		for x: int in range(NEAR_TILE.x - 30, NEAR_TILE.x + 30):
			var free: bool = true
			var road: int = 0
			for k: int in range(4):
				for j: int in range(4):
					if world.terrain.is_water_tile(x + k, y + j) or not world.road_graph.get_road_type(Vector2i(x + k, y + j)).is_empty():
						free = false
				if not world.road_graph.get_road_type(Vector2i(x + k, y + 4)).is_empty():
					road += 1
			var d: float = Vector2(x - NEAR_TILE.x, y - NEAR_TILE.y).length()
			if free and road == 4 and d < best_d:
				best_d = d
				best = Vector2i(x, y)
	return best


func _count() -> Array[int]:
	var out: Array[int] = []
	var rid: RID = _vp.get_viewport_rid()
	for what: RenderingServer.ViewportRenderInfo in [RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]:
		out.append(RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, what) + RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, what))
	return out
