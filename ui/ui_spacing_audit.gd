class_name UiSpacingAudit
extends RefCounted
## Looks at a screen that is open and lists every text that breaks the spacing rules of WheelStyle (docs/UI-PREMIUM.md):
##  - a text is cut off (more lines or width than its box gives it);
##  - a text is nearer to the edge of its panel, button or the window than WheelStyle.EDGE_PAD;
##  - a text inside a round shape is nearer to the circle's edge than WheelStyle.CIRCLE_CLEAR of its width;
##  - two texts overlap.
## Used by tests/test_ui_spacing.gd; it can be called on any Control.

## A text and where its letters really are (not the box that holds it).
static func text_rect(c: Control) -> Rect2:
	var text: String = ""
	var font: Font = null
	var size: int = 0
	var align: int = HORIZONTAL_ALIGNMENT_LEFT
	var wrap: bool = false
	var inner: Rect2 = Rect2(Vector2.ZERO, c.size)
	if c is Label:
		var l: Label = c as Label
		text = l.text.to_upper() if l.uppercase else l.text
		font = l.get_theme_font("font")
		size = l.get_theme_font_size("font_size")
		align = l.horizontal_alignment
		wrap = l.autowrap_mode != TextServer.AUTOWRAP_OFF
	elif c is Button:
		var b: Button = c as Button
		text = b.text
		font = b.get_theme_font("font")
		size = b.get_theme_font_size("font_size")
		align = b.alignment
		var box: StyleBox = b.get_theme_stylebox("normal")
		if box != null:
			inner = Rect2(Vector2(box.get_margin(SIDE_LEFT), box.get_margin(SIDE_TOP)), c.size - box.get_minimum_size())
	if text.is_empty() or font == null:
		return Rect2()
	var width: float = inner.size.x if wrap else -1.0
	var shape: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size)
	var line_w: float = minf(shape.x, inner.size.x) if wrap else shape.x
	var x: float = inner.position.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x += (inner.size.x - line_w) * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x += inner.size.x - line_w
	var y: float = inner.position.y
	if c is Button or (c is Label and (c as Label).vertical_alignment == VERTICAL_ALIGNMENT_CENTER):
		y += (inner.size.y - shape.y) * 0.5
	var height: float = shape.y
	if c is Label:
		# The gap between lines (often negative on tight labels) is counted once between each pair of lines.
		height += float(maxi(0, (c as Label).get_line_count() - 1) * (c as Label).get_theme_constant("line_spacing"))
	var global: Vector2 = c.get_global_transform_with_canvas().origin
	return Rect2(global + Vector2(x, y), Vector2(line_w, height))


static func _shown(c: Node) -> bool:
	var n: Node = c
	while n != null:
		if n is CanvasItem and not (n as CanvasItem).visible:
			return false
		if n is CanvasItem and (n as CanvasItem).modulate.a < 0.05:
			return false
		n = n.get_parent()
	return true


static func texts(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	_collect(root, out)
	return out


static func _collect(n: Node, out: Array[Control]) -> void:
	if n is Control and _shown(n):
		var c: Control = n as Control
		if (c is Label and not (c as Label).text.is_empty()) or (c is Button and not (c as Button).text.is_empty()):
			out.append(c)
	for child: Node in n.get_children():
		_collect(child, out)


## The nearest ancestor that is a visible box for the text: a panel, a button, a scroll area that clips.
static func box_of(c: Control) -> Control:
	var n: Node = c if c is Button else c.get_parent()
	while n != null:
		if n is PanelContainer or n is Panel or n is Button or (n is ScrollContainer):
			return n as Control
		n = n.get_parent()
	return null


## Problems found on a screen: text lines. `window` is the area the screen lives in.
static func audit(root: Node, window: Rect2, pad: float = WheelStyle.EDGE_PAD) -> PackedStringArray:
	var problems: PackedStringArray = []
	var found: Array[Control] = texts(root)
	var rects: Array[Rect2] = []
	for c: Control in found:
		var r: Rect2 = text_rect(c)
		rects.append(r)
		var name: String = "\"%s\" (%s)" % [_words(c), c.get_class()]
		if r.size.x <= 0.0:
			continue
		if c is Label:
			var l: Label = c as Label
			var font: Font = l.get_theme_font("font")
			var size: int = l.get_theme_font_size("font_size")
			var text: String = l.text.to_upper() if l.uppercase else l.text
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
				if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x > l.size.x + 1.0 and (l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
					problems.append("%s is cut off: needs more width than %d" % [name, int(l.size.x)])
			else:
				var needs: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, size).y
				if l.max_lines_visible > 0 and needs > font.get_height(size) * float(l.max_lines_visible) + 1.0:
					problems.append("%s is cut off: more than %d lines" % [name, l.max_lines_visible])
				var longest: float = 0.0
				for word: String in text.split(" ", false):
					longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x)
				if longest > l.size.x + 1.0:
					problems.append("%s has a word wider than its box" % name)
		if not window.grow(0.5).encloses(r.grow(pad - 0.5)) and window.size.x > 0.0 and window.intersects(r):
			problems.append("%s is nearer than %d px to the window's edge" % [name, int(pad)])
		var box: Control = box_of(c)
		if box != null and box != c:
			var br: Rect2 = box.get_global_rect()
			if br.size.x > 0.0 and not br.grow(-pad + 0.5).encloses(r):
				problems.append("%s is nearer than %d px to the edge of its panel" % [name, int(pad)])
		elif c is Button:
			var cr: Rect2 = c.get_global_rect()
			if not cr.grow(-pad + 0.5).encloses(r) and not (c.get_theme_stylebox("normal") is StyleBoxFlat and (c.get_theme_stylebox("normal") as StyleBoxFlat).corner_radius_top_left >= int(c.size.y * 0.45)):
				problems.append("%s is nearer than %d px to the edge of its button" % [name, int(pad)])
	for i: int in found.size():
		for j: int in range(i + 1, found.size()):
			if rects[i].size.x <= 0.0 or rects[j].size.x <= 0.0:
				continue
			if found[i].is_ancestor_of(found[j]) or found[j].is_ancestor_of(found[i]):
				continue
			var overlap: Rect2 = rects[i].intersection(rects[j])
			if overlap.size.x > 1.0 and overlap.size.y > 1.0:
				problems.append("\"%s\" and \"%s\" overlap" % [_words(found[i]), _words(found[j])])
	return problems


## Text in a round shape (the wheel's middle, the bubbles): each text keeps CIRCLE_CLEAR of the circle's width clear at its own height.
static func audit_circle(texts_in: Array[Control], centre: Vector2, diameter: float) -> PackedStringArray:
	var problems: PackedStringArray = []
	for c: Control in texts_in:
		var r: Rect2 = text_rect(c)
		if r.size.x <= 0.0:
			continue
		var far: float = maxf(absf(r.position.y - centre.y), absf(r.end.y - centre.y))
		var room: float = WheelStyle.circle_room(diameter, far)
		if r.size.x > room + 1.0:
			problems.append("\"%s\" is %d px wide where only %d px keep %d%% of the circle clear" % [_words(c), int(r.size.x), int(room), int(WheelStyle.CIRCLE_CLEAR * 100.0)])
		var x_off: float = maxf(absf(r.position.x - centre.x), absf(r.end.x - centre.x))
		var edge: float = sqrt(maxf(0.0, (diameter * 0.5) * (diameter * 0.5) - far * far)) - x_off
		if edge < WheelStyle.CIRCLE_CLEAR * diameter - 1.0:
			problems.append("\"%s\" is only %d px from the circle's edge (needs %d)" % [_words(c), int(edge), int(WheelStyle.CIRCLE_CLEAR * diameter)])
	return problems


static func _words(c: Control) -> String:
	return (c as Label).text if c is Label else (c as Button).text
