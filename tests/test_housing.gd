class_name TestHousing
extends RefCounted
## Home prices, living space and homelessness (V3-211, V3-219).


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.tuning = w.tuning.duplicate(true)
	(w.tuning["housing"] as Dictionary)["from_population"] = 0
	var h: HousingSystem = w.housing
	var home: Dictionary = {}
	for b: Dictionary in w.buildings.values():
		if int(b["zone_cat"]) == Zones.Category.RESIDENTIAL:
			home = b
			b["unemployed_ratio"] = 0.0
			b.erase("homeless")

	w.land_value_layer.fill(30.0)
	h.step(w)
	var cheap_rent: float = h.rent
	var cheap_space: float = h.space
	check.call(h.homeless == 0 and h.housed > 0, "Homes: on cheap land everyone keeps their home")

	w.land_value_layer.fill(200.0)
	for i: int in range(24):
		h.step(w)
	check.call(h.rent > cheap_rent and h.space < cheap_space, "Homes: dear land means higher rent and less space")
	check.call(h.homeless > 0 and h.by_rent == h.homeless, "Homes: people who can't pay the rent lose their home")
	check.call(h.share() <= 0.5 and h.work_factor() < 1.0, "Homes: never more than half, and business feels it")
	check.call(not h.places.is_empty() and w.buildings.values().any(func(b: Dictionary) -> bool: return b["origin"] == h.places[0]["tile"]), "Homes: the worst places are homes")

	w.land_value_layer.fill(90.0)
	for i: int in range(24):
		h.step(w)
	var before: float = HousingSystem.rent_of(w, home)
	var on_street: int = h.homeless
	w.demand_model.pop_total = 1000
	w.policies.set_active("rent_help", true)
	for i: int in range(24):
		h.step(w)
	check.call(HousingSystem.rent_of(w, home) < before and h.homeless < on_street, "Homes: rent help lowers rents and keeps people housed")
	w.policies.set_active("rent_help", false)

	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(again.housing.homeless == h.homeless and again.housing.places.size() == h.places.size(), "Homes: saved and loaded")

	w.land_value_layer.fill(30.0)
	for i: int in range(40):
		h.step(w)
	check.call(h.homeless == 0, "Homes: when rents fall people move back in")
	for b: Dictionary in w.buildings.values():
		b["unemployed_ratio"] = 1.0
	for i: int in range(24):
		h.step(w)
	check.call(h.by_work > 0 and h.by_rent == 0, "Homes: without work people lose their home too")
	w.civics.step_people(w)
	check.call(w.civics.opinions.has("Homeless people"), "Homes: the mayor's rating feels it")

	CityOptions.set_value(w, "homelessness", false)
	check.call(h.homeless == 0 and not CityOptions.read(w)["homelessness"], "Homes: the switch gives everyone a home")
	h.step(w)
	check.call(h.homeless == 0, "Homes: with the switch off nobody loses their home")
