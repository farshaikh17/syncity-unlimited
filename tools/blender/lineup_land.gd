extends SceneTree
## A picture of the Blender land detail models side by side.
## Run: godot --path . --script res://tools/blender/lineup_land.gd -- <out.png>

const NAMES: Array[String] = [
	"land_rock_small", "land_rock_large", "land_grass_tuft", "land_grass_tuft_dry",
	"land_reeds", "land_fallen_log", "land_field_rows", "land_beach_piece",
]
const CENTRES: Array[float] = [-28.0, -16.0, -7.0, -1.0, 7.0, 16.0, 26.0, 38.0]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "land_lineup.png"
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
	plane.size = Vector2(1200.0, 1200.0)
	var paving: StandardMaterial3D = StandardMaterial3D.new()
	paving.albedo_color = Color("#7b7d7c")
	paving.roughness = 0.95
	plane.material = paving
	ground.mesh = plane
	view.add_child(ground)
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.roughness = 0.9
	var triangles: int = 0
	for i: int in range(NAMES.size()):
		var scene: PackedScene = load("res://assets/models/blender/land/%s.glb" % NAMES[i]) as PackedScene
		if scene == null:
			continue
		var root: Node = scene.instantiate()
		var inst: MeshInstance3D = root as MeshInstance3D
		if inst == null:
			var children: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
			if not children.is_empty():
				inst = children[0] as MeshInstance3D
		if inst == null:
			continue
		inst.material_override = look
		inst.position.x = CENTRES[i]
		inst.position.y = 0.0
		view.add_child(inst)
		if inst.mesh != null and inst.mesh.get_surface_count() > 0:
			triangles += inst.mesh.surface_get_array_len(0, Mesh.ARRAY_INDEX) / 3
	var camera: Camera3D = Camera3D.new()
	view.add_child(camera)
	camera.fov = 42.0
	camera.look_at_from_position(Vector3(0.0, 12.0, 26.0), Vector3(5.0, 0.0, 0.0))
	camera.current = true
	for i: int in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(out)
	var draw_calls: int = view.get_render_info(
		Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	print("land lineup: %s, %d triangles, %d draw calls" % [out, triangles, draw_calls])
	quit()
