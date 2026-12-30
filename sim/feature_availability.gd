class_name FeatureAvailability
extends RefCounted
## Release gates for incomplete player-facing features, not milestones.
## Keep the simulation, commands and save format alive. Lift each gate only
## when the corresponding feature has working in-game presentation and tests.
##
## WaterfrontSystem explicitly implements rules only, with no drawing. Charging
## the player for a pier, cafe or marina that never appears is not a finished tool.
## External AI integration remains available to development tools, but is
## not ready to advertise or expose as a player menu entry.
const AI_PLAYER_MENU_VISIBLE: bool = false
const HIDDEN_CATEGORIES: Array[String] = ["waterfront"]
const WATERFRONT_HELP: Array[String] = [
	"Waterfront", "Beach", "Promenade", "Riverfront Walk", "Marina", "Pier", "Lifeguard Post", "Cafe",
]


static func category_visible(id: String) -> bool:
	return not HIDDEN_CATEGORIES.has(id)


static func help_visible(title: String) -> bool:
	if title == "Letting an AI play":
		return AI_PLAYER_MENU_VISIBLE
	return category_visible("waterfront") or not WATERFRONT_HELP.has(title)
