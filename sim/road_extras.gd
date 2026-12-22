class_name RoadExtras
extends RefCounted
## What a road tile has beyond its type: the way traffic must flow, whether it is a bridge, tunnel or ramp, and whether it is part of a
## roundabout. Kept apart from the tile map so old saves load unchanged. Saved with the runtime state.

var one_way: Dictionary = {} # Vector2i tile -> direction index into RoadGraph.DIRS that traffic must follow
var levels: Dictionary = {} # Vector2i tile -> RoadGraph.LEVEL_*
var roundabout: Dictionary = {} # Vector2i tile -> true
var junction: Dictionary = {} # Vector2i tile -> "stop" or "lights", the player's choice for a junction (none = automatic)
var span: Dictionary = {} # Vector2i tile -> direction index (into RoadGraph.DIRS) of a bridge deck passing over the road on this tile
var no_trucks: Dictionary = {} # Vector2i tile -> true on a road where trucks are banned
var centers: Array = [] # [{"c": Vector2i, "r": int}] of built roundabouts, for drawing the island


func erase_tile(t: Vector2i) -> void:
	one_way.erase(t)
	levels.erase(t)
	roundabout.erase(t)
	junction.erase(t)
	no_trucks.erase(t)


func is_empty() -> bool:
	return one_way.is_empty() and levels.is_empty() and roundabout.is_empty() and junction.is_empty() and span.is_empty() and no_trucks.is_empty() and centers.is_empty()
