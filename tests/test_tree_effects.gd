class_name TestTreeEffects
extends RefCounted
## Planted trees clean some air and raise land value nearby, with a cap so covering the map in trees is not an exploit.


static func run(assert_fn: Callable) -> void:
	# 1. Air cleaning with a cap.
	var bare: SimWorld = SimWorld.new(13, 32, 32)
	var wooded: SimWorld = SimWorld.new(13, 32, 32)
	var carpeted: SimWorld = SimWorld.new(13, 32, 32)
	for w: SimWorld in [bare, wooded, carpeted]:
		w.terrain.heights.fill(2.0)
		w.funds = 50000
		w.command_bus.place_service(Vector2i(16, 16), "coal_plant")
	# Plant a small grove near the coal plant in `wooded`.
	var grove: Array[Vector2i] = []
	for y: int in range(12, 16):
		for x: int in range(12, 16):
			grove.append(Vector2i(x, y))
	wooded.command_bus.plant_trees(grove, WideWorld.TREE_SINGLE)
	# Carpet almost the entire map in `carpeted`.
	var all_tiles: Array[Vector2i] = []
	for y: int in range(2, 30):
		for x: int in range(2, 30):
			all_tiles.append(Vector2i(x, y))
	carpeted.command_bus.plant_trees(all_tiles, WideWorld.TREE_FOREST)

	PollutionSystem.step_month(bare)
	PollutionSystem.step_month(wooded)
	PollutionSystem.step_month(carpeted)

	var p_bare: float = bare.pollution_air_layer.get_value(16, 16)
	var p_wooded: float = wooded.pollution_air_layer.get_value(16, 16)
	var p_carpet: float = carpeted.pollution_air_layer.get_value(16, 16)
	assert_fn.call(p_wooded < p_bare, "Planted trees clean nearby air (%.2f < %.2f)" % [p_wooded, p_bare])
	var cap: float = float((bare.tuning.get("pollution", {}) as Dictionary).get("tree_absorb_cap", 10.0))
	assert_fn.call(p_bare - p_carpet <= cap + 0.05, "Air cleaning is capped even when carpeting the map (drop %.2f <= %.2f)" % [p_bare - p_carpet, cap])
	assert_fn.call(p_carpet > p_bare * 0.5, "Heavy coal pollution cannot be erased just by carpeting the map in trees (%.2f vs %.2f)" % [p_carpet, p_bare])

	# 2. Land value boost nearby with a cap.
	var lv_bare: SimWorld = SimWorld.new(17, 32, 32)
	var lv_few: SimWorld = SimWorld.new(17, 32, 32)
	var lv_many: SimWorld = SimWorld.new(17, 32, 32)
	for w: SimWorld in [lv_bare, lv_few, lv_many]:
		w.terrain.heights.fill(2.0)
		w.funds = 50000
	# Plant 2 trees next to (16, 16) in lv_few.
	lv_few.command_bus.plant_trees([Vector2i(15, 16), Vector2i(17, 16)], WideWorld.TREE_SINGLE)
	# Plant a full 9x9 forest around (16, 16) in lv_many (81 tiles).
	var thick: Array[Vector2i] = []
	for y: int in range(12, 21):
		for x: int in range(12, 21):
			thick.append(Vector2i(x, y))
	lv_many.command_bus.plant_trees(thick, WideWorld.TREE_FOREST)

	LandValueSystem.step_base_rows(lv_bare, 0, lv_bare.height)
	LandValueSystem.step_base_rows(lv_few, 0, lv_few.height)
	LandValueSystem.step_base_rows(lv_many, 0, lv_many.height)

	var v_bare: float = lv_bare.land_value_layer.get_value(16, 16)
	var v_few: float = lv_few.land_value_layer.get_value(16, 16)
	var v_many: float = lv_many.land_value_layer.get_value(16, 16)
	var lv_cap: float = float((lv_bare.tuning.get("land_value", {}) as Dictionary).get("tree_bonus_cap", 10.0))
	assert_fn.call(v_few > v_bare, "A few nearby trees raise land value (%.1f > %.1f)" % [v_few, v_bare])
	assert_fn.call(v_many > v_few, "A fuller grove raises land value slightly more up to the cap (%.1f > %.1f)" % [v_many, v_few])
	assert_fn.call(v_many - v_bare <= lv_cap + 0.05, "Land value bonus from trees is capped (gain %.1f <= %.1f)" % [v_many - v_bare, lv_cap])
