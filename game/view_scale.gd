class_name ViewScale
extends RefCounted
## The city view looks through a narrow lens from far away. Everything that hides or simplifies with distance is stretched by the same
## factor, so what you see depends on how much of the city is on screen and not on how far away the camera stands.

const META: StringName = &"view_range"

static var factor: float = 1.0


## Shows this node between two distances, given as if the camera had its normal wide lens.
static func set_range(node: GeometryInstance3D, begin: float, end: float) -> void:
	node.set_meta(META, Vector2(begin, end))
	_apply(node)


static func set_factor(root: Node, p_factor: float) -> void:
	if is_equal_approx(p_factor, factor):
		return
	factor = p_factor
	if root == null:
		return
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if node.has_meta(META):
			_apply(node as GeometryInstance3D)


static func _apply(node: GeometryInstance3D) -> void:
	var r: Vector2 = node.get_meta(META) as Vector2
	node.visibility_range_begin = r.x * factor
	node.visibility_range_end = r.y * factor
