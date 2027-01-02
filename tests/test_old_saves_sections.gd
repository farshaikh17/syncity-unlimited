class_name TestOldSavesSections
extends RefCounted
## Old saved cities lack whatever was added later. Drop each saved part of a played city in turn, as an older game would have
## saved it, and the city must still open with its people and money and then run.


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	var people: int = w.demand_model.pop_total
	var homes: int = w.buildings.size()
	var funds: int = w.funds
	var data: Dictionary = SaveLoad.save_to_dict(w)
	check.call(people > 0 and homes > 0, "Old saves: the test city has people (%d) and homes (%d)" % [people, homes])
	var runtime: Dictionary = data.get("runtime", {}) as Dictionary
	check.call(runtime.size() > 10, "Old saves: the save has %d saved parts" % runtime.size())
	var bad: Array[String] = []
	var parts: Array = runtime.keys()
	parts.sort()
	for part_v: Variant in parts:
		var part: String = str(part_v)
		var old: Dictionary = data.duplicate()
		var old_runtime: Dictionary = runtime.duplicate()
		old_runtime.erase(part)
		old["runtime"] = old_runtime
		var loaded: SimWorld = SaveLoad.load_from_dict(old)
		if loaded == null or loaded.buildings.size() != homes:
			bad.append(part + " (did not open)")
			continue
		if loaded.funds != funds:
			bad.append(part + " (money changed)")
			continue
		for i: int in range(30):
			loaded.tick()
		if loaded.buildings.size() < homes - 2:
			bad.append(part + " (city shrank)")
	check.call(bad.is_empty(), "Old saves: the city opens and runs without any one saved part. Trouble with: %s" % ", ".join(bad))
	# A save of an older format with nothing but the map still opens.
	var bare: Dictionary = data.duplicate()
	bare.erase("runtime")
	var from_bare: SimWorld = SaveLoad.load_from_dict(bare)
	check.call(from_bare != null and from_bare.buildings.size() == homes, "Old saves: a save with no saved parts at all still opens its buildings")
