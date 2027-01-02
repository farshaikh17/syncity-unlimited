class_name TestTimeAndEvents
extends RefCounted
## JOB 22 (Time and events): seasons, weekends, rush hours, and city events change traffic and demand.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(22, 64, 64)
	w.terrain.heights.fill(2.0)
	w.milestones.enforce_unlocks = false
	w.funds = 200000
	w.demand_model.pop_total = 3000

	# 1. Weekday vs weekend schedule and rush hours
	w.tick_count = 0 # Monday
	check.call(not TrafficClock.is_weekend(w.tick_count, w.ticks_per_week) and TrafficClock.day_name(w.tick_count, w.ticks_per_week) == "Mon", "Time: tick 0 is Monday (weekday)")
	check.call(TrafficClock.is_rush_hour_for_world(w, 8.0 / 24.0), "Time: 8:00 on Monday is rush hour")
	w.tick_count = 5 # Saturday
	check.call(TrafficClock.is_weekend(w.tick_count, w.ticks_per_week) and TrafficClock.day_name(w.tick_count, w.ticks_per_week) == "Sat", "Time: tick 5 is Saturday (weekend)")
	check.call(not TrafficClock.is_rush_hour_for_world(w, 8.0 / 24.0), "Time: 8:00 on Saturday is not commuter rush hour")
	var wk_morning: float = TrafficClock.share_for_world(w, 8.0 / 24.0)
	w.tick_count = 1 # Tuesday
	var wd_morning: float = TrafficClock.share_for_world(w, 8.0 / 24.0)
	check.call(wd_morning > wk_morning, "Time: weekday morning rush is busier than Saturday morning (%.2f > %.2f)" % [wd_morning, wk_morning])

	# 2. Seasons shift traffic and R/C/I/tourism demand multipliers
	w.month_count = 6 # July -> SUMMER
	var sum_mods: Dictionary = TrafficClock.demand_multipliers(w)
	w.month_count = 0 # January -> WINTER
	var win_mods: Dictionary = TrafficClock.demand_multipliers(w)
	check.call(float(sum_mods["c"]) > float(win_mods["c"]), "Seasons: summer commercial demand exceeds winter (%.2f > %.2f)" % [float(sum_mods["c"]), float(win_mods["c"])])
	check.call(float(sum_mods["tourism"]) > float(win_mods["tourism"]), "Seasons: summer tourism multiplier exceeds winter (%.2f > %.2f)" % [float(sum_mods["tourism"]), float(win_mods["tourism"])])
	check.call(float(sum_mods["traffic"]) > float(win_mods["traffic"]), "Seasons: summer traffic exceeds winter (%.2f > %.2f)" % [float(sum_mods["traffic"]), float(win_mods["traffic"])])

	# 3. Weekend lifts commercial demand and lowers industrial demand
	w.month_count = 3 # April -> SPRING
	w.tick_count = 2 # Wednesday
	var wd_dem: Dictionary = TrafficClock.demand_multipliers(w)
	w.tick_count = 6 # Sunday
	var wk_dem: Dictionary = TrafficClock.demand_multipliers(w)
	check.call(float(wk_dem["c"]) > float(wd_dem["c"]) and float(wk_dem["i"]) < float(wd_dem["i"]), "Weekends: commercial rises and industrial dips on weekends")

	# 4. City events (including new seasonal events) boost traffic and demand, then expire cleanly
	w.command_bus.place_road(Vector2i(10, 30), Vector2i(30, 30), "avenue")
	check.call(w.command_bus.place_service(Vector2i(12, 27), "plaza"), "Events: plaza placed")
	w.month_count = 0 # January -> WINTER (preferred season for winter_market)
	check.call(CityEvents.season_turnout_mult(w, "winter_market") > 1.0, "Events: winter_market gets seasonal turnout boost in winter")
	var base_traffic: float = TrafficClock.share_for_world(w, 13.0 / 24.0)
	check.call(w.command_bus.hold_event("winter_market"), "Events: winter_market scheduled")
	w.events.step_month(w)
	check.call(w.events.active_id == "winter_market" and w.events.traffic_mult() > 1.0, "Events: active winter_market raises traffic_mult (%.2f)" % w.events.traffic_mult())
	check.call(float(w.events.demand_mods()["c"]) > 1.0, "Events: active winter_market raises commercial demand")
	var event_traffic: float = TrafficClock.share_for_world(w, 13.0 / 24.0)
	check.call(event_traffic > base_traffic, "Events: active event raises road traffic share (%.2f > %.2f)" % [event_traffic, base_traffic])

	# 5. Save/load round-trip and old-save backward compatibility
	var saved: Dictionary = SaveLoad.save_to_dict(w)
	var loaded: SimWorld = SaveLoad.load_from_dict(saved)
	check.call(loaded.events.active_id == "winter_market" and absf(loaded.events.traffic_boost - w.events.traffic_boost) < 0.001, "Events: active_id and traffic_boost survive save/load")
	var old_save: Dictionary = saved.duplicate(true)
	if old_save.has("runtime") and (old_save["runtime"] as Dictionary).has("events"):
		for k: String in ["active_id", "traffic_boost", "demand_c_boost", "demand_r_boost", "demand_i_boost"]:
			(old_save["runtime"]["events"] as Dictionary).erase(k)
	var from_old: SimWorld = SaveLoad.load_from_dict(old_save)
	check.call(from_old.events.active_id == "" and absf(from_old.events.traffic_boost - 1.0) < 0.001, "Events: old saves without new boost fields load with 1.0 defaults")

	# 6. Event glow decays back to 1.0 when months expire
	w.events.step_month(w)
	w.events.step_month(w)
	check.call(w.events.months == 0 and w.events.active_id == "" and absf(w.events.traffic_mult() - 1.0) < 0.001, "Events: traffic and demand boosts reset to 1.0 after expiry")
