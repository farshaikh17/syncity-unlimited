class_name WheelCatalogue
extends RefCounted
## Sorts every tool of the build menus (BottomToolbar.ITEMS) into the wheel: a group (first ring),
## a tab inside it, and pages of at most eight slices. Every item lands somewhere, so nothing is lost:
## an item no rule knows goes to its group's "More" tab.

const SLICES: int = 8

const GROUPS: Array[Dictionary] = [
	{"id": "roads", "name": "Roads", "icon": "roads", "hint": "Pick a road",
		"tabs": ["Roads", "Bridges & ramps", "Junctions", "Street rules"]},
	{"id": "zones", "name": "Zones", "icon": "zones", "hint": "What should grow here?",
		"tabs": ["Homes", "Shops", "Industry", "Factories", "Clear"]},
	{"id": "utilities", "name": "Utilities", "icon": "power", "hint": "Keep the city running",
		"tabs": ["Clean power", "Fuel power", "Grid", "Water", "Sewage", "Mines"]},
	{"id": "services", "name": "Services", "icon": "services", "hint": "Look after people",
		"tabs": ["Police", "Fire", "Health", "Schools", "Care & shelter", "Rubbish", "Memorial", "More"]},
	{"id": "transport", "name": "Transport", "icon": "transit", "hint": "Help people get around",
		"tabs": ["Routes", "Stations & depots"]},
	{"id": "parks", "name": "Parks", "icon": "parks", "hint": "Make people happy",
		"tabs": ["Green", "Sports", "Waterfront", "Outings"]},
	{"id": "landmarks", "name": "Landmarks", "icon": "rewards", "hint": "Show off your city",
		"tabs": ["City", "Culture", "Worship", "Wonders", "Visitors", "Night out", "Work", "Future"]},
]

## The groups that have something in them, then Remove. The bubbles round the Build button and the
## wheel of groups are both drawn from this one list, so they cannot drift apart.
static func choices(book: Dictionary) -> Array:
	var out: Array = []
	for group: Dictionary in GROUPS:
		if not (book.get(str(group["id"]), []) as Array).is_empty():
			out.append({"name": group["name"], "icon": group["icon"], "group": group["id"], "text": group["hint"]})
	out.append({"name": "Remove", "icon": "bulldoze", "remove": true, "text": "Knock things down. Drag over them."})
	return out


## First rule that matches wins: [categories it applies to (empty = all), label pattern, group, tab].
const RULES: Array = [
	[["roads"], "Bridge|Tunnel|Ramp|Trumpet|Cloverleaf|Diamond", "roads", "Bridges & ramps"],
	[["roads"], "", "roads", "Roads"],
	[["traffic"], "Traffic lights|Stop signs|Turning|Roundabout|Footbridge|Flyover|Worst", "roads", "Junctions"],
	[["traffic"], "", "roads", "Street rules"],
	[["homes"], "", "zones", "Homes"],
	[["shops"], "", "zones", "Shops"],
	[["industry"], "^(Workshops|Factories|Heavy Industry)$", "zones", "Industry"],
	[["industry"], "", "zones", "Factories"],
	[["dezone"], "", "zones", "Clear"],
	[["mines"], "", "utilities", "Mines"],
	[["power", "water", "sewage", "special", "rewards", "future"], "Coal Mine|Iron Mine|Oil Well|Quarry", "utilities", "Mines"],
	[["power"], "Line|Substation|Battery|Pipe", "utilities", "Grid"],
	[["power", "future"], "Wind|Solar|Geothermal|Tidal|Hydro|Fusion", "utilities", "Clean power"],
	[["power"], "", "utilities", "Fuel power"],
	[["water"], "", "utilities", "Water"],
	[["sewage"], "", "utilities", "Sewage"],
	[["future"], "Atmosphere Well", "utilities", "Water"],
	[["future"], "Sky Train", "transport", "Routes"],
	[["future"], "Zero Waste", "services", "Rubbish"],
	[["future"], "Medical Spire", "services", "Health"],
	[["future"], "Learning Spire", "services", "Schools"],
	[["future"], "Holo Plaza", "parks", "Green"],
	[["future"], "", "landmarks", "Future"],
	[["transit"], "", "transport", "Routes"],
	[["schools"], "", "services", "Schools"],
	[["services"], "Police|Jail|Correctional|Emergency Operations", "services", "Police"],
	[["services"], "Fire", "services", "Fire"],
	[["services"], "Clinic|Hospital|Ambulance", "services", "Health"],
	[["services"], "Cemetery|Crematorium|Columbarium|Burial", "services", "Memorial"],
	[["services"], "Care|Day C|Old Age|Orphan|Animal|Shelter|Council Homes", "services", "Care & shelter"],
	[["services"], "Landfill|Recycl|Garbage|Waste", "services", "Rubbish"],
	[["services"], "Terminal|Depot|Barn|Station|Halt|Gondola|Airport|Hangar|Helipad|Parking|Garage|Charging", "transport", "Stations & depots"],
	[["services"], "", "services", "More"],
	[["waterfront"], "", "parks", "Waterfront"],
	[["parks"], "Trees|Footpath|Cycle|Park$|Plaza|Meditation|Zen|Bench", "parks", "Green"],
	[["parks"], "Sports|Arena|Track|Ground|Field|Court|Pool|Rowing", "parks", "Sports"],
	[["parks"], "", "parks", "Outings"],
	[["rewards", "special"], "Temple|Cathedral|Church|Gurdwara|Mosque|Synagogue", "landmarks", "Worship"],
	[["rewards", "special"], "Club|Bar$|Lounge|Arcade|Music Hall|Casino", "landmarks", "Night out"],
	[["rewards", "special"], "Cemetery|Cloister", "services", "Memorial"],
	[["rewards", "special"], "Museum|Gallery|Library|Opera|Planetarium|Aquarium|Conservatory|Amphitheat|Film", "landmarks", "Culture"],
	[["rewards", "special"], "City Hall|Town Hall|Community|Courthouse|Post Office|Capitol|Mayor|Convention", "landmarks", "City"],
	[["rewards", "special"], "Station|Terminal|Terminus|Megaport|Freight", "transport", "Stations & depots"],
	[["rewards", "special"], "Hotel|Visitor|Theme Park|Car Park|Parking|Market", "landmarks", "Visitors"],
	[["rewards", "special"], "Wonder|Pyramid|Pagoda|Arch|Spire|Tower|Dome|Statue|Lighthouse|Gardens|Arena|Stadium|Monument|Obelisk|Aqueduct|Sculpture|Temple", "landmarks", "Wonders"],
	[["rewards", "special"], "", "landmarks", "Work"],
]


## [group id, tab name] for an item of a toolbar category.
static func place(category: String, label: String) -> Array:
	for rule: Array in RULES:
		var cats: Array = rule[0] as Array
		if not cats.is_empty() and not cats.has(category):
			continue
		if str(rule[1]).is_empty() or _matches(str(rule[1]), label):
			return [str(rule[2]), str(rule[3])]
	return [BottomToolbar.group_of_category(category), "More"]


static var _patterns: Dictionary = {}


static func _matches(pattern: String, label: String) -> bool:
	if not _patterns.has(pattern):
		_patterns[pattern] = RegEx.create_from_string(pattern)
	return (_patterns[pattern] as RegEx).search(label) != null


## Group id -> Array of {name, entries}. An entry is {category, index, item}; index is its place in ITEMS[category].
static func build(visible_only: bool = true) -> Dictionary:
	var found: Dictionary = {}
	for category: String in BottomToolbar.ITEMS:
		if visible_only and not FeatureAvailability.category_visible(category):
			continue
		var items: Array = BottomToolbar.ITEMS[category] as Array
		for i: int in items.size():
			var spot: Array = place(category, str((items[i] as Dictionary)["label"]))
			var key: String = "%s/%s" % spot
			if not found.has(key):
				found[key] = []
			(found[key] as Array).append({"category": category, "index": i, "item": items[i]})
	var out: Dictionary = {}
	for group: Dictionary in GROUPS:
		var id: String = str(group["id"])
		var names: Array = (group["tabs"] as Array).duplicate()
		if not names.has("More"):
			names.append("More")
		var tabs: Array = []
		for name: String in names:
			var key: String = "%s/%s" % [id, name]
			if found.has(key):
				_name_apart(found[key])
				tabs.append({"name": name, "entries": found[key]})
		out[id] = tabs
	return out


## The entries shown on one page: eight, or seven and room for the "More" slice when there are more than eight.
static func page(entries: Array, number: int) -> Array:
	if entries.size() <= SLICES:
		return entries
	var per: int = SLICES - 1
	var from: int = posmod(number, page_count(entries)) * per
	return entries.slice(from, from + per)


static func page_count(entries: Array) -> int:
	return 1 if entries.size() <= SLICES else ceili(float(entries.size()) / float(SLICES - 1))


## Model files brought their filing names with them; these are dropped on screen only.
static func plain_name(item: Dictionary) -> String:
	var text: String = str(item.get("display_label", item["label"]))
	for pattern: String in ["^(L\\d \\d+b? |M1 \\d+ |Sc72 |Sw 01 |Utility |Wonder )+", "^Civic |^Parks |^Park (?=Small )", " Redo Anim$| Anim$| L1$| V1(?= )"]:
		if not _patterns.has(pattern):
			_patterns[pattern] = RegEx.create_from_string(pattern)
		text = (_patterns[pattern] as RegEx).sub(text, "")
	return text.replace(" v2", " 2")


## Two tools on one ring never carry the same name: the second and later ones are numbered.
static func _name_apart(entries: Array) -> void:
	var used: Dictionary = {}
	for entry: Dictionary in entries:
		var base: String = plain_name(entry["item"] as Dictionary)
		var name: String = base
		var number: int = 1
		while used.has(name):
			number += 1
			name = "%s %d" % [base, number]
		used[name] = true
		entry["name"] = name


## Words for the middle of the wheel. Buildings brought in with a model came without any, so their kind speaks for them.
const KIND_TEXT: Dictionary = {
	"education": "More places for pupils. Nearby homes are happier.",
	"health": "Looks after the city's people.",
	"transit": "A big terminal that brings people and trade.",
	"park": "A place to play or rest. Nearby homes are worth more.",
	"landmark": "A sight that draws visitors.",
}


static func plain_text(item: Dictionary, def: Dictionary) -> String:
	var text: String = str(item.get("text", ""))
	if not text.is_empty() and text != "A new building.":
		return text
	if def.has("burial_capacity"):
		return "A resting place for the city's dead."
	return str(KIND_TEXT.get(str(def.get("category", "")), "A new building for your city."))
