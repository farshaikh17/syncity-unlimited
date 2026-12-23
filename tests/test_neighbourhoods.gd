class_name TestNeighbourhoods
extends RefCounted
## The neighbourhood happiness page (V3-402).


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	var areas: Array[Dictionary] = Neighbourhoods.report(w)
	var people: int = 0
	var sorted: bool = true
	var last: int = 0
	for a: Dictionary in areas:
		people += int(a["people"])
		sorted = sorted and int(a["score"]) >= last and int(a["score"]) <= 100
		last = int(a["score"])
	check.call(not areas.is_empty() and people > 0, "Areas: the town's homes are listed (%d areas, %d people)" % [areas.size(), people])
	check.call(sorted, "Areas: unhappiest first, scores up to 100")
	var id: int = w.wide.districts.create("Old Town")
	w.wide.districts.paint(Rect2i(30, 61, 25, 4), id)
	var named: bool = false
	for a: Dictionary in Neighbourhoods.report(w):
		named = named or str(a["name"]) == "Old Town"
	check.call(named, "Areas: a painted district appears under its name")
	check.call(Neighbourhoods.report(SimWorld.new(1, 64, 64)).is_empty(), "Areas: an empty city has none")
