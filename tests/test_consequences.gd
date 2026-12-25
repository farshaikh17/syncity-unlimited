class_name TestConsequences
extends RefCounted
## Consequences knows price, upkeep, benefits and risks for a placement.

static func run(assert_fn: Callable) -> void:
	print("--- TestConsequences ---")
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.terrain.heights.fill(40.0)
	# High dry ground: no flood, no water beside.
	var c: Dictionary = Consequences.of(world, "coal_plant", Vector2i(10, 10))
	assert_fn.call(c["price"] == 4000, "Coal plant price matches data")
	assert_fn.call(c["monthly_upkeep"] == 120, "Coal plant upkeep matches data")
	assert_fn.call(c["benefits"]["power"] == 200, "Coal plant makes power")
	assert_fn.call(c["benefits"]["water"] == 0, "Coal plant makes no water")
	assert_fn.call(c["big"] == false, "A 4,000 building is not big")
	# Every benefit key is present, even when zero.
	for key: String in ["power", "water", "jobs", "visitors", "land_value", "happiness", "homes_reached"]:
		assert_fn.call(c["benefits"].has(key), "Benefits has %s" % key)
	# Risks are real, from the place, with plain words.
	var risk_names: Array[String] = []
	for r: Dictionary in c["risks"]:
		risk_names.append(str(r["name"]))
		assert_fn.call(r["chance"] in ["low", "medium", "high"], "Risk chance is plain words")
		assert_fn.call(not str(r["what"]).is_empty(), "Risk says what is damaged")
	assert_fn.call(risk_names.has("Fire"), "A coal plant carries a fire risk")
	assert_fn.call(not risk_names.has("Flood"), "High ground has no flood risk")
	# A water source makes water, not power.
	var w: Dictionary = Consequences.of(world, "water_tower", Vector2i(10, 10))
	assert_fn.call(w["benefits"]["water"] == 100, "Water tower makes water")
	assert_fn.call(w["benefits"]["power"] == 0, "Water tower makes no power")
	# Low ground brings a high flood risk.
	world.terrain.heights.fill(1.0)
	var low: Dictionary = Consequences.of(world, "coal_plant", Vector2i(10, 10))
	var flood: Dictionary = {}
	for r: Dictionary in low["risks"]:
		if str(r["name"]) == "Flood":
			flood = r
	assert_fn.call(flood.has("chance"), "Low ground reports a flood chance")
	assert_fn.call(str(flood["chance"]) == "high", "Ground just above the sea is a high flood risk")
	# High ground has no flood risk.
	world.terrain.heights.fill(40.0)
	var high: Dictionary = Consequences.of(world, "coal_plant", Vector2i(10, 10))
	var any_flood: bool = false
	for r: Dictionary in high["risks"]:
		if str(r["name"]) == "Flood":
			any_flood = true
	assert_fn.call(not any_flood, "High ground has no flood risk")
	# The most expensive things are big; cheap ones are not.
	var tether: Dictionary = Consequences.of(world, "sky_tether", Vector2i(10, 10))
	assert_fn.call(tether["big"] == true, "A sky tether is big")
	assert_fn.call(tether["price"] == 500000, "Sky tether price matches data")
	assert_fn.call(Consequences.of(world, "police_station", Vector2i(10, 10))["big"] == false, "A police station is not big")
	# The planner reports the same consequence on its draft: one estimator, not two.
	var plan: PlanMode = PlanMode.new(world)
	assert_fn.call(plan.consequences("coal_plant", Vector2i(10, 10))["price"] == 4000, "Plan mode reports the coal plant price")
	assert_fn.call(plan.consequences("coal_plant", Vector2i(10, 10))["big"] == false, "Plan mode reuses Consequences for big")
