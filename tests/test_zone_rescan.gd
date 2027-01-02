extends RefCounted
## Zoning more land next to land that was zoned before must not leave zoned tiles without plots:
## clearing an empty plot that reaches out of the scanned area used to leave its outer tiles unlooked at.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(11, 64, 64)
	w.terrain.heights.fill(12.0)
	w.milestones.unlock_all()
	w.funds = 5000000
	for y: int in range(8, 60, 8):
		w.command_bus.place_road(Vector2i(4, y), Vector2i(60, y), "street")
	for x: int in range(8, 60, 12):
		w.command_bus.place_road(Vector2i(x, 4), Vector2i(x, 60), "street")
	# Small rectangles beside the roads, one after the other, the way a player paints them.
	for y: int in range(8, 60, 8):
		for x: int in range(5, 58, 4):
			for off: Vector2i in [Vector2i(1, -3), Vector2i(-1, 1)]:
				w.command_bus.zone_area(Rect2i(Vector2i(x, y) + off, Vector2i(3, 3)), Zones.Type.RESIDENTIAL_LOW)
	var ls: LotSubdivider = w.lot_subdivider
	var after_commands: int = ls.lots.size()
	var open_tiles: int = _open_beside_road(w)
	ls.update_region(Rect2i(0, 0, w.width, w.height), w.zone_layer, w.road_graph, w.terrain, true)
	check.call(ls.lots.size() == after_commands, "A full rescan finds no plot the zoning commands missed (%d plots, a full scan gives %d)" % [after_commands, ls.lots.size()])
	check.call(open_tiles == 0, "Every zoned tile beside a road has a plot (%d without)" % open_tiles)


static func _open_beside_road(w: SimWorld) -> int:
	var n: int = 0
	for y: int in range(w.height):
		for x: int in range(w.width):
			if int(w.zone_layer.get_value(x, y)) == Zones.Type.NONE or not w.lot_subdivider.get_lot_at(x, y).is_empty():
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if w.road_graph.has_road(Vector2i(x, y) + d):
					n += 1
					break
	return n
