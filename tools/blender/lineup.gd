extends SceneTree
## A picture of every Blender building side by side.
## Run: godot --path . --script res://tools/blender/lineup.gd -- <out.png> [_mid]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(1600, 900)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var sky: Sky = Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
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
	sun.directional_shadow_max_distance = 160.0
	view.add_child(sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(600.0, 600.0)
	var paving: StandardMaterial3D = StandardMaterial3D.new()
	paving.albedo_color = Color("#8f8c84")
	paving.roughness = 0.9
	plane.material = paving
	ground.mesh = plane
	view.add_child(ground)
	var look: ShaderMaterial = BlenderBuilding.material()
	var names: Array[String] = ["buff", "red", "white", "brown"]
	var suffix: String = args[1] if args.size() > 1 else ""
	for i: int in range(names.size()):
		var house: MeshInstance3D = MeshInstance3D.new()
		house.mesh = BlenderBuilding.load_mesh("res://assets/models/blender/apartment_%s%s.glb" % [names[i], suffix])
		house.material_override = look
		house.position.x = (float(i) - 1.5) * 23.0
		view.add_child(house)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 40.0
	view.add_child(camera)
	camera.look_at_from_position(Vector3(-44.0, 30.0, 112.0), Vector3(-2.0, 13.0, 0.0))
	camera.current = true
	for i: int in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(args[0])
	quit()
