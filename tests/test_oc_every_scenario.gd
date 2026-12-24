class_name TestOCEveryScenario
extends RefCounted
## V3-828 every scenario runs 12 months: each scenario in data/scenarios.json starts on its own seed
## and map and ticks for 12 months without crashing and with funds staying a number.

static func run(assert_fn: Callable) -> void:
	var all: Array[Dictionary] = ScenarioSystem.load_all()
	assert_fn.call(all.size() > 0, "Every scenario: there are scenarios to run")
	for def_v: Variant in all:
		var def: Dictionary = def_v as Dictionary
		var id: String = str(def.get("id", ""))
		var seed: int = int(def.get("seed", 1))
		var size: int = maxi(32, int(def.get("map_size", 192)))
		var world: SimWorld = SimWorld.new(seed, size, size)
		world.funds = int(def.get("start_funds", 50000))
		world.wide.scenario.begin(world, def)
		var months: int = 0
		while months < 12:
			world.tick(30)
			months += 1
			assert_fn.call(!is_nan(float(world.funds)), "Every scenario: %s funds stay a number in month %d (%d)" % [id, months, world.funds])
		assert_fn.call(world.wide.scenario.status in ["", "playing", "won", "lost"], "Every scenario: %s ends in a valid status (%s)" % [id, world.wide.scenario.status])
