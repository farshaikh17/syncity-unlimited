extends SceneTree
## Temporary lineup renderer for V3-811 homes pictures.
## Run: godot --path . --script res://tools/blender/lineup_homes.gd -- <out_dir>
## Deletes itself after rendering; PNGs are pushed on a separate pictures branch.

var view: SubViewport
var camera: Camera3D
var look: ShaderMaterial
var out_dir: String

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "C:/Users/admin/AppData/Local/Temp/opencode/home_shots"
	DirAccess.make_dir_recursive_absolute(out_dir)

	view = SubViewport.new()
	view.size = Vector2i(1920, 1080)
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

	look = BlenderBuilding.material()

	camera = Camera3D.new()
	camera.fov = 40.0
	view.add_child(camera)

	var buildings: Array = [
		{"prefix": "home_house", "name": "euro"},
		{"prefix": "home_house", "name": "us"},
		{"prefix": "home_house", "name": "in"},
		{"prefix": "home_walkup", "name": "euro"},
		{"prefix": "home_walkup", "name": "us"},
		{"prefix": "home_walkup", "name": "in"},
	]

	# close renders for each style
	for b in buildings:
		var close_fname: String = "close_%s_%s.png" % [b.prefix, b.name]
		close_fname = out_dir + "/" + close_fname
		render_building(b, "", Vector3(-10.0, 6.0, 22.0), Vector3(0.0, 5.0, 0.0), close_fname)

	# play-height close for each style
	for b in buildings:
		var pfname: String = "play_%s_%s.png" % [b.prefix, b.name]
		pfname = out_dir + "/" + pfname
		render_building(b, "", Vector3(-8.0, 1.7, 14.0), Vector3(0.0, 1.7, 0.0), pfname)

	# far mid for each style
	for b in buildings:
		var ffname: String = "far_%s_%s.png" % [b.prefix, b.name]
		ffname = out_dir + "/" + ffname
		render_building(b, "_mid", Vector3(-40.0, 12.0, 60.0), Vector3(0.0, 6.0, 0.0), ffname)

	# 4-side contact sheets per building
	var sides: Array = [
		{"name": "front", "pos": Vector3(0.0, 8.0, 18.0), "target": Vector3(0.0, 6.0, 0.0)},
		{"name": "back", "pos": Vector3(0.0, 8.0, -18.0), "target": Vector3(0.0, 6.0, 0.0)},
		{"name": "left", "pos": Vector3(-18.0, 8.0, 0.0), "target": Vector3(0.0, 6.0, 0.0)},
		{"name": "right", "pos": Vector3(18.0, 8.0, 0.0), "target": Vector3(0.0, 6.0, 0.0)},
	]
	for b in buildings:
		for s in sides:
			var sfname: String = "%s_%s_side_%s.png" % [b.prefix, b.name, s.name]
			sfname = out_dir + "/" + sfname
			render_building(b, "", s.pos, s.target, sfname)

	print("All renders complete in " + out_dir)
	quit()

func render_building(building: Dictionary, suffix: String, pos: Vector3, target: Vector3, fname: String) -> void:
	var mesh_name: String = "res://assets/models/blender/%s_%s%s.glb" % [building.prefix, building.name, suffix]
	var house: MeshInstance3D = MeshInstance3D.new()
	house.mesh = BlenderBuilding.load_mesh(mesh_name)
	house.material_override = look
	house.position = Vector3.ZERO
	view.add_child(house)

	camera.look_at_from_position(pos, target)
	camera.current = true
	for i in range(20):
		await process_frame
	await RenderingServer.frame_post_draw

	var tex := view.get_texture()
	if tex != null:
		var img := tex.get_image()
		if img != null:
			var err := img.save_png(fname)
			if err != OK:
				print("SAVE FAILED: " + fname + " err=" + str(err))
			else:
				print("Rendered " + fname)
		else:
			print("ERROR: get_image() null for " + fname)
	else:
		print("ERROR: get_texture() null for " + fname)

	view.remove_child(house)
	house.queue_free()
