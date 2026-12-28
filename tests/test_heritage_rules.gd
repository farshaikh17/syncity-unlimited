extends RefCounted

static func run(assert_fn: Callable) -> void:
	var hr: HeritageRules = HeritageRules.new()
	assert_fn.call(int(hr.get_city_totals()["protected_count"]) == 0, "starts with 0 heritage buildings")
	assert_fn.call(is_equal_approx(hr.nearest_heritage_distance(10.0, 10.0), -1.0), "nearest distance is -1.0 when none protected")
	assert_fn.call(hr.get_protected_ids().is_empty(), "protected_ids empty initially")
	assert_fn.call(hr.is_eligible_candidate({"building_id": 1, "x": 0.0, "y": 0.0, "tier": 2, "age_months": 100, "stage": "finished"}) == false, "young building rejected")

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	var c1: Dictionary = {"building_id": 10, "x": 10.0, "y": 10.0, "tier": 2, "age_months": 400, "stage": "finished"}
	var c2: Dictionary = {"building_id": 11, "x": 40.0, "y": 40.0, "tier": 2, "age_months": 400, "stage": "finished"}
	var off1: Dictionary = {}
	for m: int in range(500):
		off1 = hr.evaluate_month([c1], m, rng)
		if not off1.is_empty():
			break
	assert_fn.call(int(off1.get("building_id", -1)) == 10, "first offer generated for building 10")
	var expired: bool = hr.expire_stale_offer(int(off1["offered_month"]) + HeritageRules.OFFER_EXPIRY_MONTHS)
	assert_fn.call(expired == true and bool(hr.get_city_totals()["has_pending_offer"]) == false, "unanswered offer expires after 6 months")
	assert_fn.call(hr.expired_offers_count == 1, "expired_offers_count increments")
	assert_fn.call(hr.is_eligible_candidate(c1) == false, "expired building is never offered twice")

	var off2: Dictionary = {}
	var start_m2: int = int(off1["offered_month"]) + 24
	for m: int in range(start_m2, start_m2 + 600):
		off2 = hr.evaluate_month([c2], m, rng)
		if not off2.is_empty():
			break
	assert_fn.call(int(off2.get("building_id", -1)) == 11, "second offer issued after expiry and cooldown")
	var dec: Dictionary = hr.decide_offer(11, true)
	assert_fn.call(bool(dec["ok"]) == true and bool(dec["protected"]) == true, "building 11 protected")
	assert_fn.call(hr.can_rebuild(11) == false and hr.get_protected_ids() == [11], "protected building locked and listed")
	assert_fn.call(absf(hr.nearest_heritage_distance(40.0, 50.0) - 10.0) < 0.01, "nearest_heritage_distance computes exact 10.0 tiles")
	var t_now: int = int(hr.get_city_totals(int(off2["offered_month"]))["total_monthly_tourists"])
	var t_later: int = int(hr.get_city_totals(int(off2["offered_month"]) + 240)["total_monthly_tourists"])
	assert_fn.call(t_later > t_now, "protected heritage tourists grow as landmark ages 20 years")

	var c_near: Dictionary = {"building_id": 20, "x": 53.0, "y": 40.0, "tier": 2, "age_months": 400, "stage": "finished"}
	var c_far: Dictionary = {"building_id": 21, "x": 90.0, "y": 40.0, "tier": 2, "age_months": 400, "stage": "finished"}
	var off3: Dictionary = {}
	var start_m3: int = int(off2["offered_month"]) + 24
	for m: int in range(start_m3, start_m3 + 600):
		off3 = hr.evaluate_month([c_near, c_far], m, rng)
		if not off3.is_empty():
			break
	assert_fn.call(int(off3.get("building_id", -1)) == 21, "spread-aware ranking selects farther landmark")
	assert_fn.call(bool(hr.decide_offer(21, false)["protected"]) == false, "player can let building 21 go")
	assert_fn.call(hr.is_eligible_candidate(c_far) == false, "declined building 21 never offered twice")

	var too_close: Dictionary = {"building_id": 22, "x": 45.0, "y": 45.0, "tier": 2, "age_months": 600, "stage": "finished"}
	assert_fn.call(hr.is_eligible_candidate(too_close) == false, "too-close candidate rejected")

	var hr_cap: HeritageRules = HeritageRules.new()
	var rng_cap: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_cap.seed = 7
	var far_cands: Array[Dictionary] = []
	for i: int in range(12):
		far_cands.append({"building_id": 100 + i, "x": float(i * 20), "y": 0.0, "tier": (i % 4) + 1, "age_months": 480, "stage": "finished"})
	for m: int in range(2000):
		var off: Dictionary = hr_cap.evaluate_month(far_cands, m, rng_cap)
		if not off.is_empty():
			hr_cap.decide_offer(int(off["building_id"]), true)
	assert_fn.call(int(hr_cap.get_city_totals()["protected_count"]) == HeritageRules.MAX_HERITAGE_PER_CITY, "cap stops at MAX_HERITAGE_PER_CITY")
	assert_fn.call(hr_cap.evaluate_month(far_cands, 3000, rng_cap).is_empty(), "no offers beyond cap")
	assert_fn.call(hr_cap.remove_protected(hr_cap.get_protected_ids()[0]) == true, "remove_protected frees slot cleanly")

	assert_fn.call(HeritageRules.compute_monthly_cost(0) == HeritageRules.BASE_MONTHLY_COST + HeritageRules.COST_PER_TIER, "tier 0 clamps safely")
	assert_fn.call(HeritageRules.compute_monthly_cost(-99) == HeritageRules.compute_monthly_cost(1), "negative tier clamps safely")
	assert_fn.call(HeritageRules.compute_monthly_cost(999999) == HeritageRules.compute_monthly_cost(4), "huge tier clamps safely")
	assert_fn.call(HeritageRules.compute_monthly_tourists(4, 1000000000) == HeritageRules.compute_monthly_tourists(4, 360 + 1200), "huge age bonus caps cleanly")

	var corrupt_prot: Dictionary = {}
	for i: int in range(12):
		corrupt_prot[str(i)] = {"building_id": i, "x": float(i * 20), "y": 0.0}
	var loaded_corrupt: HeritageRules = HeritageRules.from_dict({"protected_buildings": corrupt_prot, "pending_offer": {"building_id": 999}})
	assert_fn.call(int(loaded_corrupt.get_city_totals()["protected_count"]) == HeritageRules.MAX_HERITAGE_PER_CITY, "corrupt save with 12 protected capped at 5")
	assert_fn.call(loaded_corrupt.pending_offer.has("x") and loaded_corrupt.pending_offer.has("monthly_cost"), "corrupt pending_offer sanitized with defaults")

	var saved: Dictionary = hr.to_dict()
	var loaded: HeritageRules = HeritageRules.from_dict(saved)
	assert_fn.call(loaded.get_protected_ids() == hr.get_protected_ids() and loaded.expired_offers_count == hr.expired_offers_count, "to_dict/from_dict preserves state")

	var d1: HeritageRules = HeritageRules.new()
	var d2: HeritageRules = HeritageRules.new()
	var c_det: Array[Dictionary] = [{"building_id": 77, "x": 0.0, "y": 0.0, "tier": 3, "age_months": 600, "stage": "finished"}]
	var det_ok: bool = true
	for m: int in range(200):
		if d1.evaluate_month(c_det, m).is_empty() != d2.evaluate_month(c_det, m).is_empty():
			det_ok = false
			break
	assert_fn.call(det_ok, "deterministic without RNG")
