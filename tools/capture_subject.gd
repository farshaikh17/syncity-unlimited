extends SceneTree
## Matched model close-ups with the real renderer.
## godot --path . --script res://tools/capture_subject.gd -- captures/subjects tree|tree-mid|car|car-rear

func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var output: String = args[0] if not args.is_empty() else "captures/subjects"
	var subject_view: String = args[1] if args.size() > 1 else "tree"
	var car: bool = subject_view in ["car", "car-rear"]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(960, 720)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#a8bac5")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#e6edf2")
	world.environment.ambient_light_energy = 0.55
	var sky: Sky = Sky.new()
	var atmosphere: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("#536b84")
	atmosphere.sky_horizon_color = Color("#aebdcb")
	sky.sky_material = atmosphere
	world.environment.sky = sky
	world.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	vp.add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -36, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	vp.add_child(sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(100, 100)
	ground.mesh = plane
	var pavement: StandardMaterial3D = StandardMaterial3D.new()
	pavement.albedo_color = Color("#85847a")
	ground.material_override = pavement
	vp.add_child(ground)
	var subject: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var instances: MultiMesh = MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = car
	instances.instance_count = 1
	instances.set_instance_transform(0, Transform3D.IDENTITY)
	if car:
		instances.set_instance_color(0, Color("#526d79"))
	subject.multimesh = instances
	vp.add_child(subject)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 45
	vp.add_child(camera)
	camera.position = Vector3(4.9, 1.9, -6.4) if car else Vector3(4.0, 1.6, 10.4)
	if subject_view == "car-rear":
		camera.position.z = 6.4
	camera.look_at(Vector3(0, 0.64 if car else 3.1, 0))
	var original: ShaderMaterial
	var study: ShaderMaterial
	var original_mesh: Mesh
	var prototype: ArrayMesh
	var modes: Array[String] = ["before", "after"]
	if car:
		original = ShaderNoise.make_material("res://game/shaders/vehicle.gdshader")
		study = original
		original_mesh = VehicleModels.get_mesh(VehicleModels.Body.HATCHBACK)
		prototype = ShowcaseCar.build()
	else:
		original = ShaderNoise.make_material("res://game/shaders/foliage.gdshader")
		original.set_shader_parameter("wind_strength", 0.0)
		study = ShaderMaterial.new()
		study.shader = load("res://tools/showcase_tree.gdshader") as Shader
		study.set_shader_parameter("leaves", load("res://assets/textures/leaf_cutout_01/color_alpha.png"))
		study.set_shader_parameter("bark", load("res://assets/textures/tree_bark_ph_02/color.jpg"))
		original_mesh = TreeModels.species(0)
		prototype = ShowcaseTree.build(subject_view == "tree-mid")
		modes.insert(1, "shape")
	print("Specimen triangles: %d" % floori(prototype.surface_get_array_len(0) / 3.0))
	for mode: String in modes:
		instances.mesh = original_mesh if mode == "before" else prototype
		subject.material_override = original if mode == "before" else study
		if car:
			study.set_shader_parameter("showcase_glass", mode == "after")
		else:
			study.set_shader_parameter("use_leaf_maps", mode == "after")
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		if vp.get_texture().get_image().save_png(output.path_join(mode + ".png")) != OK:
			quit(1)
			return
	quit()
