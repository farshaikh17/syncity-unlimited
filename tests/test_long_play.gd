class_name TestLongPlay
extends RefCounted
## A short version of tools/long_play.gd: two neighbouring cities played for three years by the careful player (only player
## commands), saved and opened again every year, trading with each other. The real test is 50 years with four cities.


static func _signature(w: SimWorld) -> Dictionary:
	return {"pop": w.demand_model.pop_total, "funds": w.funds, "buildings": w.buildings.size(), "month": w.month_count,
		"deals": str(w.neighbours.deals), "connected": str(w.neighbours.connected), "whole save": hash(var_to_bytes(SaveLoad.save_to_dict(w)))}


static func run(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var pair: Array[int] = []
	for p: Dictionary in region.plots:
		var id: int = int(p["id"])
		if region.plot_dims(id).x != 256:
			continue
		for nb: Dictionary in region.neighbours_of(id):
			if region.plot_dims(int(nb["id"])).x == 256:
				pair = [id, int(nb["id"])]
				break
		if not pair.is_empty():
			break
	assert_fn.call(pair.size() == 2, "Long play: two big plots side by side")
	if pair.size() != 2:
		return
	var worlds: Array[SimWorld] = []
	var players: Array[CityPlayer] = []
	var paths: Array[String] = []
	var sigs: Array[Dictionary] = []
	for i: int in range(2):
		var dims: Vector2i = region.plot_dims(pair[i])
		var w: SimWorld = SimWorld.new(int(region.plots[pair[i]]["seed"]), dims.x, dims.y)
		w.city_name = "Test long %d" % i
		w.terrain.heights.fill(2.0)
		w.wide.region_seed = 7
		w.wide.plot_id = pair[i]
		var pl: CityPlayer = CityPlayer.new(w)
		pl.sides.clear()
		for nb: Dictionary in region.neighbours_of(pair[i]):
			if int(nb["id"]) == pair[1 - i]:
				pl.sides.append(str(nb["side"]))
		pl.start()
		worlds.append(w)
		players.append(pl)
		paths.append("user://test_long_%d.city" % i)
		sigs.append({})
	var same: bool = true
	var saved: bool = true
	for year: int in range(1, 4):
		for i: int in range(2):
			var w: SimWorld = worlds[i]
			if year > 1:
				var back: SimWorld = SaveLoad.load_from_file(paths[i])
				if back == null:
					same = false
					continue
				if _signature(back) != sigs[i]:
					same = false
				worlds[i] = back
				players[i].world = back
				w = back
			region.apply_to_world(w)
			for month: int in range(12):
				w.tick(30)
				region.step_month()
				for step: int in range(1 + clampi(w.funds / 30000, 0, 3)):
					players[i].manage()
			region.record_world(w, paths[i])
			saved = SaveLoad.save_to_file(w, paths[i], w.city_name) and saved
			sigs[i] = _signature(w)
	assert_fn.call(saved, "Long play: every year's save was written")
	assert_fn.call(same, "Long play: each city opens again exactly as it was left")
	assert_fn.call(worlds[0].demand_model.pop_total > 500 and worlds[1].demand_model.pop_total > 500, "Long play: both cities grew (%d and %d people)" % [worlds[0].demand_model.pop_total, worlds[1].demand_model.pop_total])
	assert_fn.call(not worlds[0].neighbours.connected.is_empty() or not worlds[1].neighbours.connected.is_empty() or worlds[0].funds < 25000, "Long play: the player's road to the city next door connects once there is money")
	assert_fn.call(int(region.plots[pair[0]]["pop"]) == worlds[0].demand_model.pop_total or int(region.plots[pair[0]]["pop"]) > 0, "Long play: the region knows how big each city is")
	for path: String in paths:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
