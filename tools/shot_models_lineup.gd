extends SceneTree
## Lines up owner building models (far, mid and near in three rows) on grass in daylight, to see what each one is.
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --script res://tools/shot_models_lineup.gd -- <out.png> <id,id,...> [lod: near|mid|far]

func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var ids: PackedStringArray = args[1].split(",")
	var lod: String = args[2] if args.size() > 2 else "mid"
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1600, 700)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.78, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.6
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	vp.add_child(sun)
	var x: float = 0.0
	for id: String in ids:
		var pack: Dictionary = OwnerModels.street_building(id)
		if pack.is_empty():
			printerr("missing " + id)
			continue
		var sz: Vector3 = pack["base_size"] as Vector3
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = pack[lod] as Mesh
		mi.position = Vector3(x + sz.x * 0.5, 0, 0)
		vp.add_child(mi)
		print("%s size %.1f x %.1f x %.1f  tris near %d mid %d" % [id, sz.x, sz.y, sz.z, int(pack["near_tris"]), int(pack["mid_tris"])])
		x += sz.x + 4.0
	var floor_mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(x + 40, 60)
	floor_mi.mesh = pm
	floor_mi.position = Vector3(x * 0.5, -0.05, 0)
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.38, 0.55, 0.28)
	floor_mi.material_override = gm
	vp.add_child(floor_mi)
	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var tall: float = 60.0
	cam.size = maxf(x * 0.45, tall)
	cam.position = Vector3(x * 0.5, tall * 0.4, 80.0)
	cam.rotation_degrees = Vector3(-8, 0, 0)
	cam.far = 400.0
	vp.add_child(cam)
	for i: int in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(args[0])
	quit(0)
