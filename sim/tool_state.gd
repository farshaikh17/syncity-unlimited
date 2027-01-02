class_name ToolState
extends RefCounted
## Pure tool state machine: active tool mode, hover tile, and drag rect/line previews.

enum Mode { NONE, ROAD, ZONE, BULLDOZE, UTILITY, SERVICE, ROUNDABOUT, RAMP, TRANSIT, JUNCTION, FLIP, INTERCHANGE, TRUCKS, BUS_LANE, LANES, RESHAPE, TOLL, FLYOVER, PATH, FOOTBRIDGE, WATERFRONT, PLANT_TREES, PARK }

signal mode_changed(new_mode: Mode)

var mode: Mode = Mode.NONE
var road_type: String = "street"
var road_shape: RoadShapes.Shape = RoadShapes.Shape.STRAIGHT
## "ground", "bridge" or "tunnel".
var road_level: String = "ground"
var one_way: bool = false
var roundabout_radius: int = 1
var interchange_rotation: int = 0
## "diamond" or "cloverleaf".
var interchange_kind: String = "diamond"
var bend_stage: int = 0 # three-click curve: 0 not started, 1 start chosen, 2 bend chosen
var bend_via: Vector2i = Vector2i(-1, -1)
var junction_control: String = "lights"
var transit_mode: String = "bus"
var path_kind: String = "footpath" # what the path tool lays, see WalkPaths.KINDS
var middle_use: String = "park" # what the reshape tool puts in the middle, see RoadReshape.USES
var rail_place: String = "middle" # where the next train line runs, see TransitSystem.RAIL_PLACES
var transit_stops: Array[Vector2i] = []
var zone_type: int = Zones.Type.RESIDENTIAL_LOW
var service_id: String = ""
var waterfront_kind: int = WaterfrontSystem.NONE
## "single", "row", or "forest" for Mode.PLANT_TREES.
var tree_mode: String = "single"
var tree_brush_radius: int = TerrainTools.DEFAULT_FOREST_RADIUS
var paint_tiles: Array[Vector2i] = []
var park_submode: String = "drag" ## "drag", "add", "move", "upgrade", "remove"
var park_feature: String = "bench"
var park_selected_sid: int = -1
var park_selected_feature: int = -1
var hovered_tile: Vector2i = Vector2i(-1, -1)
var drag_start: Vector2i = Vector2i(-1, -1)
var is_dragging: bool = false


func set_mode(new_mode: Mode) -> void:
	if mode == new_mode:
		return
	cancel_drag()
	mode = new_mode
	mode_changed.emit(mode)


func update_hover(tile: Vector2i) -> void:
	hovered_tile = tile


func begin_drag(tile: Vector2i) -> void:
	if mode == Mode.NONE or tile.x < 0 or tile.y < 0:
		return
	drag_start = tile
	hovered_tile = tile
	is_dragging = true


func cancel_drag() -> void:
	bend_stage = 0
	bend_via = Vector2i(-1, -1)
	paint_tiles.clear()
	is_dragging = false
	drag_start = Vector2i(-1, -1)


func end_drag(bounds: Rect2i) -> Array[Vector2i]:
	if not is_dragging:
		return []
	var tiles: Array[Vector2i] = get_preview_tiles(bounds)
	cancel_drag()
	return tiles


func get_drag_rect(bounds: Rect2i) -> Rect2i:
	if not is_dragging:
		return Rect2i()
	return TilePicking.rect_between(drag_start, hovered_tile, bounds)


func get_preview_tiles(bounds: Rect2i) -> Array[Vector2i]:
	if mode == Mode.ROUNDABOUT:
		return RoadShapes.ring(hovered_tile, roundabout_radius, bounds) if bounds.has_point(hovered_tile) else []
	if is_dragging and bounds.has_point(drag_start):
		var end_pt: Vector2i = hovered_tile if bounds.has_point(hovered_tile) else drag_start
		if mode == Mode.ROAD:
			return RoadShapes.tiles_for(road_shape, drag_start, end_pt, bounds, bend_via if bend_stage >= 2 else Vector2i(-1, -1))
		if mode == Mode.UTILITY and (service_id == "power_line" or service_id == "water_pipe"):
			return TilePicking.axis_line_to_tiles(drag_start, end_pt, bounds)
		if mode == Mode.ZONE or mode == Mode.BULLDOZE:
			return TilePicking.rect_to_tiles(drag_start, end_pt, bounds)
		return [drag_start]
	if bounds.has_point(hovered_tile):
		return [hovered_tile]
	return []
