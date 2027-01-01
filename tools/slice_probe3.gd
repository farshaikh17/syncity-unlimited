extends SceneTree
## Per-slice timing in the 50k test city.  godot --headless --path . --script res://tools/slice_probe3.gd
func _init() -> void:
	var w: SimWorld = TestPerformance.build_big_city()
	w.tick(10)
	var worst: Array = []
	var wd: float = 0.0
	for d: int in range(120):
		var tot: float = 0.0
		var p: int = 0
		w.finish_day()
		while true:
			var t0: int = Time.get_ticks_usec()
			var done: bool = w.advance_part()
			var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
			tot += ms
			p += 1
			worst.append([ms, w.tick_count, p])
			if done:
				break
		wd = maxf(wd, tot)
	worst.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	print("pop ", w.demand_model.pop_total, " worst day ", wd)
	for i: int in range(12):
		print("slice %.1f ms  tick %d part %d (day of month %d)" % [worst[i][0], worst[i][1], worst[i][2], (int(worst[i][1]) - 1) % w.ticks_per_month + 1])
	quit()
