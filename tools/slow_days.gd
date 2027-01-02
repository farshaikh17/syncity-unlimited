extends SceneTree
## Lists the slowest shares of a day in the 50,000-person benchmark city (month, day of month, slice) so that the slow work can be found.
## godot --headless --path . --script res://tools/slow_days.gd -- [months, default 12]
func _init() -> void:
	call_deferred("_go")

func _go() -> void:
	MegaProjects.instant_build = true
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var months: int = int(args[0]) if args.size() > 0 else 12
	var world: SimWorld = TestPerformance.build_big_city()
	var rows: Array = []
	var by_day: Array = []
	for i: int in range(30):
		by_day.append(0.0)
	for m: int in range(months):
		for d: int in range(30):
			world.finish_day()
			var part: int = 0
			var day_ms: float = 0.0
			var over: bool = false
			while not over:
				var t0: int = Time.get_ticks_usec()
				over = world.advance_part()
				rows.append([float(Time.get_ticks_usec() - t0) / 1000.0, m, d + 1, part])
				day_ms += float(rows[rows.size() - 1][0])
				if d == 29 and m > 0:
					print("D30 month %d slice %d %.1f" % [m, part, float(rows[rows.size() - 1][0])])
				part += 1
			if m > 0:
				by_day[d] += day_ms / float(maxi(1, months - 1))
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i: int in range(mini(25, rows.size())):
		print("SLOW %.1f ms  month %d day %d slice %d" % [rows[i][0], rows[i][1], rows[i][2], rows[i][3]])
	var line: String = ""
	for d: int in range(30):
		line += "%d:%.0f " % [d + 1, by_day[d]]
	print("DAYS ms (average over months after the first) " + line)
	quit(0)
