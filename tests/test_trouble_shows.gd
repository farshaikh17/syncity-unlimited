class_name TestTroubleShows
extends RefCounted
## Disaster damage, burnt-out plots and money trouble show on the buildings themselves.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42)
	var at: Vector2i = w.terrain.find_start_tile()
	w.funds = 1000000
	w.buildings[1] = {"id": 1, "origin": at, "size": Vector2i(2, 2), "zone_cat": int(Zones.Category.COMMERCIAL), "density": 1,
		"residents": 0, "jobs": 10, "abandoned": false, "height_m": 6.0, "has_power": true, "has_water": true}
	var icons: ProblemIcons = ProblemIcons.new()
	icons.setup(w)
	assert_fn.call(icons.get_icon_count() == 0, "A sound building has no badge")

	w.wide.disasters._wreck(w, {"lost": 0, "damaged": 0, "cost": 0}, 1, false)
	icons.rebuild()
	assert_fn.call(w.buildings[1].get("damaged", false) and icons.get_icon_count() == 1, "A building damaged by a disaster is marked")
	assert_fn.call(icons._problem_glyph(w.buildings[1]) == ProblemIcons.Glyph.DAMAGED, "Damage is told apart from plain abandonment")

	var view: DisasterView = DisasterView.new()
	view.setup(w, null)
	view._update_fences()
	var fences: MultiMeshInstance3D = view.get_node("WreckFences")
	assert_fn.call(fences.multimesh.instance_count == 8, "Barriers stand all round a damaged 2 by 2 building (%d)" % fences.multimesh.instance_count)
	w.buildings[1].erase("damaged")
	w.buildings[1]["abandoned"] = false
	view._update_fences()
	icons.rebuild()
	assert_fn.call(fences.multimesh.instance_count == 0 and icons.get_icon_count() == 0, "Both go once the building is back in use")

	w.services.service_buildings[1] = {"category": "police", "origin": at + Vector2i(6, 0), "size": Vector2i(2, 2)}
	w.services.service_buildings[2] = {"category": "park", "origin": at + Vector2i(10, 0), "size": Vector2i(1, 1)}
	w.budget.months_in_bankruptcy = 2
	icons.rebuild()
	assert_fn.call(icons.get_icon_count() == 1, "In money trouble public buildings carry a coin, parks don't (%d)" % icons.get_icon_count())
	w.budget.bankruptcy_enabled = false
	icons.rebuild()
	assert_fn.call(icons.get_icon_count() == 0, "No coin when bankruptcy is switched off")
	w.services.service_buildings[1]["broken"] = true
	icons.rebuild()
	view._update_fences()
	assert_fn.call(icons.get_icon_count() == 1 and fences.multimesh.instance_count == 8, "A broken public building is badged and fenced")

	w.buildings[2] = {"id": 2, "origin": at + Vector2i(0, 6), "size": Vector2i(1, 2), "jobs": 0, "residents": 0, "zone_cat": int(Zones.Category.INDUSTRIAL)}
	w.fires._leave_rubble(w, {"origin": at + Vector2i(0, 6), "size": Vector2i(1, 2)})
	assert_fn.call(w.wide.disasters.rubble.has(at + Vector2i(0, 6)) and w.wide.disasters.rubble.has(at + Vector2i(0, 7)), "A burnt-out plot is left black")
	icons.free()
	view.free()
