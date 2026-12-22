class_name TrafficClock
extends RefCounted
## How busy the streets are at a time of day: quiet at night, full in the morning and evening rush, steady at midday.
## time_of_day follows DayNightController: 0.0 is midnight, 0.5 is noon.

const NIGHT: float = 0.25


## Share of the day's cars that are on the road, from NIGHT to 1.0.
static func share(time_of_day: float) -> float:
	var h: float = fposmod(time_of_day, 1.0) * 24.0
	var level: float = 0.30 + 0.30 * _bump(h, 13.0, 3.5) + 0.75 * _bump(h, 8.0, 1.2) + 0.75 * _bump(h, 17.3, 1.5)
	return clampf(level, NIGHT, 1.0)


static func is_rush_hour(time_of_day: float) -> bool:
	var h: float = fposmod(time_of_day, 1.0) * 24.0
	return (h >= 7.0 and h <= 9.0) or (h >= 16.5 and h <= 18.5)


static func _bump(h: float, centre: float, width: float) -> float:
	var d: float = (h - centre) / width
	return exp(-d * d)
