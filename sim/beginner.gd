class_name Beginner
extends RefCounted
## Beginner mode (the "beginner" city option, on in a new city): tools the city has not grown into are left out of the menus instead
## of shown locked, and the menu says what is coming and when. Nothing changes what unlocks; switching it off shows every tool.

## Tools that need no unlock of their own but are too much for a new city: name in the menu -> an unlock they wait for.
const LATER: Dictionary = {
	"Traffic lights": "roundabout", "Stop signs": "roundabout",
	"Turning lanes": "avenue", "Flyover": "avenue", "Reshape road": "avenue", "Bus lane": "avenue", "Truck ban": "avenue",
	"Turn one-way": "avenue", "Footbridge": "avenue", "Worst junctions": "avenue", "Highway toll": "metro",
}


## People the city needs before this tool shows, or 0 when it shows now.
static func opens_at(world: SimWorld, tool_name: String) -> int:
	if world == null or not world.options.beginner or not LATER.has(tool_name):
		return 0
	return population_for(world, str(LATER[tool_name]))


## People needed for an unlock the city does not have yet, or 0.
static func population_for(world: SimWorld, key: String) -> int:
	if world.milestones.is_unlocked(key):
		return 0
	for m: Dictionary in world.milestones.milestones:
		if (m.get("unlocks", []) as Array).has(key):
			return int(m["population"])
	return 0


## The note for what is left out: the next few to open, by name. "waiting" is name -> people.
static func coming(waiting: Dictionary) -> String:
	if waiting.is_empty():
		return ""
	var soonest: int = int(waiting.values().min())
	var names: PackedStringArray = PackedStringArray()
	for name_v: Variant in waiting:
		if int(waiting[name_v]) == soonest:
			names.append(str(name_v))
	var more: int = waiting.size() - names.size()
	var shown: String = ", ".join(names.slice(0, 3)) + (" and others" if names.size() > 3 else "")
	return "At %s people: %s%s" % [UiTheme.number(soonest), shown, ". More later" if more > 0 else ""]
