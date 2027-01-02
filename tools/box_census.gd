extends SceneTree
## What every building in view is drawn as, and why a building is a plain box: per cause, counted from the camera.
## xvfb-run -a godot --path . --script res://tools/box_census.gd -- <save file> [zoom step 0-5] [quality 0-3]
## Causes: detail (near or middle model, fine), far_textured (far box with its own picture), far_plain (shared single-colour box) split into
## too_far / waiting_to_load / over_model_limit / over_triangle_budget; old_look (no model of ours: why); under_construction.


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var world: SimWorld = SaveLoad.load_from_file(args[0])
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(6):
		await process_frame
	world.wide.weather.enabled = false
	main.call("bind_world", world)
	main.set("_sim_speed", 0)
	(main.get_node("MainMenu") as MainMenu).close()
	var settings: GameSettings = main.get("settings") as GameSettings
	settings.apply_preset((int(args[2]) if args.size() > 2 else 1) as GameSettings.QualityPreset)
	settings.auto_performance = false
	main.call("_apply_settings", settings)
	var rig: CameraRig = main.get_node("CameraRig") as CameraRig
	rig.set_city_view(true)
	var focus: Vector3 = _densest(world)
	rig.start_at(focus, CameraRig.CITY_ZOOMS[int(args[1]) if args.size() > 1 else 1])
	# The models load in the background, one file at a time, in real time: wait until nothing more arrives (at most WAIT_S seconds).
	var bv0: Node = main.get_node("BuildingView")
	var layer0: OwnerBuildingLayer = bv0.get("_owner_layer") as OwnerBuildingLayer
	var end: int = Time.get_ticks_msec() + int(OS.get_environment("WAIT_S") if OS.get_environment("WAIT_S") != "" else "150") * 1000
	var last_count: int = -1
	var quiet: int = 0
	while Time.get_ticks_msec() < end and quiet < 400:
		await process_frame
		OS.delay_msec(8)
		var n: int = layer0.detail_count()
		quiet = quiet + 1 if n == last_count else 0
		last_count = n
	print("detail models loaded: ", last_count, " after ", (Time.get_ticks_msec() - (end - 150000)) / 1000, " s")
	var bv: Node = main.get_node("BuildingView")
	var layer: OwnerBuildingLayer = bv.get("_owner_layer") as OwnerBuildingLayer
	var cam: Camera3D = vp.get_camera_3d()
	var l: Dictionary = OwnerBuildingTable.lod()
	var mid_m: float = float(l.get("mid_m", 450.0)) * layer.quality_factor
	var lens: float = maxf(ViewScale.factor, 0.05)
	var counts: Dictionary = {}
	var seen_owner: Dictionary = {}
	var slots: Array = layer._slot_list
	for si: int in slots.size():
		var slot: Dictionary = slots[si]
		var parts: Array = slot["parts"] as Array
		var near_set: Dictionary = {}
		for pi: int in slot["near_list"] as PackedInt32Array:
			near_set[pi] = true
		var mid_set: Dictionary = {}
		for pi: int in slot["mid_list"] as PackedInt32Array:
			mid_set[pi] = true
		for pi: int in parts.size():
			var p: Dictionary = parts[pi] as Dictionary
			var o: Vector3 = (p["xf"] as Transform3D).origin
			if not cam.is_position_in_frustum(o):
				continue
			seen_owner[int(p.get("bid", -1))] = true
			var d: float = (o + Vector3.UP * 6.0 - cam.global_position).length() / lens
			var cause: String
			if near_set.has(pi):
				cause = "detail_near"
			elif mid_set.has(pi):
				cause = "detail_mid"
			else:
				var kind: String = "far_plain" if bool(slot["generic"]) else "far_textured"
				var why: String
				if d >= mid_m:
					why = "too_far"
				elif bool(slot.get("broken", false)):
					why = "broken_detail"
				elif not slot.has("detail"):
					why = "detail_not_loaded"
				else:
					why = "over_triangle_budget"
				cause = "%s/%s" % [kind, why]
			counts[cause] = int(counts.get(cause, 0)) + 1
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if seen_owner.has(int(b["id"])):
			continue
		var pos: Vector3 = world.terrain.tile_to_world((b["origin"] as Vector2i).x, (b["origin"] as Vector2i).y)
		if not cam.is_position_in_frustum(pos):
			continue
		var cause: String
		if bool(b.get("abandoned", false)):
			cause = "old_look/abandoned"
		elif not OwnerBuildingTable.theme_allowed(str(b.get("theme", ""))):
			cause = "old_look/city_look_%s" % str(b.get("theme", ""))
		elif int(b.get("zone_cat", 0)) not in [1, 2, 3]:
			cause = "old_look/not_a_zone_building_cat%d" % int(b.get("zone_cat", 0))
		elif str(b.get(OwnerNeighbours.KEY, "")).is_empty() and bv.call("_owner_model_for", b) == "":
			cause = "old_look/no_model_for_%s" % str(b.get("kind", ""))
		else:
			cause = "other"
		counts[cause] = int(counts.get(cause, 0)) + 1
	var keys: Array = counts.keys()
	keys.sort()
	var total: int = 0
	for k: Variant in keys:
		total += int(counts[k])
	print("CENSUS %s zoom %d: %d buildings in view, %d models in slots, camera height %.0f m" % [args[0].get_file(), int(args[1]) if args.size() > 1 else 1, total, slots.size(), cam.global_position.y])
	for k: Variant in keys:
		print("  %-40s %5d  %4.1f%%" % [k, int(counts[k]), 100.0 * float(counts[k]) / maxf(1.0, float(total))])
	quit(0)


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
