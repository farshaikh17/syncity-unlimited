extends SceneTree
## One street of homes, drawn four times from the same camera: by itself, with benches, with flower beds, and cleared.
## Run: xvfb-run -a godot --path . --script res://tools/shot_furniture.gd -- <out folder>

var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "/tmp/furniture_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var world: SimWorld = LookCity.build(false)
	world.funds = 500000
	var spot: Vector2i = _homes_street(world)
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
	for c: Node in _main.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var day_night: DayNightController = _main.get_node("DayNightController") as DayNightController
	day_night.cycle_enabled = false
	day_night.apply_time(0.42)
	# A plain camera close to the pavement: benches are small.
	var at: Vector3 = world.terrain.tile_to_world(spot.x, spot.y)
	at.y = world.terrain.get_tile_height(spot.x, spot.y)
	var horiz: bool = world.road_graph.get_neighbor_mask(spot) == 10
	var camera: Camera3D = Camera3D.new()
	camera.fov = 45.0
	_main.add_child(camera)
	camera.global_position = at + (Vector3(-17.0, 13.0, 15.0) if horiz else Vector3(15.0, 13.0, -17.0))
	camera.look_at(at)
	camera.make_current()
	for i: int in range(40):
		await process_frame
	for use: String in ["auto", "benches", "flowers", "none"]:
		if use != "auto":
			world.command_bus.furnish_street(spot, use)
		for i: int in range(20):
			await process_frame
		_vp.get_texture().get_image().save_png("%s/%s.png" % [out_dir, use])
		print(use, " ", spot, " ", StreetFurniture.used(world.road_graph), " ", world.last_action_error)
	quit()


## A straight street tile with low buildings on both sides.
func _homes_street(world: SimWorld) -> Vector2i:
	var best: Vector2i = Vector2i(30, 30)
	var best_n: int = -1
	for t_v: Variant in world.road_graph.road_tiles.keys():
		var t: Vector2i = t_v as Vector2i
		if not StreetFurniture.fits(world.road_graph, t):
			continue
		var n: int = 0
		for y: int in range(t.y - 3, t.y + 4):
			for x: int in range(t.x - 3, t.x + 4):
				var bid: int = world.tile_to_building[y * world.width + x]
				if bid >= 0 and float((world.buildings[bid] as Dictionary).get("height_m", 99.0)) < 10.0:
					n += 1
		if n > best_n:
			best_n = n
			best = t
	return best
