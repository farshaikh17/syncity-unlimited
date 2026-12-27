extends RefCounted

static func run(assert_fn: Callable) -> void:
	var b: BuildingLife = BuildingLife.new(42, 1, 2)
	var s0: Dictionary = b.get_snapshot()
	assert_fn.call(str(s0["stage"]) == "empty" and is_equal_approx(float(s0["height_m"]), 0.0), "new plot starts empty at 0 m")
	assert_fn.call(is_equal_approx(float(s0["stage_progress"]), 0.0), "initial stage_progress is 0.0")
	assert_fn.call(int(s0["months_remaining"]) == int(s0["duration_months"]), "initial months_remaining equals full duration")
	assert_fn.call(bool(s0["show_scaffolding"]) == false and bool(s0["show_crane"]) == false, "empty plot has no scaffolding or crane")

	var rich_villa: BuildingLife = BuildingLife.new(100, 1, 3)
	var poor_tower: BuildingLife = BuildingLife.new(100, 3, 1)
	assert_fn.call(poor_tower.target_height_m > rich_villa.target_height_m * 2.0, "poor tower stands much taller than rich villa")
	assert_fn.call(rich_villa.stage_duration("finished", 1, 3) > rich_villa.stage_duration("finished", 1, 1), "richer buildings stay finished longer than poorer ones")
	assert_fn.call(rich_villa.wealth == 3 and poor_tower.wealth == 1, "wealth tracked independently of tier")

	var her: BuildingLife = BuildingLife.new(77, 2, 3)
	her.stage = BuildingLife.STAGE_WORN
	her.months_in_stage = her.stage_duration(BuildingLife.STAGE_WORN)
	her.step_month(0.95, true)
	assert_fn.call(her.stage == "finished", "protected worn building renovates to finished instead of tearing down")
	assert_fn.call(her.tier == 2 and her.rebuild_count == 0, "protected building does not rebuild bigger")
	assert_fn.call(her.renovation_count == 1, "renovation count increments on heritage refresh")
	her.stage = BuildingLife.STAGE_WORN
	her.months_in_stage = her.stage_duration(BuildingLife.STAGE_WORN)
	her.step_month(-0.8, true)
	assert_fn.call(her.stage == "finished", "protected building resists abandonment under negative demand")

	var t4: BuildingLife = BuildingLife.new(88, 4, 3)
	t4.stage = BuildingLife.STAGE_WORN
	t4.months_in_stage = t4.stage_duration(BuildingLife.STAGE_WORN)
	t4.step_month(0.30, false)
	assert_fn.call(t4.stage == "finished" and t4.renovation_count == 1, "Tier 4 skyscraper renovates under healthy demand")
	assert_fn.call(t4.tier == 4, "Tier 4 stays at MAX_TIER")
	t4.stage = BuildingLife.STAGE_SCAFFOLDING
	assert_fn.call(t4.show_scaffolding() == true and t4.show_crane() == true, "Tier 4 scaffolding shows both scaffolding and crane")
	var t1: BuildingLife = BuildingLife.new(88, 1, 1)
	t1.stage = BuildingLife.STAGE_SCAFFOLDING
	assert_fn.call(t1.show_scaffolding() == true and t1.show_crane() == false, "Tier 1 scaffolding hides crane")

	var p_a: BuildingLife = BuildingLife.new(999, 1, 1)
	var p_b: BuildingLife = BuildingLife.new(999, 1, 1)
	var same: bool = true
	for _m: int in range(240):
		var sa: Dictionary = p_a.step_month(0.8, false)
		var sb: Dictionary = p_b.step_month(0.8, false)
		if str(sa["stage"]) != str(sb["stage"]) or not is_equal_approx(float(sa["height_m"]), float(sb["height_m"])):
			same = false
			break
	assert_fn.call(same, "identical plot_id produces identical 20-year lifecycle")
	assert_fn.call(p_a.rebuild_count >= 1 and p_a.tier >= 2, "booming demand triggers rebuilt_bigger")

	var p_dec: BuildingLife = BuildingLife.new(55, 2, 1)
	p_dec.stage = BuildingLife.STAGE_WORN
	p_dec.months_in_stage = p_dec.stage_duration(BuildingLife.STAGE_WORN)
	p_dec.step_month(-0.5, false)
	assert_fn.call(p_dec.stage == "empty_building", "negative demand abandons worn building")
	for _i: int in range(40):
		p_dec.step_month(-0.5, false)
	assert_fn.call(p_dec.stage == "empty" and p_dec.tier == 1, "prolonged bust clears abandoned lot to empty tier 1")
	var p_re: BuildingLife = BuildingLife.new(56, 2, 2)
	p_re.stage = BuildingLife.STAGE_EMPTY_BUILDING
	p_re.step_month(0.4, false)
	assert_fn.call(p_re.stage == "worn", "demand recovery reoccupies empty_building")

	var b_zero: BuildingLife = BuildingLife.new(0, 0, 0)
	assert_fn.call(b_zero.tier == 1 and b_zero.wealth == 1, "zero tier/wealth clamp to 1")
	var b_neg: BuildingLife = BuildingLife.new(-123456, -99, -5)
	assert_fn.call(b_neg.tier == 1 and b_neg.wealth == 1 and b_neg.target_height_m > 0.0, "negative inputs clamp safely")
	var b_huge: BuildingLife = BuildingLife.new(999999999, 999, 999)
	assert_fn.call(b_huge.tier == BuildingLife.MAX_TIER and b_huge.wealth == BuildingLife.MAX_WEALTH, "huge tier/wealth clamp to max")
	b_huge.step_month(1000000.0, false)
	b_huge.step_month(-1000000.0, false)
	assert_fn.call(BuildingLife.VALID_STAGES.has(b_huge.stage), "huge positive/negative demands stay valid")
	assert_fn.call(b_huge.stage_progress() >= 0.0 and b_huge.stage_progress() <= 1.0, "stage_progress always in [0, 1]")
	assert_fn.call(b_huge.months_remaining() >= 0, "months_remaining never negative")

	var orig: BuildingLife = BuildingLife.new(314, 2, 3)
	for _i: int in range(180):
		orig.step_month(0.7, false)
	var restored: BuildingLife = BuildingLife.from_dict(orig.to_dict())
	assert_fn.call(restored.stage == orig.stage and restored.tier == orig.tier and restored.wealth == orig.wealth and restored.renovation_count == orig.renovation_count, "to_dict/from_dict roundtrip is exact")
	var so: Dictionary = orig.step_month(0.7, false)
	var sr: Dictionary = restored.step_month(0.7, false)
	assert_fn.call(str(sr["stage"]) == str(so["stage"]) and is_equal_approx(float(sr["height_m"]), float(so["height_m"])), "restored plot continues identically")
	var bad: BuildingLife = BuildingLife.from_dict({"plot_id": -5, "tier": -10, "wealth": 99, "stage": "bogus", "months_in_stage": -3})
	assert_fn.call(bad.stage == "empty" and bad.wealth == 3 and bad.months_in_stage == 0, "corrupt dict sanitized safely")
	var b_rb: BuildingLife = BuildingLife.new(12, 2, 2)
	b_rb.stage = BuildingLife.STAGE_REBUILT_BIGGER
	assert_fn.call(b_rb.show_scaffolding() == true and b_rb.show_crane() == true, "rebuilt_bigger shows scaffolding and crane")
