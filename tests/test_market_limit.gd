class_name TestMarketLimit
extends RefCounted
## Selling to computer towns is limited by their size (V3-78).


static func run(check: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var plot: int = 0
	for p: Dictionary in region.plots:
		if not region.market_capacity(int(p["id"])).is_empty():
			plot = int(p["id"])
			break
	var cap: Dictionary = region.market_capacity(plot)
	var all: bool = true
	for k: String in ResourceSystem.STOCKS + ["food", "chips"]:
		all = all and cap.has(k)
	check.call(all, "Market: every thing sold has a limit set by the towns' size (%s)" % str(cap))
	var w: SimWorld = TestMapGrowth._town()
	w.wide.market_capacity = {"steel": 5}
	check.call(w.wide.resources.market_room(w, "steel") == 5, "Market: goods stop at what the towns can take")
	check.call(Specialisations._market(w, "food") > 1000000.0, "Market: outside a region there is no limit")
	w.wide.market_capacity = {"food": 0}
	check.call(Specialisations._market(w, "food") == 0.0, "Market: food too")
