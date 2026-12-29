extends SceneTree
## The same pictures of the same three cities every time, so that a change can be seen before and after.
## Take them:  xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tools/compare_shots.gd -- shoot <folder> [quality 0-3]
## Put two runs side by side:  godot --headless --path . --script res://tools/compare_shots.gd -- compare <before> <after> <folder>
## Cities: a busy town with towers, a small town of houses, and the coast sample city. Views: far, middle, close.
## Time is stopped while the pictures are taken, so cars, people, water and clouds stand still.

const SIZE: Vector2i = Vector2i(1280, 720)
const CITIES: Array[String] = ["busy", "small", "coast"]
## Where the camera stands, in metres from the middle of the buildings.
const VIEWS: Dictionary = {
	"far": Vector3(240.0, 270.0, 310.0),
	"middle": Vector3(90.0, 100.0, 118.0),
	"close": Vector3(34.0, 36.0, 46.0),
}
const HOUR: float = 0.42 # about ten in the morning
const SETTLE_FRAMES: int = 16


func _init() -> void:
	call_deferred("_go")


static func file_name(city: String, view: String) -> String:
	return "%s_%s.png" % [city, view]


static func build(city: String) -> SimWorld:
	match city:
		"busy":
			return LookCity.build(false)
		"small":
			return LookCity.build(true)
	return (load("res://tools/sample_city.gd") as GDScript).call("build_for_type", "coast") as SimWorld


## The middle of what is built, so that the views stay put however the city builders change the edges.
static func middle_of(world: SimWorld) -> Vector3:
	var sum: Vector2 = Vector2.ZERO
	for b: Dictionary in world.buildings.values():
		sum += Vector2(b["origin"] as Vector2i)
	var at: Vector2i = Vector2i(sum / float(maxi(1, world.buildings.size()))) if not world.buildings.is_empty() else Vector2i(world.width, world.height) / 2
	return world.terrain.tile_to_world(at.x, at.y)


## The building nearest the middle: the close view looks at something built, not at an empty lot.
static func near_spot(world: SimWorld) -> Vector3:
	var mid: Vector3 = middle_of(world)
	var best: Vector3 = mid
	var best_d: float = INF
	for b: Dictionary in world.buildings.values():
		var o: Vector2i = b["origin"] as Vector2i
		var p: Vector3 = world.terrain.tile_to_world(o.x, o.y)
		if p.distance_to(mid) < best_d:
			best_d = p.distance_to(mid)
			best = p
	return best


## The close camera moves back along the same line until it clears the roofs round it, so it is never inside a tower.
static func close_offset(world: SimWorld, spot: Vector3) -> Vector3:
	var tallest: float = 0.0
	for b: Dictionary in world.buildings.values():
		var o: Vector2i = b["origin"] as Vector2i
		if world.terrain.tile_to_world(o.x, o.y).distance_to(spot) < 70.0:
			tallest = maxf(tallest, float(b.get("height_m", 6.0)))
	var offset: Vector3 = VIEWS["close"] as Vector3
	return offset * maxf(1.0, (tallest * 1.3 + 22.0) / offset.y)


## Before on the left, after on the right, with a white line between. Returns how many pairs were written.
static func compare(before: String, after: String, out: String) -> int:
	DirAccess.make_dir_recursive_absolute(out)
	var made: int = 0
	for city: String in CITIES:
		for view: String in VIEWS:
			var name: String = file_name(city, view)
			if not FileAccess.file_exists(before.path_join(name)) or not FileAccess.file_exists(after.path_join(name)):
				continue
			var a: Image = Image.load_from_file(before.path_join(name))
			var b: Image = Image.load_from_file(after.path_join(name))
			a.convert(Image.FORMAT_RGB8)
			b.convert(Image.FORMAT_RGB8)
			var both: Image = Image.create(a.get_width() + b.get_width() + 8, maxi(a.get_height(), b.get_height()), false, Image.FORMAT_RGB8)
			both.fill(Color.WHITE)
			both.blit_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i.ZERO)
			both.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(a.get_width() + 8, 0))
			both.save_png(out.path_join(name))
			made += 1
	return made


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() >= 4 and args[0] == "compare":
		var made: int = compare(args[1], args[2], args[3])
		print("%d pictures put side by side in %s" % [made, args[3]])
		quit(0 if made > 0 else 1)
		return
	if args.size() < 2 or args[0] != "shoot":
		printerr("Pass 'shoot <folder> [quality]' or 'compare <before> <after> <folder>' after --")
		quit(2)
		return
	var out: String = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	for city: String in CITIES:
		await _shoot(city, out, (int(args[2]) if args.size() > 2 else 1) as GameSettings.QualityPreset)
	quit(0)


func _shoot(city: String, out: String, preset: GameSettings.QualityPreset) -> void:
	Engine.time_scale = 1.0
	seed(2026)
	var world: SimWorld = build(city)
	var vp: SubViewport = SubViewport.new()
	vp.size = SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(4):
		await process_frame
	world.wide.weather.enabled = false
	main.call("bind_world", world)
	main.set("_sim_speed", 0)
	(main.get_node("MainMenu") as MainMenu).close()
	var settings: GameSettings = main.get("settings") as GameSettings
	settings.apply_preset(preset)
	settings.auto_performance = false
	main.call("_apply_settings", settings)
	var day_night: DayNightController = main.get_node("DayNightController") as DayNightController
	day_night.cycle_enabled = false
	day_night.apply_time(HOUR)
	(main.get_node("CameraRig") as CameraRig).set_city_view(true)
	Engine.time_scale = 0.0
	for layer: Node in main.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	(main.get_node("ProblemIcons") as Node3D).visible = false
	var at: Vector3 = middle_of(world)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 40.0
	cam.far = 6000.0
	vp.add_child(cam)
	for view: String in VIEWS:
		var spot: Vector3 = near_spot(world) if view == "close" else at
		cam.position = spot + (close_offset(world, spot) if view == "close" else VIEWS[view] as Vector3)
		cam.look_at(spot)
		for i: int in range(SETTLE_FRAMES):
			await process_frame
			cam.make_current()
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(out.path_join(file_name(city, view)))
		print("took ", file_name(city, view))
	vp.queue_free()
	await process_frame
