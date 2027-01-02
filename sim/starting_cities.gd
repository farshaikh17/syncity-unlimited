class_name StartingCities
extends RefCounted
## Twelve starting city profiles. Special rules and neighbour promises are not implemented;
## only expose the fields that the simulation actually applies.

const PATH: String = "res://data/starting_cities.json"


static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var file: FileAccess = FileAccess.open(PATH, FileAccess.READ)
	if file != null:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if parsed is Array:
			for c_v: Variant in (parsed as Array):
				out.append(c_v as Dictionary)
	return out


static func find(id: String) -> Dictionary:
	for c: Dictionary in all():
		if str(c["id"]) == id:
			return c
	return {}

## Translate profile geography to the closest supported generator, never invent a new map type.
const LAND_TYPES: Dictionary = {"flat_river_valley": "valley", "coastal_bay": "coast", "fertile_plains": "plains",
	"wooded_peninsula": "coast", "rolling_hills": "plains", "twin_islands": "islands", "mountain_basin": "mountains",
	"river_delta": "valley", "highland_plateau": "mountains", "arid_oasis": "plains", "fjord_inlet": "coast", "terrace_canyon": "mountains"}
const CLIMATE_IDS: Array[String] = ["", "temperate", "cold", "hot", "wet", "dry"]
const CHALLENGE_IDS: Array[String] = ["custom", "easy", "normal", "hard"]

static func land_type(profile: Dictionary) -> String:
	return str(LAND_TYPES.get(str(profile.get("land", "")), ""))


static func climate_id(profile: Dictionary) -> String:
	var climate: String = str(profile.get("climate", ""))
	return "temperate" if climate == "mild" else climate


static func default_funds() -> int:
	return int(Tuning.load_from_file().get("economy", {}).get("starting_funds", 50000))


## Difficulty changes only the initial treasury, not simulation rules. Use a real profile for each tier.
static func challenge_funds(challenge: String) -> int:
	for profile: Dictionary in all():
		if str(profile["difficulty"]) == challenge:
			return int(profile["starting_money"])
	return default_funds()


## Called only on newly constructed worlds, before the first save or simulation month.
static func apply_setup(world: SimWorld, climate: String, funds: int) -> void:
	if funds >= 0:
		world.funds = funds
	if CLIMATE_IDS.has(climate) and not climate.is_empty():
		world.wide.set_climate(climate)
