class_name DamSystem
extends RefCounted
## Dam flood risk (V3-703). Dams hold back water; if a dam fails the water downstream floods.
## The present terrain has one water level and rivers lie at sea level in gentle valleys, so
# there is no height difference to reservoir behind a dam: dams cannot yet be placed. See the
# To plan: issue about terrain for dams. This system tracks dam risk so it is ready when the
# terrain supports it, without changing any drawing code.

## Registered dams: dam_id -> {"at_risk": bool}.
var dams: Dictionary = {}

## Register a dam.
func register_dam(dam_id: String) -> void:
	if not dams.has(dam_id):
		dams[dam_id] = {"at_risk": false}

## Mark a dam as at risk of failure (poorly sited or left unpaid).
func set_at_risk(dam_id: String, at_risk: bool) -> void:
	if dams.has(dam_id):
		dams[dam_id] = {"at_risk": bool(at_risk)}


## Whether a registered dam is at risk of failing.
func is_at_risk(dam_id: String) -> bool:
	return bool(dams.get(dam_id, {}).get("at_risk", false))


## Whether any dam in the city is at risk.
func any_at_risk() -> bool:
	for d in dams.values():
		if bool(d.get("at_risk", false)):
			return true
	return false


## Whether a dam at these heights could hold back a reservoir. Returns false when the ground
## is flat: the current terrain has rivers at sea level with gentle valleys, so a dam has no
## height difference to hold water behind it.
static func can_hold_reservoir(upstream_height: float, downstream_height: float) -> bool:
	return upstream_height > downstream_height + 1.0


## Whether a dam at this tile would hold back water: upstream is higher than downstream.
## Checks the four neighbouring tiles: if any side drops enough, water can pool behind it.
static func valid_dam_site(world: SimWorld, tile: Vector2i) -> bool:
	var t: float = world.terrain.get_tile_height(tile.x, tile.y)
	for d in world.road_graph.DIRS:
		var n: Vector2i = tile + d
		if not world.terrain.in_tile_bounds(n.x, n.y):
			continue
		var nh: float = world.terrain.get_tile_height(n.x, n.y)
		# Water pools behind the dam: the dam tile must be higher than the downstream side.
		if can_hold_reservoir(t, nh):
			return true
	return false


func to_dict() -> Dictionary:
	return {"dams": dams.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	dams = (data.get("dams", {}) as Dictionary).duplicate(true)

