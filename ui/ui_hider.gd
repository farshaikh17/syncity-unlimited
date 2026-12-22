class_name UiHider
extends RefCounted
## Hides every visible interface layer under a node (except the ones named) and gives them back later: the "clean picture" key.


## Returns the layers that were hidden, to hand back to `show`.
static func hide(root: Node, keep: Array[CanvasLayer] = []) -> Array[CanvasLayer]:
	var hidden: Array[CanvasLayer] = []
	for child: Node in root.get_children():
		var layer: CanvasLayer = child as CanvasLayer
		if layer != null and layer.visible and not keep.has(layer):
			layer.visible = false
			hidden.append(layer)
	return hidden


static func show(hidden: Array[CanvasLayer]) -> void:
	for layer: CanvasLayer in hidden:
		if is_instance_valid(layer):
			layer.visible = true
