class_name TestCalendarSeason
extends RefCounted
## The season and temperature follow the date on screen, also in a save whose day count and months have drifted apart.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(3, 64, 64)
	w.month_count = 4
	w.tick_count = 11 * w.ticks_per_month
	w.tick(1)
	check.call(w.wide.weather.season == WeatherSystem.Season.SPRING and w.wide.weather.temperature > 8.0, "Calendar: May is spring and mild (%s %d)" % [w.wide.weather.season_name(), roundi(w.wide.weather.temperature)])
