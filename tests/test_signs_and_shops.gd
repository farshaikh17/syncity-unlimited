extends RefCounted
## Checks written by Gemini for sim/signs_and_shops.gd.


static func run(assert_fn: Callable) -> void:
	var shops: Array[Dictionary] = SignsAndShops.generate_shop_fronts(200, 2026)
	assert_fn.call(shops.size() == 200, "exact 200 shop fronts")

	var names: Dictionary = {}
	var unique_ok: bool = true
	var colours_ok: bool = true
	var poor_c: int = 0
	var mid_c: int = 0
	var rich_c: int = 0
	var kinds_seen: Dictionary = {}

	for s: Dictionary in shops:
		var nm: String = String(s.get("name", ""))
		if nm.is_empty() or names.has(nm):
			unique_ok = false
		names[nm] = true
		var sc: String = String(s.get("sign_colour", ""))
		var ac: String = String(s.get("awning_colour", ""))
		if not sc.begins_with("#") or sc.length() != 7 or not ac.begins_with("#") or ac.length() != 7:
			colours_ok = false
		var wt: String = String(s.get("wealth_tier", ""))
		if wt == "poor":
			poor_c += 1
		elif wt == "middle":
			mid_c += 1
		elif wt == "rich":
			rich_c += 1
		kinds_seen[String(s.get("kind", ""))] = true

	assert_fn.call(unique_ok, "all 200 names unique")
	assert_fn.call(colours_ok, "all sign and awning hex colours valid")
	assert_fn.call(poor_c == 67, "67 poor shops")
	assert_fn.call(mid_c == 67, "67 middle shops")
	assert_fn.call(rich_c == 66, "66 rich shops")
	assert_fn.call(kinds_seen.size() == 20, "all 20 shop kinds covered")
	assert_fn.call(shops == SignsAndShops.generate_shop_fronts(200, 2026), "deterministic catalog")

	var empty: Array[Dictionary] = []
	assert_fn.call(SignsAndShops.pick_shop_front(1, "bakery", "rich", empty).is_empty(), "empty catalog")
	var picked: Dictionary = SignsAndShops.pick_shop_front(42, "bakery", "rich", shops, 7)
	assert_fn.call(String(picked.get("kind", "")) == "bakery", "picker matches kind")
	assert_fn.call(String(picked.get("wealth_tier", "")) == "rich", "picker matches wealth")
	assert_fn.call(not SignsAndShops.pick_shop_front(-5, "cafe", "unknown", shops, -1).is_empty(), "negative/unknown tier safe")
	assert_fn.call(not SignsAndShops.pick_shop_front(1000000000, "jeweller", "poor", shops, 1000000000).is_empty(), "huge ID safe")
	assert_fn.call(SignsAndShops.generate_shop_fronts(0).is_empty(), "zero count empty")
	assert_fn.call(SignsAndShops.generate_shop_fronts(-50).is_empty(), "negative count empty")
	assert_fn.call(SignsAndShops.generate_shop_fronts(9999).size() == 1000, "huge count capped at 1000")
	assert_fn.call(String(shops[0]["id"]) == "shop_001", "id format")
	assert_fn.call(String(shops[199]["id"]) == "shop_200", "last id format")
	assert_fn.call(not String(shops[0]["sign_style"]).is_empty(), "sign style present")
	assert_fn.call(shops[0].has("has_awning"), "awning flag present")
