extends SceneTree
## Renders close, play-height, far, and species-lineup captures of the game's trees
## under realistic midday sun and sky lighting, and prints triangle counts.
## Run: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tools/capture_trees.gd -- <out_dir> [label]

const WIDTH: int = 1280
const HEIGHT: int = 720


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "captures/V3-815/before"
	var label: String = args[1] if args.size() > 1 else "before"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))

	print("=== Tree Capture (%s) ===" % label)
	_print_mesh_stats()

	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(WIDTH, HEIGHT)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	# Realistic midday lighting matching DayNightController (warm sun, cool sky fill).
	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.44, 0.72)
	sky_mat.sky_horizon_color = Color(0.68, 0.78, 0.86)
	sky_mat.ground_bottom_color = Color(0.28, 0.34, 0.24)
	sky_mat.ground_horizon_color = Color(0.56, 0.64, 0.62)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.77, 0.84)
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.25
	world_env.environment = env
	vp.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44.0, -34.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.85
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 180.0
	vp.add_child(sun)

	# Ground plane with muted natural grass + subtle road strip for street-tree context.
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(900.0, 900.0)
	ground.mesh = plane
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.albedo_color = Color(0.32, 0.39, 0.21)
	gmat.roughness = 0.95
	if ResourceLoader.exists("res://assets/textures/grass_01/color.jpg"):
		gmat.albedo_texture = load("res://assets/textures/grass_01/color.jpg") as Texture2D
		gmat.uv1_scale = Vector3(110.0, 110.0, 1.0)
		gmat.albedo_color = Color(0.84, 0.88, 0.78)
	ground.material_override = gmat
	vp.add_child(ground)

	# Asphalt avenue strip along X = 0 for the street-tree row.
	var road: MeshInstance3D = MeshInstance3D.new()
	var road_box: BoxMesh = BoxMesh.new()
	road_box.size = Vector3(9.0, 0.06, 220.0)
	road.mesh = road_box
	road.position = Vector3(-28.0, 0.02, 0.0)
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.albedo_color = Color(0.28, 0.29, 0.31)
	rmat.roughness = 0.86
	road.material_override = rmat
	vp.add_child(road)

	# Concrete pavements either side of the road.
	for side: float in [-1.0, 1.0]:
		var walk: MeshInstance3D = MeshInstance3D.new()
		var wb: BoxMesh = BoxMesh.new()
		wb.size = Vector3(2.8, 0.14, 220.0)
		walk.mesh = wb
		walk.position = Vector3(-28.0 + side * 5.9, 0.05, 0.0)
		var wmat: StandardMaterial3D = StandardMaterial3D.new()
		wmat.albedo_color = Color(0.62, 0.60, 0.56)
		wmat.roughness = 0.82
		walk.material_override = wmat
		vp.add_child(walk)

	var mat: ShaderMaterial = TreeModels.make_material()
	mat.set_shader_parameter("wind_strength", 0.0)

	# Ensure detail_level global is set high for captures.
	RenderingServer.global_shader_parameter_set("detail_level", 1.0)
	RenderingServer.global_shader_parameter_set("weather_snow", 0.0)
	RenderingServer.global_shader_parameter_set("season_autumn", 0.0)
	RenderingServer.global_shader_parameter_set("season_bare", 0.0)

	# Build species meshes once.
	var species_meshes: Array[Mesh] = []
	for sp: int in range(NatureView.SPECIES_COUNT):
		species_meshes.append(TreeModels.species(sp))
	var street_mesh: Mesh = TreeModels.street_tree()

	# 1. Hero broadleaf + all 6 species + street tree lineup at Z = 0.
	var lineup_root: Node3D = Node3D.new()
	vp.add_child(lineup_root)
	var lineup_x: Array[float] = [-21.0, -14.0, -7.0, 0.0, 7.0, 14.0]
	for sp: int in range(NatureView.SPECIES_COUNT):
		var mmi: MultiMeshInstance3D = _make_single(species_meshes[sp], mat, Transform3D(Basis.IDENTITY, Vector3(lineup_x[sp], 0.0, -40.0)))
		lineup_root.add_child(mmi)

	# Hero broadleaf alone at (0, 0, 0) for clean close-up.
	var hero: MultiMeshInstance3D = _make_single(species_meshes[0], mat, Transform3D.IDENTITY)
	vp.add_child(hero)

	# 2. Street trees lining both sides of the avenue at X = -28.
	var street_xforms: Array[Transform3D] = []
	for i: int in range(-9, 10):
		var z: float = float(i) * 11.0
		street_xforms.append(Transform3D(Basis(Vector3.UP, float(i) * 1.1), Vector3(-28.0 - 6.0, 0.0, z)))
		street_xforms.append(Transform3D(Basis(Vector3.UP, float(i) * 2.3), Vector3(-28.0 + 6.0, 0.0, z)))
	vp.add_child(_make_batch(street_mesh, mat, street_xforms))

	# 3. Natural woodland grove behind and to the right for play-height & far shots.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4242
	var grove_by_sp: Array = []
	for _sp: int in range(NatureView.SPECIES_COUNT):
		var arr: Array[Transform3D] = []
		grove_by_sp.append(arr)
	for i: int in range(520):
		var angle: float = rng.randf() * TAU
		var radius: float = 22.0 + sqrt(rng.randf()) * 165.0
		var wx: float = 42.0 + cos(angle) * radius
		var wz: float = -35.0 + sin(angle) * radius
		if wx < -18.0 and wx > -38.0:
			continue
		if wx > -28.0 and wx < 22.0 and wz > -48.0 and wz < -10.0:
			continue
		var sp: int = rng.randi_range(0, NatureView.SPECIES_COUNT - 1)
		var sc: float = rng.randf_range(0.78, 1.32)
		var wm: float = rng.randf_range(0.90, 1.12)
		var hm: float = rng.randf_range(0.88, 1.14)
		var b: Basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc * wm, sc * hm, sc * wm))
		(grove_by_sp[sp] as Array[Transform3D]).append(Transform3D(b, Vector3(wx, 0.0, wz)))
	for sp: int in range(NatureView.SPECIES_COUNT):
		vp.add_child(_make_batch(species_meshes[sp], mat, grove_by_sp[sp] as Array[Transform3D]))

	var cam: Camera3D = Camera3D.new()
	cam.fov = 44.0
	cam.far = 1800.0
	vp.add_child(cam)

	# Shot 1: Close-up hero broadleaf (shows crown density, silhouette, trunk/forks, shading).
	cam.position = Vector3(5.2, 2.8, 9.5)
	cam.look_at(Vector3(0.0, 3.1, 0.0))
	await _save_shot(vp, out_dir.path_join("close.png"))

	# Shot 2: Species lineup (all 6 species side-by-side at medium-close distance).
	hero.visible = false
	cam.position = Vector3(-3.5, 5.2, -16.0)
	cam.look_at(Vector3(-3.5, 3.3, -40.0))
	await _save_shot(vp, out_dir.path_join("lineup.png"))

	# Shot 3: Play height (normal city-builder camera overlooking street-tree avenue + mixed woodland).
	hero.visible = true
	cam.position = Vector3(-48.0, 42.0, 62.0)
	cam.look_at(Vector3(2.0, 2.0, -24.0))
	await _save_shot(vp, out_dir.path_join("play_height.png"))

	# Shot 4: Far view (aerial woodland mass & canopy tone).
	cam.position = Vector3(-65.0, 128.0, 175.0)
	cam.look_at(Vector3(35.0, 0.0, -35.0))
	await _save_shot(vp, out_dir.path_join("far.png"))

	print("Saved captures to %s" % out_dir)
	quit(0)


func _make_single(mesh: Mesh, mat: Material, xf: Transform3D) -> MultiMeshInstance3D:
	return _make_batch(mesh, mat, [xf])


func _make_batch(mesh: Mesh, mat: Material, xforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = xforms.size()
	mm.mesh = mesh
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	mmi.multimesh = mm
	mmi.material_override = mat
	return mmi


func _print_mesh_stats() -> void:
	for sp: int in range(NatureView.SPECIES_COUNT):
		var m: ArrayMesh = TreeModels.species(sp)
		var tris: int = int(m.surface_get_array_len(0) / 3)
		print("  species[%d]: %d triangles" % [sp, tris])
	var st: ArrayMesh = TreeModels.street_tree()
	print("  street_tree: %d triangles" % int(st.surface_get_array_len(0) / 3))
	print("  simple_crown: %d triangles" % int(TreeModels.simple_crown(5.6, 2.7).surface_get_array_len(0) / 3))
	print("  simple_cone: %d triangles" % int(TreeModels.simple_cone(6.8, 2.1).surface_get_array_len(0) / 3))
	print("  far_crown: %d triangles" % int(TreeModels.far_crown(5.6, 4.6).surface_get_array_len(0) / 3))


func _save_shot(vp: SubViewport, path: String) -> void:
	for _i: int in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	var err: Error = img.save_png(path)
	if err != OK:
		push_error("Failed to save %s (err=%d)" % [path, err])
