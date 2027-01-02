extends SceneTree
## How often neighbours repeat: the old choice (the building's number only) against the new one (OwnerNeighbours), on saved cities.
## godot --headless --path . --script res://tools/repeat_report.gd -- assets/showcase/grown_eldermark.city [more saves]
## Prints, per city: buildings, the share that has the same model within four plots, the share whose touching neighbour has the
## same colour, models used, seconds the choice took, and a few buildings to compare the models' descriptions.


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	for path: String in OS.get_cmdline_user_args():
		var world: SimWorld = LookCity.build() if path == "@look" else SaveLoad.load_from_file(path)
		if world == null:
			print("cannot load ", path)
			continue
		OwnerBuildingTable.set_city_seed(world.seed_value)
		var ids: Array = world.buildings.keys()
		ids.sort()
		var eligible: Array[Dictionary] = []
		for id_v: Variant in ids:
			var b: Dictionary = world.buildings[id_v] as Dictionary
			b.erase(OwnerNeighbours.KEY)
			if OwnerNeighbours._wants_model(b):
				eligible.append(b)
		var t0: int = Time.get_ticks_msec()
		var old: Dictionary = {}
		for b: Dictionary in eligible:
			old[int(b["id"])] = OwnerBuildingTable.pick_loadable(int(b["zone_cat"]), int(b.get("density", 1)), int(b.get("tier", 1)), str(b.get("kind", "")), false, int(b["id"]), 0, float(b.get("height_m", -1.0)), mini((b["size"] as Vector2i).x, (b["size"] as Vector2i).y))
		var t_old: float = float(Time.get_ticks_msec() - t0) / 1000.0
		var picker: OwnerNeighbours = OwnerNeighbours.new()
		picker.setup(world)
		t0 = Time.get_ticks_msec()
		picker.prepare(func(_b: Dictionary) -> bool: return false)
		var t_new: float = float(Time.get_ticks_msec() - t0) / 1000.0
		var fresh: Dictionary = {}
		for b: Dictionary in eligible:
			fresh[int(b["id"])] = str(b.get(OwnerNeighbours.KEY, ""))
		print("== %s: %d buildings with a model, %d people" % [path.get_file(), eligible.size(), _people(world)])
		_report("before", eligible, old, t_old)
		_report("after ", eligible, fresh, t_new)
		print("   near repeats allowed because no other model was left: ", picker.relaxed)
	quit(0)


func _report(label: String, eligible: Array[Dictionary], models: Dictionary, seconds: float) -> void:
	var repeat: int = 0
	var touching_same: int = 0
	var touching_pairs: int = 0
	var used: Dictionary = {}
	for i: int in eligible.size():
		var a: Dictionary = eligible[i]
		var ma: String = str(models[int(a["id"])])
		used[ma] = true
		var ra: Rect2i = OwnerNeighbours._rect(a)
		var ca: Vector2 = Vector2(ra.position) + Vector2(ra.size) * 0.5
		var found: bool = false
		for j: int in eligible.size():
			if i == j:
				continue
			var b: Dictionary = eligible[j]
			var rb: Rect2i = OwnerNeighbours._rect(b)
			var cb: Vector2 = Vector2(rb.position) + Vector2(rb.size) * 0.5
			var d: float = maxf(absf(ca.x - cb.x), absf(ca.y - cb.y))
			if d > 60.0:
				continue
			var mb: String = str(models[int(b["id"])])
			var limit: float = float(OwnerNeighbours.PLOTS_APART * maxi(OwnerNeighbours.MIN_PLOT_TILES, maxi(OwnerNeighbours._plot_tiles(a), OwnerNeighbours._plot_tiles(b))))
			if d <= limit and ma == mb and not ma.is_empty():
				found = true
			var gap: float = maxf(absf(ca.x - cb.x) - float(ra.size.x + rb.size.x) * 0.5, absf(ca.y - cb.y) - float(ra.size.y + rb.size.y) * 0.5)
			if j > i and gap <= 2.0 and not ma.is_empty() and not mb.is_empty():
				touching_pairs += 1
				if OwnerModels.similar_colour(OwnerModels.model_colour(ma), OwnerModels.model_colour(mb)):
					touching_same += 1
		if found:
			repeat += 1
	print("   %s: same model within 4 plots %.1f%% of buildings; same colour side by side %.1f%% of %d pairs; %d models used; %.2f s" % [label, 100.0 * float(repeat) / maxf(1.0, float(eligible.size())), 100.0 * float(touching_same) / maxf(1.0, float(touching_pairs)), touching_pairs, used.size(), seconds])


func _people(world: SimWorld) -> int:
	var n: int = 0
	for b_v: Variant in world.buildings.values():
		n += int((b_v as Dictionary).get("residents", 0))
	return n
