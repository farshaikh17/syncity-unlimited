class_name TestQueryYard
extends RefCounted
## V3-148: a zoned tile that is a yard, or out of reach of a road, is not called "too small".


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.command_bus.zone_area(Rect2i(30, 61, 25, 12), Zones.Type.RESIDENTIAL_LOW, false, false)
	var yard: Vector2i = Vector2i(-1, -1)
	var far: Vector2i = Vector2i(-1, -1)
	for y: int in range(w.height):
		for x: int in range(w.width):
			if int(w.zone_layer.get_value(x, y)) == Zones.Type.NONE or w.road_graph.has_road(Vector2i(x, y)):
				continue
			if not w.lot_subdivider.yard_owner(x, y).is_empty():
				yard = Vector2i(x, y)
			elif w.lot_subdivider.get_lot_at(x, y).is_empty():
				far = Vector2i(x, y)
	check.call(yard.x >= 0 and far.x >= 0, "Query: found a yard %s and a spot out of reach %s" % [str(yard), str(far)])
	for t: Vector2i in [yard, far]:
		if t.x >= 0 and w.get_building_at(t.x, t.y).is_empty():
			check.call(not str(Query.land(w, t)).contains("too small"), "Query: no false \"too small\" at %s" % str(t))
