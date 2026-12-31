class_name MenuArt
extends RefCounted
## Approved X4B art only. No dependency on an icon being present: an older
## resource pack still uses the existing tool drawing or model card.

const ROOT: String = "res://assets/icons/menu_x4b/x4b_"
const RAIL: Dictionary = {
	"roads": "road_2lane",
	"zones": "zone_res_low",
	"power": "service_power",
	"services": "service_police",
	"transit": "transit_rail",
	"parks": "park_green",
	"rewards": "civic_landmark",
}
# Actual model pictures remain primary. Approved tool illustrations also
# appear in available card whitespace, or as the fallback if no model
# render exists. Never substitute unrelated buildings or road widths.
const TOOLS: Dictionary = {
	"street": "road_2lane", "road": "road_2lane", "avenue": "road_4lane",
	"boulevard": "road_6lane", "one_way": "road_oneway", "highway": "road_highway",
	"bridge": "road_bridge_arch", "roundabout": "road_roundabout",
	"zone_0": "zone_dezone", "zone_1": "zone_res_low", "zone_2": "zone_res_mid",
	"zone_3": "zone_res_high", "zone_4": "zone_com_local", "zone_5": "zone_com_city",
	"zone_6": "zone_com_city", "zone_7": "zone_ind_light",
	"bus": "transit_bus", "train": "transit_rail", "tram": "transit_tram",
	"metro": "transit_metro", "ferry": "transit_ferry_air",
}
const BUILDINGS: Dictionary = {
	"water_tower": "service_water_tower", "water_pump": "service_water_pump",
	"sewage_plant": "service_sewage", "police_station": "service_police",
	"fire_station": "service_fire", "health_clinic": "service_health",
	"landfill": "service_garbage", "elementary_school": "civic_school",
	"city_hall": "civic_townhall", "park": "park_green", "plaza": "park_plaza",
	"sports_field": "park_sports", "farm_estate": "zone_farm",
}


static func _path(id: String, mapping: Dictionary) -> String:
	return ROOT + str(mapping[id]) + ".png" if mapping.has(id) else ""


static func rail_path(id: String) -> String:
	return _path(id, RAIL)


static func approved_card_path(id: String) -> String:
	return _path(id, TOOLS) if TOOLS.has(id) else _path(id, BUILDINGS)


static func card_path(id: String) -> String:
	var rendered: String = "res://assets/cards/%s.png" % id
	if ResourceLoader.exists(rendered, "Texture2D"):
		return rendered
	return approved_card_path(id)


static func texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path, "Texture2D"):
		return null
	return load(path) as Texture2D
