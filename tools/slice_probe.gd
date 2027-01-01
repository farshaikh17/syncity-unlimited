extends SceneTree
## godot --headless --path . --script res://tools/slice_probe.gd -- res://assets/showcase/grown_union_harbor.city [months]
func _init() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var w: SimWorld = SaveLoad.load_from_file(a[0])
	var months: int = int(a[1]) if a.size() > 1 else 3
	w.tick(30)
	var worst: Array = []
	var day_tot: float = 0.0
	var worst_day: float = 0.0
	var parts: int = 0
	for d: int in range(months * 30):
		day_tot = 0.0
		parts = 0
		w.finish_day()
		while true:
			var t0: int = Time.get_ticks_usec()
			var done: bool = w.advance_part()
			var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
			day_tot += ms
			parts += 1
			worst.append([ms, d % 30 + 1, parts])
			if done:
				break
		worst_day = maxf(worst_day, day_tot)
	worst.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	print("pop ", w.demand_model.pop_total, " worst whole day ", worst_day, " ms; slices per day ", parts)
	for i: int in range(8):
		print("slice %.1f ms  day_of_month %d part %d" % worst[i])
	quit()
