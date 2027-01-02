class_name RegionSamples
extends RefCounted
## The four ready-made cities that stand on plots of the region from the start: a small town, a farming town, an industrial
## city and a big city. A sample plot looks like a town on the region map; opening it copies the real sample city into the
## player's own saves, binds it to that plot and starts it paused. After that the plot is the player's city like any other.

const KINDS: Array[Dictionary] = [
	{"id": "small_town", "label": "Small town", "path": "res://assets/showcase/sample_residential.city",
		"blurb": "A small town of homes and shops. A gentle place to start."},
	{"id": "farming_town", "label": "Farming town", "path": "res://assets/showcase/grown_harvest_vale.city",
		"blurb": "Farms, fields and a few homes and shops. It grows without a single tower."},
	{"id": "industrial_city", "label": "Industrial city", "path": "res://assets/showcase/grown_ironworks.city",
		"blurb": "Factories and workshops with homes for the workers. Watch the smoke and the traffic."},
	{"id": "big_city", "label": "Big city", "path": "res://assets/showcase/grown_union_harbor.city",
		"blurb": "A big, busy city with every service. A lot to look after."},
]


static func kind(id: String) -> Dictionary:
	for k: Dictionary in KINDS:
		if str(k["id"]) == id:
			return k
	return {}


## The sample that stands on this plot, or an empty dictionary when it holds none.
static func kind_of(plot: Dictionary) -> Dictionary:
	return kind(str(plot.get("sample", "")))


static func paths() -> Array[String]:
	var out: Array[String] = []
	for k: Dictionary in KINDS:
		out.append(str(k["path"]))
	return out


## Puts the samples on plots of the region, once. Only land that nobody has built on is used: the three towns, then the smallest
## empty plot, so the big empty plots stay free for the player. The smallest of the four gets the small town, the biggest the big city. Returns true when something changed.
static func assign(region: RegionMap) -> bool:
	if region.samples_done or region.layout != "natural":
		return false
	# The sample cities carry their own ground; a real region's lands must keep the region's ground.
	if RegionCatalog.is_real_seed(region.seed_value):
		return false
	region.samples_done = true
	var candidates: Array[int] = []
	for p: Dictionary in region.plots:
		var status: String = str(p["status"])
		if (status == "town" or status == "free") and not p.has("sample") and (p["rect"] as Rect2i).has_area():
			candidates.append(int(p["id"]))
	# Towns first, then empty land, smallest first.
	candidates.sort_custom(func(a: int, b: int) -> bool:
		var ta: bool = str(region.plots[a]["status"]) == "town"
		var tb: bool = str(region.plots[b]["status"]) == "town"
		if ta != tb:
			return ta
		# The small empty plot is the one that gives way; the big empty plots stay free for the player's own cities.
		return (region.plots[a]["rect"] as Rect2i).get_area() < (region.plots[b]["rect"] as Rect2i).get_area())
	var chosen: Array[int] = candidates.slice(0, KINDS.size())
	if chosen.size() < KINDS.size():
		return true
	# Smallest of the chosen plots goes to the small town, the biggest to the big city, the two between to the rest.
	chosen.sort_custom(func(a: int, b: int) -> bool:
		return (region.plots[a]["rect"] as Rect2i).get_area() < (region.plots[b]["rect"] as Rect2i).get_area())
	for i: int in range(KINDS.size()):
		var k: Dictionary = KINDS[i]
		var p: Dictionary = region.plots[chosen[i]]
		var header: Dictionary = SaveLoad.read_header(str(k["path"]))
		p["sample"] = str(k["id"])
		p["status"] = "town"
		p["name"] = str(header.get("name", k["label"]))
		p["pop"] = int(header.get("population", 0)) if not header.is_empty() else int(p.get("pop", 0))
		p["skyline"] = RegionMap.skyline_for_population(int(p["pop"]), int(p["seed"]))
	return true
