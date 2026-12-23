extends SceneTree
## Pictures of the building looks of one city theme laid out side by side on flat ground. Run:
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tools/shot_themes.gd -- <out dir> <theme> <sheet: homes|flats|offices|tall|industry|shops|all> [width] [night]
## theme is a city theme id, "default" for the classic look, or "mono#rrggbb".

const TILE: float = 8.0

# [base style, tiles x, tiles y, floors, tier, variant]
const SHEETS: Dictionary = {
	"homes": [
		["bungalow", 2, 2, 1, 1, 0], ["bungalow", 2, 2, 1, 2, 1], ["suburban", 2, 2, 2, 2, 2], ["suburban", 2, 2, 2, 3, 3],
		["row_house", 3, 2, 3, 2, 0], ["row_house", 3, 2, 3, 2, 1], ["walkup", 2, 2, 4, 2, 1], ["walkup", 3, 2, 5, 2, 2],
	],
	"tall": [
		["condo_tower", 3, 3, 14, 3, 3], ["condo_tower", 3, 3, 16, 3, 4], ["condo_tower", 3, 3, 18, 3, 2], ["walkup", 3, 3, 10, 2, 0],
		["office_glass", 3, 3, 12, 3, 2], ["office_1930s", 3, 3, 14, 3, 3], ["office_glass", 3, 3, 18, 3, 0], ["office_1930s", 3, 3, 10, 3, 1],
	],
	"flats": [
		["walkup", 2, 2, 5, 2, 0], ["walkup", 3, 2, 6, 2, 1], ["walkup", 2, 2, 7, 2, 2], ["walkup", 3, 3, 9, 2, 3],
		["walkup", 2, 2, 3, 2, 4], ["walkup", 3, 2, 4, 2, 5], ["walkup", 3, 3, 12, 2, 6], ["walkup", 2, 3, 4, 2, 7],
	],
	"offices": [
		["office_glass", 3, 3, 14, 3, 0], ["office_glass", 3, 3, 16, 3, 1], ["office_glass", 3, 3, 18, 3, 2], ["office_glass", 3, 3, 12, 3, 3],
		["office_1930s", 3, 3, 12, 3, 0], ["office_1930s", 3, 3, 10, 3, 1], ["office_1930s", 3, 3, 14, 3, 2], ["office_1930s", 2, 2, 8, 3, 4],
	],
	"industry": [
		["industrial", 3, 2, 1, 1, 0], ["industrial", 3, 3, 2, 2, 1], ["industrial", 2, 2, 1, 1, 0], ["industrial", 3, 2, 2, 2, 1],
		["heavy_works", 3, 3, 2, 2, 0], ["heavy_works", 3, 3, 2, 2, 1], ["heavy_works", 4, 3, 2, 2, 0], ["heavy_works", 4, 3, 3, 2, 1],
	],
	"shops": [
		["main_street_shop", 2, 2, 3, 1, 0], ["main_street_shop", 2, 2, 2, 2, 1], ["main_street_shop", 3, 2, 3, 2, 2], ["convenience_store", 2, 2, 1, 1, 0],
		["main_street_shop", 2, 2, 4, 3, 3], ["convenience_store", 2, 2, 1, 2, 1], ["main_street_shop", 3, 2, 2, 1, 4], ["main_street_shop", 2, 2, 3, 3, 5],
	],
}

var _vp: SubViewport


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	var theme: String = args[1]
	var sheet: String = args[2] if args.size() > 2 else "homes"
	var width: int = int(args[3]) if args.size() > 3 else 1280
	var night: bool = args.size() > 4 and args[4] == "night"
	DirAccess.make_dir_recursive_absolute(out)
	_vp = SubViewport.new()
	_vp.size = Vector2i(width, width * 9 / 16)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	var scene: Node3D = Node3D.new()
	_vp.add_child(scene)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.74, 0.86) if not night else Color(0.04, 0.05, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.72) if not night else Color(0.10, 0.12, 0.2)
	env.ambient_light_energy = 0.9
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
	var gen: BuildingGenerator = BuildingGenerator.new()
	var items: Array = []
	if sheet == "all":
		for k: Variant in ["homes", "tall", "shops"]:
			items.append_array(SHEETS[k] as Array)
	else:
		items = SHEETS[sheet] as Array
	var cols: int = 4
	var gap: float = 40.0
	var ground: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(cols * gap + 60.0, ceil(items.size() / float(cols)) * gap + 60.0)
	ground.mesh = pm
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.44, 0.22)
	ground.material_override = gm
	ground.position = Vector3(((cols - 1) * gap) * 0.5, 0, (ceil(items.size() / float(cols)) - 1.0) * gap * 0.5)
	scene.add_child(ground)
	for i: int in range(items.size()):
		var it: Array = items[i]
		var style: String = str(it[0]) if theme == "default" else "%s:%s" % [theme, str(it[0])]
		var sz: Vector2i = Vector2i(int(it[1]), int(it[2]))
		var pack: Dictionary = gen.get_or_build(style, sz, TILE, int(it[3]), int(it[4]), int(it[5]), false)
		# Drawn the way the game does it, so each building also shows its own colours, roof and windows.
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = pack["full"] as Mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_custom_data(0, BuildingView.own_look(i + 1, "" if theme == "default" else theme))
		var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.position = Vector3(float(i % cols) * gap, 0.0, float(i / cols) * gap)
		scene.add_child(mi)
	var cam: Camera3D = Camera3D.new()
	var lift: float = 1.7 if sheet in ["tall", "offices"] else 1.0
	cam.fov = 28.0
	var rows: float = ceil(items.size() / float(cols))
	var centre: Vector3 = Vector3(((cols - 1) * gap) * 0.5, 8.0, (rows - 1.0) * gap * 0.5)
	scene.add_child(cam)
	cam.position = centre + Vector3(0.0, 80.0 * lift, 108.0 * lift + (rows - 1.0) * 24.0)
	cam.look_at(centre)
	for i: int in range(6):
		await process_frame
	var file: String = "%s/%s_%s%s.png" % [out, theme.replace("#", "_"), sheet, "_night" if night else ""]
	_vp.get_texture().get_image().save_png(file)
	print("shot ", file)
	quit()
