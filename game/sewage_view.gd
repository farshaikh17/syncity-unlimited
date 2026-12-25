class_name SewageView
extends RefCounted
## A simple stand-in for the sewage / water pollution map view (§16). GPT restyles this later.
## Holds the last-computed water pollution so a view can colour the map by it.

var pollution: GridLayer

func _init(p_width: int = 256, p_height: int = 256) -> void:
	pollution = GridLayer.new(p_width, p_height, GridLayer.DataType.FLOAT, 0.0)

## Recolour from the civics water pollution layer.
func set_from(world: SimWorld) -> void:
	var src: PackedFloat32Array = world.civics.water_pollution.raw_floats()
	var dst: PackedFloat32Array = pollution.raw_floats()
	for i: int in range(dst.size()):
		dst[i] = src[i] if i < src.size() else 0.0
