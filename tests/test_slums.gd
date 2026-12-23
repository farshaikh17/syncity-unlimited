class_name TestSlums
extends RefCounted
## Slums (V3-212): simple homes near work when many people have none.


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	var s: SlumSystem = w.slums
	w.housing.homeless = 10
	s.step(w)
	check.call(s.homes.is_empty(), "Slums: a few people without a home start none")
	w.housing.homeless = 300
	for b: Dictionary in w.buildings.values():
		if int(b["zone_cat"]) == Zones.Category.RESIDENTIAL:
			w.housing.places = [{"tile": b["origin"], "people": 8}]
			break
	for i: int in range(4):
		s.step(w)
	var first: int = s.homes.size()
	check.call(first > 0 and s.people() == first * 6, "Slums: many people without a home put up simple homes")
	var free: bool = true
	var near_work: bool = true
	for t: Vector2i in s.homes.keys():
		free = free and SlumSystem.is_open(w, t)
		var work: Vector2i = SlumSystem._work_near(w, t)
		near_work = near_work and absi(work.x - t.x) + absi(work.y - t.y) <= 40
	check.call(free, "Slums: only on free land, never zoned or built")
	check.call(near_work, "Slums: near work")
	for i: int in range(20):
		s.step(w)
	check.call(s.people() <= 300, "Slums: never more than lack a home (%d)" % s.people())
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(again.slums.homes == s.homes, "Slums: saved and loaded")
	_looks(check, w)
	var spot: Vector2i = s.homes.keys()[0]
	var value: float = w.crime_layer.get_value(spot.x, spot.y)
	CrimeSystem.step_month(w)
	check.call(w.crime_layer.get_value(spot.x, spot.y) > value or w.crime_layer.get_value(spot.x, spot.y) > 0.0, "Slums: crime around them")
	w.command_bus.zone_area(Rect2i(spot, Vector2i.ONE), Zones.Type.RESIDENTIAL_LOW, false)
	s.step(w)
	check.call(not s.homes.has(spot) or int(w.zone_layer.get_value(spot.x, spot.y)) == Zones.Type.NONE, "Slums: make way for what the city builds")
	w.housing.homeless = 0
	for i: int in range(60):
		s.step(w)
	check.call(s.homes.is_empty(), "Slums: gone once everyone has a home")
	w.housing.homeless = 300
	s.step(w)
	CityOptions.set_value(w, "slums", false)
	check.call(s.homes.is_empty(), "Slums: the switch clears them")
	s.step(w)
	check.call(s.homes.is_empty(), "Slums: with the switch off none appear")


## Huts are drawn in the city's look, and drawn again when the look changes.
static func _looks(check: Callable, w: SimWorld) -> void:
	var view: SlumView = SlumView.new()
	view.setup(w)
	view.rebuild()
	check.call(view.drawn() > 0 and view.drawn() % 3 == 0, "Slums: three huts to a tile (%d)" % view.drawn())
	var before: int = view.drawn()
	var old: String = w.wide.city_theme
	w.wide.city_theme = "indian"
	view._process(0.0)
	check.call(view.drawn() == before and view._look == "indian", "Slums: redrawn in the Indian look")
	check.call(SlumModels.mesh("indian", false, 0) != SlumModels.mesh("", false, 0), "Slums: each look has its own huts")
	w.wide.city_theme = old
	view.free()

