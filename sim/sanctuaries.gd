class_name SanctuarySystem
extends RefCounted
## Nature sanctuaries (§29). The player paints an area as a sanctuary: only paths, visitor centre,
## watch towers and ranger station may be built there. Removing a sanctuary costs money and upsets
## people. Sanctuaries raise nearby land value and tourism demand.

const DEFAULT_PATH: String = "res://data/sanctuaries.json"

var defs: Dictionary = {}
var cost_per_tile: int = 50

func _init() -> void:
	_load_defs(DEFAULT_PATH)


func _load_defs(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		defs = parsed as Dictionary


## Read tuning numbers for this sanctuary system.
func read_tuning(world: SimWorld) -> void:
	var s_cfg: Dictionary = world.tuning.get("sanctuary", {}) as Dictionary
	cost_per_tile = int(s_cfg.get("cost_per_tile", 50))


## True when this tile is inside a sanctuary.
func is_sanctuary(layer: GridLayer, x: int, y: int) -> bool:
	return layer.get_value(x, y) != 0.0


## Buildings that may be placed inside a sanctuary.
static func allowed_in_sanctuary(def_id: String) -> bool:
	var allowed: Array[String] = ["footpath", "cycle_path", "visitor_centre", "watch_tower", "ranger_station"]
	return allowed.has(def_id)


## True when this def may be built on this tile (sanctuary restrictions apply).
func can_build(layer: GridLayer, def_id: String, tile: Vector2i) -> bool:
	if is_sanctuary(layer, tile.x, tile.y):
		return allowed_in_sanctuary(def_id)
	return true


## Paint or unpaint a rectangular area as sanctuary. Returns the net tile count.
func paint(layer: GridLayer, width: int, height: int, rect: Rect2i, sanctuary: bool) -> int:
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, width, height))
	if not clipped.has_area():
		return 0
	var tiles: int = 0
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			var already: bool = layer.get_value(x, y) != 0.0
			if sanctuary and not already:
				layer.set_value(x, y, 1.0)
				tiles += 1
			elif not sanctuary and already:
				layer.set_value(x, y, 0.0)
				tiles -= 1
	return tiles
