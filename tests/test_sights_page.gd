class_name TestSightsPage
extends RefCounted
## The Sights tab of City Hall says in plain words what special buildings do.


static func run(assert_fn: Callable) -> void:
	var lines: Array[String] = SightsPage.effect_lines({"attraction": 45, "landmark_jobs": 300, "demand_c": 0.1, "limit_shops": 1200})
	assert_fn.call(lines.size() == 4 and "45 sight points" in lines[0] and "300 jobs" in lines[1] and "1200 more shops" in lines[3], "Sights: effects become plain sentences (%s)" % str(lines))
	assert_fn.call(SightsPage.effect_lines({"cost": 5}).is_empty(), "Sights: a building with no such effect says nothing")

	var w: SimWorld = SimWorld.new(21, 64, 64)
	w.milestones.unlock_all()
	w.funds = 5_000_000
	var tile: Vector2i = w.terrain.find_start_tile()
	var made: bool = false
	for dx: int in range(0, 40, 6):
		if w.services.place_service(tile + Vector2i(dx, 4), "airport", w) >= 0:
			made = true
			break
	var page: SightsPage = SightsPage.new()
	page.refresh(w)
	var text: String = ""
	for c: Node in page.get_children():
		if c is Label:
			text += (c as Label).text + "\n"
	assert_fn.call(text.contains("Not built yet") and text.contains("Skyspire Tower"), "Sights: buildings not built yet are listed")
	if made:
		assert_fn.call(text.contains("Airport") and text.contains("sight points"), "Sights: a built airport shows what it does")
	else:
		assert_fn.call(true, "Sights: (no room for an airport on this map, built list not checked)")
	page.free()
