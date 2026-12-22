extends SceneTree
## Pictures of the futuristic landmarks: the Skyspire at four stages of growth, the fusion plant and the holo plaza. Run:
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --script res://tools/shot_future.gd -- <out dir> [width] [night]

func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	var width: int = int(args[1]) if args.size() > 1 else 1280
	var night: bool = args.size() > 2 and args[2] == "night"
	DirAccess.make_dir_recursive_absolute(out)
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(width, width * 9 / 16)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var scene: Node3D = Node3D.new()
	vp.add_child(scene)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.74, 0.86) if not night else Color(0.04, 0.05, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.72) if not night else Color(0.10, 0.12, 0.2)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	scene.add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.25 if not night else 0.12
	sun.shadow_enabled = true
	scene.add_child(sun)
	var mat: ShaderMaterial = ShaderNoise.make_material("res://game/shaders/building_facade.gdshader")
	mat.set_shader_parameter("night_factor", 1.0 if night else 0.0)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(600, 300)
	ground.mesh = pm
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.44, 0.22)
	ground.material_override = gm
	ground.position = Vector3(130, 0, 0)
	scene.add_child(ground)
	var items: Array = [
		["skyspire", Vector2i(3, 3), 0], ["skyspire", Vector2i(3, 3), FutureLandmarks.pack_sections([1, 0, 0, 0, 0] as Array[int])],
		["skyspire", Vector2i(3, 3), FutureLandmarks.pack_sections([2, 1, 1, 0, 0] as Array[int])], ["skyspire", Vector2i(3, 3), FutureLandmarks.pack_sections([2, 2, 2, 1, 1] as Array[int])],
		["fusion_plant", Vector2i(3, 3), 0], ["holo_plaza", Vector2i(2, 2), 0],
	]
	var tris: int = 0
	for i: int in range(items.size()):
		var it: Array = items[i]
		var mesh: ArrayMesh = LandmarkBuilder.get_mesh(str(it[0]), it[1] as Vector2i, 8.0, int(it[2]))
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = Vector3(float(i) * 52.0, 0, 0)
		scene.add_child(mi)
		var n: int = 0
		for s: int in range(mesh.get_surface_count()):
			n += mesh.surface_get_array_len(s) / 3
		print("%s %d triangles %d" % [str(it[0]), n, int(it[2])])
		tris += n
	var cam: Camera3D = Camera3D.new()
	cam.fov = 30.0
	scene.add_child(cam)
	var centre: Vector3 = Vector3(130, 24, 0)
	cam.position = centre + Vector3(0.0, 90.0, 190.0)
	cam.look_at(centre)
	for i: int in range(6):
		await process_frame
	var file: String = "%s/future%s.png" % [out, "_night" if night else ""]
	vp.get_texture().get_image().save_png(file)
	print("shot ", file)
	quit()
