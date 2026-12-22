class_name TestUiHider
extends RefCounted
## The clean-picture key hides what is showing and brings back exactly that, not panels that were closed.


static func run(assert_fn: Callable) -> void:
	var root: Node = Node.new()
	var a: CanvasLayer = CanvasLayer.new()
	var b: CanvasLayer = CanvasLayer.new()
	var closed: CanvasLayer = CanvasLayer.new()
	var menu: CanvasLayer = CanvasLayer.new()
	closed.visible = false
	for l: CanvasLayer in [a, b, closed, menu]:
		root.add_child(l)
	var hidden: Array[CanvasLayer] = UiHider.hide(root, [menu] as Array[CanvasLayer])
	assert_fn.call(not a.visible and not b.visible and menu.visible, "Shown layers are hidden and the kept one stays")
	assert_fn.call(hidden.size() == 2, "Only layers that were showing are remembered")
	UiHider.show(hidden)
	assert_fn.call(a.visible and b.visible and not closed.visible, "They come back, and a closed panel stays closed")
	root.free()
