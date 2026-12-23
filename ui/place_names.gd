class_name PlaceNames
extends RefCounted
## Says where a place is in words, such as "North of the Stadium", because map numbers mean nothing to a player.

## Farther than this a building is no help in finding the place.
const NEAR: float = 40.0
const SIDES: Array[String] = ["East", "South-east", "South", "South-west", "West", "North-west", "North", "North-east"]


static func of(world: SimWorld, tile: Vector2i) -> String:
	var best: float = NEAR
	var found: Dictionary = {}
	# "The City Park" says nothing in a town with seven of them, so only buildings that stand alone count.
	var how_many: Dictionary = {}
	for b_v: Variant in world.services.service_buildings.values():
		var id: String = str((b_v as Dictionary)["def_id"])
		how_many[id] = int(how_many.get(id, 0)) + 1
	for b_v: Variant in world.services.service_buildings.values():
		var b: Dictionary = b_v as Dictionary
		var away: float = _middle(b).distance_to(Vector2(tile))
		if away < best and int(how_many[str(b["def_id"])]) == 1:
			best = away
			found = b
	if found.is_empty():
		var middle: Vector2 = Vector2(world.width, world.height) * 0.5
		if Vector2(tile).distance_to(middle) < float(mini(world.width, world.height)) * 0.12:
			return "Middle of the map"
		return "%s side of the map" % side_of(Vector2(tile) - middle)
	return "%s of the %s" % [side_of(Vector2(tile) - _middle(found)), str(world.services.get_def(str(found["def_id"])).get("name", "building"))]


## The compass side that a step points to. North is up on the small map.
static func side_of(step: Vector2) -> String:
	return SIDES[posmod(roundi(step.angle() / (PI * 0.25)), 8)]


static func _middle(building: Dictionary) -> Vector2:
	return Vector2(building["origin"] as Vector2i) + Vector2(building["size"] as Vector2i) * 0.5
