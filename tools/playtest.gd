extends SceneTree
## Drives SimWorld purely via player commands (never spawn_building) for 10 years and prints a balance table.
## Run: godot --headless --path . --script res://tools/playtest.gd

func _init() -> void:
	var world: SimWorld = SimWorld.new(42, 128, 128)
	world.terrain.heights.fill(2.0)
	for x_w: int in range(44, 84):
		for y_w: int in range(88, 94):
			world.terrain.set_corner_height(x_w, y_w, -4.0)
	world.water_bonus_layer = LandValueSystem.build_water_bonus_layer(world.terrain, 40.0, 4)

	# Year 0: starter hamlet using default $50,000 funds and locked milestones.
	world.command_bus.place_road(Vector2i(50, 60), Vector2i(78, 60), "street")
	world.command_bus.place_road(Vector2i(50, 66), Vector2i(78, 66), "street")
	world.command_bus.place_road(Vector2i(58, 54), Vector2i(58, 72), "street")
	world.command_bus.place_road(Vector2i(70, 54), Vector2i(70, 72), "street")
	world.command_bus.place_service(Vector2i(46, 60), "wind_turbine")
	world.command_bus.place_service(Vector2i(46, 62), "wind_turbine")
	world.command_bus.place_service(Vector2i(46, 64), "wind_turbine")
	world.command_bus.place_service(Vector2i(48, 60), "water_tower")
	for px: int in range(47, 79):
		world.command_bus.place_service(Vector2i(px, 60), "power_line")
		world.command_bus.place_service(Vector2i(px, 66), "power_line")
		world.command_bus.place_service(Vector2i(px, 60), "water_pipe")
		world.command_bus.place_service(Vector2i(px, 66), "water_pipe")
	for py: int in range(54, 73):
		world.command_bus.place_service(Vector2i(58, py), "power_line")
		world.command_bus.place_service(Vector2i(70, py), "power_line")
		world.command_bus.place_service(Vector2i(58, py), "water_pipe")
		world.command_bus.place_service(Vector2i(70, py), "water_pipe")
	# Separate R and I cleanly so starter homes don't sit directly in industry smog.
	world.command_bus.zone_area(Rect2i(59, 61, 10, 4), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(59, 55, 10, 4), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(59, 67, 10, 4), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.zone_area(Rect2i(50, 61, 7, 4), Zones.Type.INDUSTRIAL_LOW)
	world.command_bus.place_service(Vector2i(62, 59), "park")

	print("| Year | Pop | Jobs C | Jobs I | Funds | Net/mo | Abandoned | Milestone | Top Complaints |")
	print("|---:|---:|---:|---:|---:|---:|---:|---|---|")

	var police_built: bool = false
	var fire_built: bool = false
	var clinic_built: bool = false
	var school_built: bool = false
	var expanded_m: bool = false

	for yr: int in range(1, 11):
		world.tick(360)
		if world.milestones.is_unlocked("police_station") and not police_built and world.funds >= 1500:
			police_built = world.command_bus.place_service(Vector2i(71, 61), "police_station")
		if world.milestones.is_unlocked("fire_station") and not fire_built and world.funds >= 1500:
			fire_built = world.command_bus.place_service(Vector2i(71, 67), "fire_station")
		if world.milestones.is_unlocked("health_clinic") and not clinic_built and world.funds >= 1500:
			clinic_built = world.command_bus.place_service(Vector2i(74, 61), "health_clinic")
		if world.milestones.is_unlocked("elementary_school") and not school_built and world.funds >= 1500:
			school_built = world.command_bus.place_service(Vector2i(74, 67), "elementary_school")
		if world.milestones.is_unlocked("zone_medium") and not expanded_m and world.funds >= 8000:
			world.command_bus.place_road(Vector2i(50, 72), Vector2i(78, 72), "road")
			for px: int in range(50, 79):
				world.command_bus.place_service(Vector2i(px, 72), "power_line")
				world.command_bus.place_service(Vector2i(px, 72), "water_pipe")
			world.command_bus.zone_area(Rect2i(71, 55, 7, 4), Zones.Type.RESIDENTIAL_MEDIUM)
			world.command_bus.zone_area(Rect2i(71, 68, 7, 3), Zones.Type.COMMERCIAL_MEDIUM)
			world.command_bus.place_service(Vector2i(44, 66), "wind_turbine")
			world.command_bus.place_service(Vector2i(45, 66), "power_line")
			expanded_m = true
		var aband: int = 0
		var complaints: Dictionary = {}
		for b_v: Variant in world.buildings.values():
			var b: Dictionary = b_v as Dictionary
			var o: Vector2i = b["origin"] as Vector2i
			if bool(b.get("abandoned", false)):
				aband += 1
			var insp: Dictionary = world.get_building_inspection(o.x, o.y)
			for p: String in (insp.get("problems", []) as Array):
				complaints[p] = int(complaints.get(p, 0)) + 1
		var top_str: String = _format_complaints(complaints)
		print("| %d | %d | %d | %d | $%d | $%d | %d | %s | %s |" % [
			yr,
			world.demand_model.pop_total,
			world.demand_model.jobs_c,
			world.demand_model.jobs_i,
			world.funds,
			world.budget.last_net,
			aband,
			world.milestones.current_name,
			top_str,
		])
	quit(0)


func _format_complaints(counts: Dictionary) -> String:
	if counts.is_empty():
		return "None"
	var items: Array[Dictionary] = []
	for k_v: Variant in counts.keys():
		items.append({"k": str(k_v), "v": int(counts[k_v])})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["v"]) > int(b["v"]))
	var parts: Array[String] = []
	for i: int in range(mini(3, items.size())):
		parts.append("%s (%d)" % [str(items[i]["k"]), int(items[i]["v"])])
	return ", ".join(parts)
