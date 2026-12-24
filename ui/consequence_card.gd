class_name ConsequenceCard
extends Control
## A card shown before confirming a big or risky placement: what it costs,
## what it brings and what it could damage, with Build and Cancel. Cheap,
## risk-free things keep the one-line hover text and never show this card.
## Built from code only, no .tscn scene, so it can be added to the tree
## from main.gd without a scene file.

signal build_confirmed(service_id: String, tile: Vector2i)
signal cancelled()

var _service_id: String = ""
var _tile: Vector2i = Vector2i(-1, -1)
var _result: Dictionary = {}
var _is_open: bool = false

func _ready() -> void:
	hide()


func show(result: Dictionary, service_id: String, tile: Vector2i) -> void:
	_result = result
	_service_id = service_id
	_tile = tile
	_is_open = true
	visible = true


func hide() -> void:
	_is_open = false
	visible = false


func is_open() -> bool:
	return _is_open


func _benefit_label(key: String) -> String:
	match key:
		"power":
			return "Power"
		"water":
			return "Water"
		"jobs":
			return "Jobs"
		"visitors":
			return "Visitors a month"
		"land_value":
			return "Land value"
		"happiness":
			return "Happiness"
		"homes_reached":
			return "Homes reached"
	return key


func _benefit_value(key: String, value: Variant) -> String:
	var n: float = float(value)
	match key:
		"power":
			return "%d" % int(n)
		"water":
			return "%d" % int(n)
		"jobs":
			return "%d" % int(n)
		"homes_reached":
			return "%d" % int(n)
		"visitors":
			return "%d" % int(n)
		"land_value":
			return "%d" % int(n)
		"happiness":
			return "%d" % int(n)
	return str(value)
