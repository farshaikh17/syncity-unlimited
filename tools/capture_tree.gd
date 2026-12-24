extends SceneTree
## Isolated tree material and form review with the real renderer.
## godot --path . --script res://tools/capture_tree.gd -- captures/tree

func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var output: String = "captures/tree"
	if not OS.get_cmdline_user_args().is_empty():
		output = OS.get_cmdline_user_args()[0]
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
	var tree: MeshInstance3D = MeshInstance3D.new()
	vp.add_child(tree)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 45
	vp.add_child(camera)
	camera.position = Vector3(4.0, 1.6, 10.4)
	camera.look_at(Vector3(0, 3.1, 0))
	var original: ShaderMaterial = ShaderNoise.make_material("res://game/shaders/foliage.gdshader")
	original.set_shader_parameter("wind_strength", 0.0)
	var study: ShaderMaterial = ShaderMaterial.new()
	study.shader = load("res://tools/showcase_tree.gdshader") as Shader
	study.set_shader_parameter("leaves", load("res://assets/textures/leaf_cutout_01/color_alpha.png"))
	study.set_shader_parameter("bark", load("res://assets/textures/tree_bark_ph_02/color.jpg"))
	var prototype: ArrayMesh = ShowcaseTree.build()
	print("Tree specimen primitives: %d" % floori(prototype.surface_get_array_len(0) / 3.0))
	for mode: String in ["before", "shape", "after"]:
		tree.mesh = TreeModels.species(0) if mode == "before" else prototype
		tree.material_override = original if mode == "before" else study
		study.set_shader_parameter("use_leaf_maps", mode == "after")
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		if vp.get_texture().get_image().save_png(output.path_join(mode + ".png")) != OK:
			quit(1)
			return
	quit()
