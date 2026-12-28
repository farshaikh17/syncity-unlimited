extends SceneTree
## Look-leap pictures: the showcase city (sea to the south) from three fixed cameras (high, mid, close) and night.
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tools/shot_look.gd -- <out folder> [views: high,mid,close,night] [quality 0-3]
## Prints draw calls and triangles per view (picture plus shadows) and the owner-building counts.

## Three fixed cameras: the tile in the middle of the picture and the distance. They look at the downtown blocks and the sea promenade.
const CAMERAS: Dictionary = {
	"high": {"tile": Vector2i(66, 72), "zoom": 340.0},
	"mid": {"tile": Vector2i(70, 77), "zoom": 140.0},
	"close": {"tile": Vector2i(68, 79), "zoom": 55.0},
	"night": {"tile": Vector2i(70, 77), "zoom": 140.0},
	"homes": {"tile": Vector2i(70, 77), "zoom": 60.0},
	"park": {"tile": Vector2i(57, 54), "zoom": 20.0},
}

var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/owner_shots"
	var views: PackedStringArray = (args[1] if args.size() > 1 else "high,mid,close,night").split(",")
	var world: SimWorld = LookCity.build(args.size() > 3 and args[3] == "small")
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
	print("| View | Draw calls | Triangles |")
	print("|---|---:|---:|")
	for view: String in views:
		# "mid@0.72" = the mid camera at time of day 0.72 (file mid_0.72.png); plain names keep their old time.
		var cam_name: String = view.get_slice("@", 0)
		var t_of_day: float = float(view.get_slice("@", 1)) if view.contains("@") else (0.04 if view == "night" else 0.42)
		var cam_cfg: Dictionary = CAMERAS.get(cam_name, CAMERAS["mid"]) as Dictionary
		var zoom: float = float(cam_cfg["zoom"])
		var focus: Vector3 = world.terrain.tile_to_world((cam_cfg["tile"] as Vector2i).x, (cam_cfg["tile"] as Vector2i).y)
		if cam_name == "homes":
			focus = _low_density_spot(world)
		day_night.apply_time(t_of_day)
		rig.start_at(focus, zoom)
		for i: int in range(10):
			await process_frame
		if cam_name == "park":
			var sv: Node = _main.find_child("ServiceView", true, false)
			if sv != null:
				for ch: Node in sv.get_children():
					if ch.name.begins_with("Park_"):
						print("PARKNODE ", ch.name, " ", (ch as MultiMeshInstance3D).multimesh.instance_count, " vis ", ch.visible, " ", (ch as MultiMeshInstance3D).visibility_range_end)
			else:
				print("NO ServiceView")
		var c: Array[int] = _count()
		print("| %s (%d m) | %d | %d |" % [view, int(zoom), c[0], c[2]])
		await RenderingServer.frame_post_draw
		_vp.get_texture().get_image().save_png("%s/%s.png" % [out_dir, view.replace("@", "_")])
	quit(0)


func _count() -> Array[int]:
	var out: Array[int] = []
	for what: RenderingServer.ViewportRenderInfo in [RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]:
		var rid: RID = _vp.get_viewport_rid()
		out.append(RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, what) + RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, what))
		out.append(0)
	return out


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


## The middle of the low density homes, for the homes camera.
func _low_density_spot(world: SimWorld) -> Vector3:
	var sum: Vector2 = Vector2.ZERO
	var n: int = 0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("density", 1)) == 1 and int(b.get("zone_cat", 0)) == Zones.Category.RESIDENTIAL:
			sum += Vector2((b["origin"] as Vector2i).x, (b["origin"] as Vector2i).y)
			n += 1
	if n == 0:
		return world.terrain.tile_to_world(70, 77)
	# The low density home closest to the middle of them all.
	var mid: Vector2 = sum / float(n)
	var best: Vector2i = Vector2i(int(mid.x), int(mid.y))
	var best_d: float = INF
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("density", 1)) == 1 and int(b.get("zone_cat", 0)) == Zones.Category.RESIDENTIAL:
			var o: Vector2i = b["origin"] as Vector2i
			var d: float = -float(o.x) # the easternmost one: the villas and cheap homes stand at the edge of town
			if d < best_d:
				best_d = d
				best = o
	return world.terrain.tile_to_world(best.x, best.y)
