extends SceneTree
## Experiment: does a city that has stopped growing grow again when more land is zoned?
## godot --headless --path . --script res://tools/zone_more_probe.gd -- <save> <months>
func _play(w: SimWorld, months: int) -> void:
	for m: int in range(months):
		w.tick(30)
func _types(w: SimWorld, x: int, y: int) -> String:
	var out: Array[String] = []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if w.road_graph.has_road(Vector2i(x, y) + d):
			out.append(w.road_graph.get_road_type(Vector2i(x, y) + d))
	return str(out)


func _zoned(w: SimWorld) -> int:
	var n: int = 0
	for y: int in range(w.height):
		for x: int in range(w.width):
			if int(w.zone_layer.get_value(x, y)) != 0:
				n += 1
	return n


func _init() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var months: int = int(a[1])
	var control: SimWorld = SaveLoad.load_from_file(a[0])
	var p0: int = control.demand_model.pop_total
	_play(control, months)
	print("CONTROL  %d -> %d people after %d months, funds %d" % [p0, control.demand_model.pop_total, months, control.funds])
	var w: SimWorld = SaveLoad.load_from_file(a[0])
	var zones_before: int = _zoned(w)
	var added: int = 0
	var roads: Array = w.road_graph.road_tiles.keys()
	roads.sort()
	var tried: int = 0
	for r_v: Variant in roads:
		var r: Vector2i = r_v as Vector2i if r_v is Vector2i else Vector2i(int(r_v) % w.width, int(r_v) / w.width)
		if (r.x + r.y * 7) % 5 != 0 or w.road_graph.get_road_type(r) in ["highway", "ramp"] or r.y < 6 or r.x < 6:
			continue
		for off: Vector2i in [Vector2i(1, -3), Vector2i(-3, 1), Vector2i(1, 1)]:
			var rect: Rect2i = Rect2i(r + off, Vector2i(3, 3)) if off != Vector2i(1, -3) else Rect2i(r + Vector2i(0, -3), Vector2i(3, 3))
			tried += 1
			if w.funds > 100000 and w.command_bus.zone_area(rect, Zones.Type.RESIDENTIAL_LOW):
				added += 1
	print("zoned %d new rectangles of %d tried" % [added, tried])
	print("zoned tiles ", zones_before, " -> ", _zoned(w))
	var nolot: int = 0
	var shown: int = 0
	for y: int in range(w.height):
		for x: int in range(w.width):
			if int(w.zone_layer.get_value(x, y)) != 0 and w.lot_subdivider.get_lot_at(x, y).is_empty():
				nolot += 1
				if shown < 5:
					shown += 1
					var adj: int = 0
					for d: Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
						if w.road_graph.has_road(Vector2i(x, y) + d):
							adj += 1
					print("zoned tile without lot at ", x, ",", y, " zone ", int(w.zone_layer.get_value(x, y)), " roads touching ", adj, " building ", w.tile_to_building[y * w.width + x], " road types ", _types(w, x, y))
	var ls: LotSubdivider = w.lot_subdivider
	for t: Vector2i in [Vector2i(19, 11), Vector2i(21, 7)]:
		print("debug ", t, " tile_to_lot ", ls.tile_to_lot[t.y * w.width + t.x], " blocked ", ls._blocked(w.terrain, t.x, t.y), " path ", ls._is_path_tile(t), " dir ", ls._adjacent_road_dir(t, w.road_graph, ls.walk_street_ok(int(w.zone_layer.get_value(t.x, t.y)))), " zone ", int(w.zone_layer.get_value(t.x, t.y)))
	var before_n: int = ls.lots.size()
	ls.update_region(Rect2i(0, 0, w.width, w.height), w.zone_layer, w.road_graph, w.terrain, true)
	print("debug2 lots ", before_n, " -> ", ls.lots.size(), " tile_to_lot(19,11) ", ls.tile_to_lot[11 * w.width + 19])
	print("zoned tiles with no lot: ", nolot)
	var lots: int = w.lot_subdivider.lots.size()
	_play(w, months)
	print("ZONED    %d -> %d people after %d months, funds %d, lots now %d (was %d in save)" % [p0, w.demand_model.pop_total, months, w.funds, w.lot_subdivider.lots.size(), lots])
	print("bars R %.2f limits %s held %s" % [w.demand_model.bar_r, str(w.demand_model.limits), str(w.demand_model.held_back)])
	quit()
