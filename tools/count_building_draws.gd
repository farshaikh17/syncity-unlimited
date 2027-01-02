extends SceneTree
## Lists where BuildingView's draw calls come from: groups of instances by name prefix, with surfaces per mesh and instances shown.
## xvfb-run -a godot --path . --script res://tools/count_building_draws.gd -- <save file> [quality 0-3] [zoom step 0-5]
var _vp: SubViewport
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var world: SimWorld = SaveLoad.load_from_file(args[0])
	_vp = SubViewport.new()
	var width: int = int(OS.get_environment("DRAW_W")) if OS.get_environment("DRAW_W") != "" else 1920
	_vp.size = Vector2i(width, width * 9 / 16)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	_vp.add_child(_main)
	for i: int in range(6):
		await process_frame
	world.wide.weather.enabled = false
	_main.call("bind_world", world)
	_main.set("_sim_speed", 0)
	(_main.get_node("MainMenu") as MainMenu).close()
	var settings: GameSettings = _main.get("settings") as GameSettings
	settings.apply_preset((int(args[1]) if args.size() > 1 else 1) as GameSettings.QualityPreset)
	settings.auto_performance = false
	_main.call("_apply_settings", settings)
	var rig: CameraRig = _main.get_node("CameraRig") as CameraRig
	rig.set_city_view(true)
	var focus: Vector3 = _densest(world)
	var step: int = int(args[2]) if args.size() > 2 else 0
	rig.start_at(focus, CameraRig.CITY_ZOOMS[step])
	for i: int in range(10):
		await process_frame
	var groups: Dictionary = {}
	var bv: Node = _main.get_node("BuildingView")
	var models: Dictionary = {}
	_walk(bv, groups, models)
	var keys: Array = groups.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(groups[a]["draws"]) > int(groups[b]["draws"]))
	var total: int = 0
	for k: Variant in keys:
		total += int(groups[k]["draws"])
	print("TOTAL estimated draws in BuildingView: ", total, " (non-shadow passes counted once; shadow casters twice)")
	for k: Variant in keys:
		var g: Dictionary = groups[k]
		print("  %-28s nodes %4d  shown %4d  surfaces/mesh %.1f  draws %5d" % [k, g["nodes"], g["shown"], float(g["surf"]) / maxf(1.0, float(g["nodes"])), g["draws"]])
	print("Distinct owner models with a slot: ", models.size())
	quit(0)


func _walk(n: Node, groups: Dictionary, models: Dictionary) -> void:
	for c: Node in n.get_children():
		if c is MultiMeshInstance3D:
			var m: MultiMeshInstance3D = c as MultiMeshInstance3D
			var mm: MultiMesh = m.multimesh
			if mm == null or mm.mesh == null:
				continue
			var count: int = mm.instance_count if mm.visible_instance_count < 0 else mini(mm.visible_instance_count, mm.instance_count)
			var shown: bool = m.is_visible_in_tree() and count > 0
			var prefix: String = String(m.name).left(String(m.name).find("_") if String(m.name).find("_") > 0 else 12)
			if String(m.name).begins_with("Owner"):
				prefix = String(m.name).left(String(m.name).find("_"))
				models[String(m.name).substr(String(m.name).find("_") + 1)] = true
			if not groups.has(prefix):
				groups[prefix] = {"nodes": 0, "shown": 0, "surf": 0, "draws": 0}
			var g: Dictionary = groups[prefix]
			g["nodes"] += 1
			g["surf"] += mm.mesh.get_surface_count()
			if shown:
				g["shown"] += 1
				var passes: int = 2 if m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 1
				g["draws"] += mm.mesh.get_surface_count() * (1 if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else passes)
		elif c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = c as MeshInstance3D
			var pre: String = "Mesh:" + String(mi.name).left(14)
			if not groups.has(pre):
				groups[pre] = {"nodes": 0, "shown": 0, "surf": 0, "draws": 0}
			var gm: Dictionary = groups[pre]
			gm["nodes"] += 1
			gm["surf"] += mi.mesh.get_surface_count()
			if mi.is_visible_in_tree():
				gm["shown"] += 1
				gm["draws"] += mi.mesh.get_surface_count()
		_walk(c, groups, models)


func _densest(world: SimWorld) -> Vector3:
	var sums: Dictionary = {}
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var cell: Vector2i = (b["origin"] as Vector2i) / 24
		sums[cell] = float(sums.get(cell, 0.0)) + 6.0 + float(b.get("height_m", 6.0))
	var best: Vector2i = Vector2i(world.width, world.height) / 48
	for cell_v: Variant in sums.keys():
		if float(sums[cell_v]) > float(sums.get(best, 0.0)):
			best = cell_v as Vector2i
	return world.terrain.tile_to_world(best.x * 24 + 12, best.y * 24 + 12)
