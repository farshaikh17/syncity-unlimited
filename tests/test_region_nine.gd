extends RefCounted
## The nine-plot region: separate plots, highways and railways between them that nobody can build on, exits that jam, old regions still load.

static func run(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate_nine(5)
	assert_fn.call(region.layout == "nine" and region.plots.size() == 9, "Nine plots: a new region has nine separate plots")
	var touching: bool = false
	for a: Dictionary in region.plots:
		for b: Dictionary in region.plots:
			if int(a["id"]) < int(b["id"]) and (a["rect"] as Rect2i).grow(1).intersects(b["rect"] as Rect2i):
				touching = true
	assert_fn.call(not touching, "Nine plots: land lies between every two plots")
	# Cities never grow into or across the corridors.
	var blocked: int = 0
	var open: int = 0
	for p: Dictionary in region.plots:
		for side: String in ["north", "south", "west", "east"]:
			var why: String = region.why_not_grow(int(p["id"]), side)
			if why == "":
				open += 1
				var copy: RegionMap = RegionMap.new()
				copy.from_dict(bytes_to_var(var_to_bytes(region.to_dict())) as Dictionary)
				var r: Rect2i = copy.grow_plot(int(p["id"]), side)
				for y: int in range(r.position.y, r.end.y):
					for x: int in range(r.position.x, r.end.x):
						if RegionLayout.owner_of(Vector2i(x, y)) != int(p["id"]):
							blocked += 100
			elif why.contains("cannot be built on"):
				blocked += 0
	assert_fn.call(open >= 9 and blocked == 0, "Nine plots: land can be bought, and never reaches the highway or railway (%d buys open)" % open)
	var grown: RegionMap = RegionMap.new()
	grown.generate_nine(5)
	var steps: int = 0
	while grown.why_not_grow(0, "east") == "" and steps < 10:
		grown.grow_plot(0, "east")
		steps += 1
	assert_fn.call(grown.why_not_grow(0, "east").contains("cannot be built on") and (grown.plots[0]["rect"] as Rect2i).end.x <= 4, "Nine plots: a city that reaches the highway is told it cannot be built on or moved")
	# Exits.
	var id: int = 1
	region.plots[id]["pop"] = 20000
	var j0: float = region.jam_of(id)
	var f0: float = region.exit_factor(id)
	assert_fn.call(j0 > 0.0 and f0 < 1.0, "Exits: a big city on one road exit jams (%.2f)" % j0)
	for i: int in 6:
		region.add_exit(id, "road")
		region.add_exit(id, "rail")
	assert_fn.call(region.jam_of(id) < j0 and region.exit_factor(id) > f0, "Exits: more connections ease the jam")
	assert_fn.call(not region.add_exit(id, "road") and region.exits_of(id)["road"] == 6, "Exits: there is a limit")
	assert_fn.call(region.exit_price(id, "road") > region.exit_price(0, "road"), "Exits: each one costs more than the last")
	# Saving.
	var back: RegionMap = RegionMap.new()
	back.from_dict(bytes_to_var(var_to_bytes(region.to_dict())) as Dictionary)
	assert_fn.call(back.layout == "nine" and back.exits_of(id) == region.exits_of(id) and back.plots.size() == 9, "Nine plots: layout and exits survive saving")
	# Neighbours are the plots next door in the grid; trade runs through them.
	assert_fn.call(region.neighbours_of(4).size() == 4 and region.neighbours_of(0).size() == 2, "Nine plots: the middle plot has four neighbours, a corner two")
	# Highways and railways.
	var land: RegionLand = RegionLand.new(region.seed_value, region.land_version)
	var routes: RegionRoutes = RegionRoutes.new(land, Vector2i(region.cols * 128, region.rows * 128))
	var net: Array[Dictionary] = routes.network(region)
	var roads: int = 0
	var rails: int = 0
	for r: Dictionary in net:
		if str(r["kind"]) == "road":
			roads += 1
		else:
			rails += 1
	assert_fn.call(roads >= 4 and rails >= 4, "Nine plots: highways and railways run between the plots (%d / %d)" % [roads, rails])
	# An old packed region without cities is replaced; Mumbai keeps its own layout.
	var mum: RegionMap = RegionMap.new()
	mum.generate(RegionLand.MUMBAI_SEED)
	assert_fn.call(mum.layout != "nine", "Mumbai keeps its own packed layout")
