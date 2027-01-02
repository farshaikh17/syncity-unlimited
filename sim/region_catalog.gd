class_name RegionCatalog
extends RefCounted
## The regions the player can choose on the main menu. The random region makes a new map each time; each other region is a
## fixed landscape made from real height and map data (RealRegion) and has a reserved seed, so a saved city finds its region
## again. Old regions keep their seeds and land. Pure simulation.

const RANDOM_ID: String = "random"

## "difficulty": 1 easy .. 3 hard. "profile": how the land is planted; see RegionNatural._real_profile.
const ENTRIES: Array[Dictionary] = [
	{"id": "random", "seed": 0, "name": "Random region", "difficulty": 1, "data": "",
		"line": "A new made-up land every time: sea, rivers, hills and nine city lands of different sizes."},
	{"id": "mumbai", "planning": "Creeks and bays cut the coast, so plan bridges and keep to the drier ground between them.", "seed": 15010002, "name": "Mumbai", "difficulty": 2, "data": "mumbai_coast_hills",
		"line": "Creeks, bays and hills on the Arabian Sea, with the real highways and railways curving between the city lands.",
		"profile": {"forest_threshold": 0.3, "tree_line": 1000.0, "max_roads": 10, "max_rails": 6}},
	{"id": "mountain_valley", "planning": "Only about a tenth of the land is flat: build tall and compact, and reach the lands by the valley road and rail.", "seed": 15010003, "name": "Mountain valley", "difficulty": 3, "data": "mountain_valley",
		"line": "A narrow valley between high mountains: very little flat land, so every plot is precious.",
		"profile": {"forest_threshold": 0.05, "tree_line": 85.0, "max_roads": 8, "max_rails": 5}},
	{"id": "island_chain", "planning": "Over half the map is water: every link between cities is a bridge, and the land is in small pieces.", "seed": 15010004, "name": "Island chain", "difficulty": 2, "data": "island_chain",
		"line": "Green islands in a calm inland sea: the land is spread out and the links between cities are bridges.",
		"profile": {"forest_threshold": 0.12, "tree_line": 1000.0, "max_roads": 10, "max_rails": 4}},
	{"id": "desert_river", "planning": "Almost no trees or water away from the river: keep your cities and farms near its banks.", "seed": 15010005, "name": "Desert river", "difficulty": 3, "data": "desert_river",
		"line": "Dry desert on both sides of one great river: almost all the water and trees are along its banks.",
		"profile": {"forest_threshold": 0.0, "tree_line": 1000.0, "trees_by_water_only": true, "max_roads": 10, "max_rails": 5}},
	{"id": "northern_lakes", "planning": "Forest covers half the land and lakes break it up: wood is cheap, flat building room is not.", "seed": 15010006, "name": "Northern lakes", "difficulty": 2, "data": "northern_lakes",
		"line": "Cold forests and lakes everywhere: plenty of water and wood, cold winters, land broken up by lakes.",
		"profile": {"forest_threshold": -0.1, "tree_line": 1000.0, "max_roads": 10, "max_rails": 6}},
	{"id": "tropical_delta", "planning": "Four fifths of the land is flat and there is water everywhere: room is no problem, so plan for floods and heavy rain.", "seed": 15010007, "name": "Tropical delta", "difficulty": 1, "data": "tropical_delta",
		"line": "Flat, hot and wet river delta: plenty of room and water, heavy rain, and floods to plan for.",
		"profile": {"forest_threshold": 0.1, "tree_line": 1000.0, "max_roads": 10, "max_rails": 6}},
	{"id": "high_plateau", "planning": "Almost no water and few trees on a wide plain: plan your water early.", "seed": 15010008, "name": "High plateau", "difficulty": 2, "data": "high_plateau",
		"line": "A broad high plain ringed by mountains: thin air, mild days, cold nights and little water.",
		"profile": {"forest_threshold": 0.3, "tree_line": 1000.0, "max_roads": 10, "max_rails": 5}},
]


static func entry_for_seed(p_seed: int) -> Dictionary:
	for e: Dictionary in ENTRIES:
		if int(e["seed"]) == p_seed and p_seed != 0:
			return e
	return {}


static func entry(id: String) -> Dictionary:
	for e: Dictionary in ENTRIES:
		if str(e["id"]) == id:
			return e
	return {}


static func is_real_seed(p_seed: int) -> bool:
	return not entry_for_seed(p_seed).is_empty()


## The real data behind a seed, or null for random and old regions.
static func real_for_seed(p_seed: int) -> RealRegion:
	var e: Dictionary = entry_for_seed(p_seed)
	if e.is_empty():
		return null
	var real: RealRegion = RealRegion.shared(str(e["data"]))
	return real if real.is_loaded() else null


static func profile_for_seed(p_seed: int) -> Dictionary:
	return entry_for_seed(p_seed).get("profile", {}) as Dictionary


static func climate_for_seed(p_seed: int) -> String:
	var real: RealRegion = real_for_seed(p_seed)
	if real == null:
		return ""
	match real.climate():
		"wet", "tropical":
			return "wet"
		"arid":
			return "hot" if str(entry_for_seed(p_seed)["id"]) == "desert_river" else "dry"
		"cold":
			return "cold"
		_:
			return "temperate"


static func difficulty_word(level: int) -> String:
	return ["Easy", "Medium", "Hard"][clampi(level - 1, 0, 2)]


## Names each city land after the nearest real place of the landscape.
static func name_plots(region: RegionMap) -> void:
	var real: RealRegion = real_for_seed(region.seed_value)
	if real == null:
		return
	var marks: Array[Dictionary] = real.landmarks()
	var taken: Dictionary = {}
	for p: Dictionary in region.plots:
		var rect: Rect2i = p["rect"] as Rect2i
		var px: Rect2 = Rect2(Vector2(rect.position * RegionLand.CELL_TILES), Vector2(rect.size * RegionLand.CELL_TILES)).grow(60.0)
		var best: String = ""
		var best_d: float = INF
		for m: Dictionary in marks:
			var nm: String = str(m["name"])
			if nm.is_empty() or taken.has(nm) or nm.length() > 24:
				continue
			var at: Vector2 = m["pos"] as Vector2
			if px.has_point(at):
				var d: float = at.distance_to(px.get_center())
				if d < best_d:
					best_d = d
					best = nm
		if best != "":
			taken[best] = true
			p["name"] = best


## Regions the player has founded a city in, from the saved region files: [{"seed", "name", "cities", "picture", "note"}].
static func saved_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir: DirAccess = DirAccess.open(RegionMap.STORE_DIR)
	if dir == null:
		return out
	var names: PackedStringArray = dir.get_files()
	names.sort()
	for file: String in names:
		if not (file.begins_with("region_") and file.ends_with(".dat")):
			continue
		var seed_value: int = file.trim_prefix("region_").trim_suffix(".dat").to_int()
		var map: RegionMap = RegionMap.load_saved(seed_value)
		if map == null or map.player_cities() <= 0:
			continue
		var e: Dictionary = entry_for_seed(seed_value)
		var title: String = str(e["name"]) if not e.is_empty() else "Random region (map %d)" % seed_value
		var note: String = ""
		if seed_value == RegionLand.MUMBAI_SEED:
			title = "Mumbai (first version)"
			note = "Your earlier Mumbai map, kept as it was."
		out.append({"seed": seed_value, "name": title, "cities": map.player_cities(), "picture": str(e["id"]) if not e.is_empty() else ("mumbai" if seed_value == RegionLand.MUMBAI_SEED else "random"), "note": note})
	return out


## Ground colours of a region, for the ground shader's colour inputs. Empty for the random and old regions, which keep the
## game's own green.
const GROUND: Dictionary = {
	"mumbai": {"col_grass_lush": Color(0.17, 0.33, 0.09), "col_grass_fresh": Color(0.27, 0.42, 0.12), "col_grass_dry": Color(0.46, 0.42, 0.18)},
	"mountain_valley": {"col_grass_lush": Color(0.13, 0.27, 0.10), "col_grass_fresh": Color(0.22, 0.34, 0.14), "col_grass_dry": Color(0.36, 0.40, 0.20)},
	"island_chain": {"col_grass_lush": Color(0.16, 0.33, 0.11), "col_grass_fresh": Color(0.26, 0.42, 0.15), "col_grass_dry": Color(0.40, 0.42, 0.20)},
	"desert_river": {"col_grass_lush": Color(0.56, 0.47, 0.27), "col_grass_fresh": Color(0.66, 0.56, 0.34), "col_grass_dry": Color(0.74, 0.64, 0.41), "col_soil": Color(0.55, 0.38, 0.22)},
	"northern_lakes": {"col_grass_lush": Color(0.09, 0.22, 0.12), "col_grass_fresh": Color(0.17, 0.30, 0.15), "col_grass_dry": Color(0.30, 0.34, 0.18)},
	"tropical_delta": {"col_grass_lush": Color(0.09, 0.36, 0.07), "col_grass_fresh": Color(0.17, 0.46, 0.10), "col_grass_dry": Color(0.33, 0.44, 0.14)},
	"high_plateau": {"col_grass_lush": Color(0.30, 0.36, 0.15), "col_grass_fresh": Color(0.40, 0.43, 0.21), "col_grass_dry": Color(0.52, 0.48, 0.27)},
}


## Regions whose hills never hold snow.
const WARM: Array[String] = ["mumbai", "island_chain", "desert_river", "tropical_delta"]


static func apply_ground(material: ShaderMaterial, p_seed: int) -> void:
	var e: Dictionary = entry_for_seed(p_seed)
	if e.is_empty() or material == null:
		return
	var colours: Dictionary = GROUND.get(str(e["id"]), {}) as Dictionary
	for key: String in colours:
		material.set_shader_parameter(key, colours[key])
	material.set_shader_parameter("snow_on_peaks", 0.0 if WARM.has(str(e["id"])) else 1.0)
