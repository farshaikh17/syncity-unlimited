extends SceneTree
## A picture of the Blender shops and offices side by side.
## Run: godot --path . --script res://tools/blender/lineup_commercial.gd -- <out.png> [mid] [close|play|far] [all|name]
## `mid` uses the `_mid` meshes; `close` with a building name frames that one.


const NAMES: Array[String] = ["shop_brick", "shop_arcade", "office_stone", "office_glass", "office_deco"]
const CENTRES: Array[float] = [-44.6, -24.4, -2.8, 19.4, 42.8]
const HEIGHTS: Array[float] = [10.5, 15.2, 24.5, 66.0, 58.0]
# camera position, look-at point and vertical field of view for one close building
const CLOSE: Array = [
	[Vector3(-37.6, 4.8, 34.0), Vector3(-44.6, 5.0, 4.0), 40.0],
	[Vector3(-15.4, 5.4, 33.0), Vector3(-24.4, 5.8, 4.5), 40.0],
	[Vector3(11.2, 11.0, 43.0), Vector3(-2.8, 11.0, 3.0), 42.0],
	[Vector3(53.4, 26.0, 88.0), Vector3(19.4, 30.0, 0.0), 42.0],
	[Vector3(72.8, 25.0, 82.0), Vector3(42.8, 28.0, 0.0), 42.0],
]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "commercial_lineup.png"
	var suffix: String = "_mid" if args.size() > 1 and args[1] == "mid" else ""
	var view_mode: String = args[2] if args.size() > 2 else "play"
	var focus: String = args[3] if args.size() > 3 else "all"
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(1600, 900)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var sky: Sky = Sky.new()
	var sky_material: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#5f7fa6")
	sky_material.sky_horizon_color = Color("#d3d8db")
	sky_material.ground_horizon_color = Color("#bcb9b1")
	sky_material.ground_bottom_color = Color("#8b8882")
	sky_material.sky_curve = 0.18
	sky_material.ground_curve = 0.08
	sky.sky_material = sky_material
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.ssao_enabled = true
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = environment
	view.add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	sun.light_energy = 1.25
	sun.light_color = Color("#fff0d8")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	view.add_child(sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(2000.0, 2000.0)
	var paving: StandardMaterial3D = StandardMaterial3D.new()
	paving.albedo_color = Color("#7b7d7c")
	paving.roughness = 0.95
	plane.material = paving
	ground.mesh = plane
	view.add_child(ground)
	var look: ShaderMaterial = BlenderBuilding.material()
	var triangles: int = 0
	var focus_index: int = NAMES.find(focus)
	for i: int in range(NAMES.size()):
		if focus_index >= 0 and i != focus_index:
			continue
		var house: MeshInstance3D = MeshInstance3D.new()
		house.mesh = BlenderBuilding.load_mesh("res://assets/models/blender/commercial_%s%s.glb" % [NAMES[i], suffix])
		house.material_override = look
		house.position.x = CENTRES[i]
		view.add_child(house)
		if house.mesh != null:
			triangles += house.mesh.get_faces().size() / 3
	var camera: Camera3D = Camera3D.new()
	view.add_child(camera)
	if focus_index >= 0 and view_mode == "close":
		var shot: Array = CLOSE[focus_index]
		camera.fov = shot[2]
		camera.look_at_from_position(shot[0], shot[1])
	elif focus_index >= 0 and view_mode in ["front", "right", "back", "left"]:
		var cx: float = CENTRES[focus_index]
		var h: float = HEIGHTS[focus_index]
		var ty: float = h * 0.46
		var dist: float = h * 1.55 + 8.0
		var cam_y: float = ty + h * 0.12
		var dirs: Dictionary = {
			"front": Vector3(cx, cam_y, dist), "back": Vector3(cx, cam_y, -dist),
			"right": Vector3(cx + dist, cam_y, 0.0), "left": Vector3(cx - dist, cam_y, 0.0)}
		camera.fov = 38.0
		camera.look_at_from_position(dirs[view_mode], Vector3(cx, ty, 0.0))
	elif view_mode == "close":
		camera.fov = 40.0
		camera.look_at_from_position(Vector3(-72.0, 15.0, 92.0), Vector3(0.0, 17.0, 0.0))
	elif view_mode == "far":
		camera.fov = 28.0
		camera.look_at_from_position(Vector3(40.0, 95.0, 250.0), Vector3(0.0, 20.0, 0.0))
	else:
		camera.fov = 42.0
		camera.look_at_from_position(Vector3(0.0, 34.0, 118.0), Vector3(0.0, 20.0, 0.0))
	camera.current = true
	for i: int in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(out)
	var draw_calls: int = view.get_render_info(
			Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	print("lineup: %s, %s%s, %d triangles, %d draw calls" % [out, view_mode, suffix, triangles, draw_calls])
	quit()
