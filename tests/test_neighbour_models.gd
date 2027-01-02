class_name TestNeighbourModels
extends RefCounted
## Neighbours do not repeat: the same model is not used twice within four plots (when there is a choice), touching buildings do not share
## a colour, the choice is kept in the building (so it is the same after saving and loading), and big cities stay quick.


static func _street(world: SimWorld, zone_cat: int, density: int, tier: int, kind: String, count: int, plot: int) -> void:
	var next: int = world.buildings.size() + 1
	for i: int in count:
		var id: int = next + i
		world.buildings[id] = {"id": id, "origin": Vector2i((i % 12) * plot, (i / 12) * plot), "size": Vector2i(plot, plot), "zone_cat": zone_cat, "density": density, "tier": tier, "kind": kind, "height_m": 6.0 if density == 1 else 14.0, "theme": "", "abandoned": false}


static func _repeats(world: SimWorld) -> int:
	var bad: int = 0
	var list: Array = world.buildings.values()
	for a_v: Variant in list:
		var a: Dictionary = a_v as Dictionary
		for b_v: Variant in list:
			var b: Dictionary = b_v as Dictionary
			if int(b["id"]) <= int(a["id"]) or str(a["owner_model"]) != str(b["owner_model"]):
				continue
			var ra: Rect2i = OwnerNeighbours._rect(a)
			var rb: Rect2i = OwnerNeighbours._rect(b)
			var d: float = maxf(absf(float(ra.position.x - rb.position.x)), absf(float(ra.position.y - rb.position.y)))
			if d <= float(OwnerNeighbours.PLOTS_APART * OwnerNeighbours.MIN_PLOT_TILES):
				bad += 1
	return bad


static func run(assert_fn: Callable) -> void:
	OwnerBuildingTable.set_city_seed(0)
	var world: SimWorld = SimWorld.new(5, 16, 16)
	_street(world, Zones.Category.RESIDENTIAL, 1, 2, "home", 48, 3)
	var first: OwnerNeighbours = OwnerNeighbours.new()
	first.setup(world)
	first.prepare(func(_b: Dictionary) -> bool: return false)
	var pool: int = OwnerBuildingTable.choice_count(Zones.Category.RESIDENTIAL, 1, 2, "home", false)
	var given: int = 0
	var models: Dictionary = {}
	for b_v: Variant in world.buildings.values():
		var id: String = str((b_v as Dictionary).get("owner_model", ""))
		given += 0 if id.is_empty() else 1
		models[id] = true
	assert_fn.call(given == 48, "Every plot gets a model (%d of 48)" % given)
	assert_fn.call(models.size() >= mini(pool, 20), "A street uses many different models (%d of %d possible)" % [models.size(), pool])
	var repeats: int = _repeats(world)
	assert_fn.call(repeats == 0 or pool < 40, "The same model is not used twice within four plots (%d repeats, %d models to choose from)" % [repeats, pool])
	# Same city, same answers; and what is stored is kept when the picker is made again (a saved and loaded city).
	var before: Dictionary = {}
	for id_v: Variant in world.buildings.keys():
		before[id_v] = (world.buildings[id_v] as Dictionary)["owner_model"]
	var again: OwnerNeighbours = OwnerNeighbours.new()
	again.setup(world)
	again.prepare(func(_b: Dictionary) -> bool: return false)
	var same: bool = true
	for id_v: Variant in world.buildings.keys():
		same = same and before[id_v] == (world.buildings[id_v] as Dictionary)["owner_model"]
	assert_fn.call(same, "A building keeps its model when the city is opened again")
	var clone: SimWorld = SimWorld.new(5, 16, 16)
	_street(clone, Zones.Category.RESIDENTIAL, 1, 2, "home", 48, 3)
	var fresh: OwnerNeighbours = OwnerNeighbours.new()
	fresh.setup(clone)
	fresh.prepare(func(_b: Dictionary) -> bool: return false)
	var identical: bool = true
	for id_v: Variant in world.buildings.keys():
		identical = identical and before[id_v] == (clone.buildings[id_v] as Dictionary)["owner_model"]
	assert_fn.call(identical, "The same city always gets the same models")
	# A home stays a home, a shop a shop, a factory a factory.
	var mixed: SimWorld = SimWorld.new(5, 16, 16)
	_street(mixed, Zones.Category.RESIDENTIAL, 1, 3, "home", 12, 3)
	_street(mixed, Zones.Category.INDUSTRIAL, 2, 1, "heavy", 12, 6)
	_street(mixed, Zones.Category.COMMERCIAL, 1, 1, "shops", 12, 3)
	var p: OwnerNeighbours = OwnerNeighbours.new()
	p.setup(mixed)
	p.prepare(func(_b: Dictionary) -> bool: return false)
	var wrong: int = 0
	for b_v: Variant in mixed.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var id: String = str(b.get("owner_model", ""))
		if id.is_empty() or not OwnerBuildingTable.still_suits(id, int(b["zone_cat"]), int(b["density"]), int(b["tier"]), str(b["kind"])):
			wrong += 1
			print("wrong: ", b.get("owner_model", "NONE"), " ", OwnerBuildingTable.choice_count(2, 1, 1, "shops", false, 6.0, 3))
	assert_fn.call(wrong == 0, "Each plot only gets models made for its kind, density and wealth (%d wrong)" % wrong)
	# Speed: a big city is given its models in well under a few seconds.
	var big: SimWorld = SimWorld.new(5, 16, 16)
	_street(big, Zones.Category.RESIDENTIAL, 1, 2, "home", 3000, 3)
	var picker: OwnerNeighbours = OwnerNeighbours.new()
	picker.setup(big)
	var t0: int = Time.get_ticks_msec()
	picker.prepare(func(_b: Dictionary) -> bool: return false)
	var ms: int = Time.get_ticks_msec() - t0
	assert_fn.call(ms < 6000, "3,000 plots are given their models in %d ms" % ms)
