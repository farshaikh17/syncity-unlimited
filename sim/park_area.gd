class_name ParkArea
extends RefCounted
## Editable park geometry. Coordinates in the layout are metres relative to the
## centre of the dragged rectangle, independent of the park's map position.
## The owning city will store to_dict() with the service and route edits through
## CommandBus; this class itself does not charge money or modify the map.

const RADII: Dictionary = {
	"bench": 0.8, "tree": 1.8, "lamp": 0.4, "fountain": 2.0,
	"gazebo": 2.5, "playground": 3.0, "garden": 1.5, "pond": 3.0,
}
const MAX_UPGRADE: int = 3

var tiles: Rect2i
var paths: Array = []
var features: Dictionary = {} # persistent id -> kind, position, radius and grade
var next_id: int = 1


## Both drag endpoints are inclusive, including a one-tile park.
static func from_drag(start: Vector2i, finish: Vector2i, bounds: Rect2i, park_id: int, seed_value: int) -> ParkArea:
	if not bounds.has_point(start) or not bounds.has_point(finish):
		return null
	var park: ParkArea = ParkArea.new()
	var corner: Vector2i = start.min(finish)
	park.tiles = Rect2i(corner, start.max(finish) - corner + Vector2i.ONE)
	var half: Vector2 = Vector2(park.tiles.size) * ParkLayout.TILE_SIZE_M * 0.5
	var polygon: Array[Vector2] = [
		-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y),
	]
	# The existing generator clips coordinates. Preserve the full rectangle on
	# larger maps and provide simple connecting paths rather than truncate it.
	if maxf(half.x, half.y) > ParkLayout.MAX_COORD_ABS_M:
		park.paths = [[Vector2(-half.x, 0.0), Vector2(half.x, 0.0)],
			[Vector2(0.0, -half.y), Vector2(0.0, half.y)]]
		return park
	var edges: Array[int] = [0, 1, 2, 3]
	var generated: Dictionary = ParkLayout.generate_park_layout(park_id, polygon, edges, 1, seed_value)
	if not bool(generated["valid"]):
		return null
	park.paths = generated["paths"]
	for pair: Array in [["bench", "benches"], ["tree", "trees"], ["lamp", "lamps"], ["garden", "flower_beds"]]:
		for item: Dictionary in generated[pair[1]]:
			var radius: float = float(item.get("radius_m", item.get("rx", RADII[pair[0]])))
			park._insert(pair[0], Vector2(float(item["x"]), float(item["y"])), radius)
	for kind: String in ["pond", "playground"]:
		var item: Variant = generated[kind]
		if item is Dictionary:
			park._insert(kind, item["center"], float(item.get("envelope_m", item["radius_m"])))
	var hub: Variant = generated["hub_feature"]
	if hub is Dictionary and RADII.has(hub["kind"]):
		park._insert(hub["kind"], Vector2(float(hub["x"]), float(hub["y"])), float(hub["radius_m"]))
	return park


func area_sqm() -> float:
	return float(tiles.size.x) * float(tiles.size.y) * ParkLayout.TILE_SIZE_M * ParkLayout.TILE_SIZE_M


func _insert(kind: String, position: Vector2, radius: float) -> int:
	var id: int = next_id
	next_id += 1
	features[id] = {"kind": kind, "position": position, "radius": radius, "grade": 1}
	return id


## New objects cannot leave the park, overlap another object or block a path.
## Ignore the object being moved so a small nudge is allowed.
func can_place(position: Vector2, radius: float, ignore_id: int = -1) -> bool:
	if not position.is_finite() or not is_finite(radius) or radius <= 0.0:
		return false
	var half: Vector2 = Vector2(tiles.size) * ParkLayout.TILE_SIZE_M * 0.5
	if absf(position.x) + radius > half.x or absf(position.y) + radius > half.y:
		return false
	for id: int in features:
		if id == ignore_id:
			continue
		var other: Dictionary = features[id]
		var centre: Vector2 = other["position"]
		if position.distance_to(centre) < radius + float(other["radius"]):
			return false
	for path: Array in paths:
		for i: int in range(path.size() - 1):
			var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(position, path[i], path[i + 1])
			if nearest.distance_to(position) < radius + ParkLayout.PATH_WIDTH_M * 0.5:
				return false
	return true


func add_feature(kind: String, position: Vector2) -> int:
	if not RADII.has(kind):
		return -1
	var radius: float = float(RADII[kind])
	if not can_place(position, radius):
		return -1
	return _insert(kind, position, radius)


func move_feature(id: int, position: Vector2) -> bool:
	if not features.has(id):
		return false
	var feature: Dictionary = features[id]
	if not can_place(position, float(feature["radius"]), id):
		return false
	feature["position"] = position
	return true


## Grade represents improved equipment on the same footprint, not an unlock.
func upgrade_feature(id: int) -> bool:
	if not features.has(id):
		return false
	var feature: Dictionary = features[id]
	if int(feature["grade"]) >= MAX_UPGRADE:
		return false
	feature["grade"] = int(feature["grade"]) + 1
	return true


func remove_feature(id: int) -> bool:
	return features.erase(id)


## Variant-compatible snapshot, with detached nested arrays and dictionaries.
func to_dict() -> Dictionary:
	return {"tiles": tiles, "paths": paths.duplicate(true),
		"features": features.duplicate(true), "next_id": next_id}


static func from_dict(data: Dictionary) -> ParkArea:
	if not data.has("tiles") or not data["tiles"] is Rect2i:
		return null
	var park: ParkArea = ParkArea.new()
	park.tiles = data["tiles"]
	if park.tiles.size.x <= 0 or park.tiles.size.y <= 0:
		return null
	park.paths = (data.get("paths", []) as Array).duplicate(true)
	park.features = (data.get("features", {}) as Dictionary).duplicate(true)
	park.next_id = maxi(1, int(data.get("next_id", 1)))
	for id_v: Variant in park.features.keys():
		park.next_id = maxi(park.next_id, int(id_v) + 1)
	return park
