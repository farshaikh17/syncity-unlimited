class_name TrafficClock
extends RefCounted
## How busy the streets are at a time of day: quiet at night, full in the morning and evening rush, steady at midday.
## time_of_day follows DayNightController: 0.0 is midnight, 0.5 is noon.
## Extended for JOB 22 (Time and events): adds seasons, weekends, rush hours, and city-event traffic and demand modifiers.

const NIGHT: float = 0.25
const DAYS_PER_WEEK: int = 7
const DAY_NAMES: Array[String] = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]


## Share of the day's cars that are on the road on a weekday, from NIGHT to 1.0.
static func share(time_of_day: float) -> float:
	var h: float = fposmod(time_of_day, 1.0) * 24.0
	var level: float = 0.30 + 0.30 * _bump(h, 13.0, 3.5) + 0.75 * _bump(h, 8.0, 1.2) + 0.75 * _bump(h, 17.3, 1.5)
	return clampf(level, NIGHT, 1.0)


## Share of cars on a weekend day: no sharp commuter rush spikes, gentler midday-to-evening leisure traffic.
static func weekend_share(time_of_day: float) -> float:
	var h: float = fposmod(time_of_day, 1.0) * 24.0
	var level: float = 0.26 + 0.42 * _bump(h, 14.5, 4.2) + 0.16 * _bump(h, 19.0, 2.2)
	return clampf(level, NIGHT, 0.85)


static func is_rush_hour(time_of_day: float) -> bool:
	var h: float = fposmod(time_of_day, 1.0) * 24.0
	return (h >= 7.0 and h <= 9.0) or (h >= 16.5 and h <= 18.5)


## 0 = Monday .. 6 = Sunday, deterministic from SimWorld.tick_count and ticks_per_week.
static func day_of_week(tick_count: int, ticks_per_week: int = DAYS_PER_WEEK) -> int:
	return posmod(tick_count, maxi(1, ticks_per_week))


static func is_weekend(tick_count: int, ticks_per_week: int = DAYS_PER_WEEK) -> bool:
	return day_of_week(tick_count, ticks_per_week) >= 5


static func day_name(tick_count: int, ticks_per_week: int = DAYS_PER_WEEK) -> String:
	var idx: int = clampi(day_of_week(tick_count, ticks_per_week), 0, DAY_NAMES.size() - 1)
	return DAY_NAMES[idx]


## Seasonal road-traffic multiplier keyed to WeatherSystem.Season.
static func season_traffic_mult(season: int) -> float:
	match season:
		WeatherSystem.Season.SPRING:
			return 1.00
		WeatherSystem.Season.SUMMER:
			return 1.08
		WeatherSystem.Season.AUTUMN:
			return 1.02
		_:
			return 0.88


## Seasonal demand multipliers for residential (r), commercial (c), industrial (i), and tourism.
static func season_demand_mods(season: int) -> Dictionary:
	match season:
		WeatherSystem.Season.SPRING:
			return {"r": 1.04, "c": 1.02, "i": 1.00, "tourism": 1.05}
		WeatherSystem.Season.SUMMER:
			return {"r": 1.02, "c": 1.10, "i": 0.98, "tourism": 1.25}
		WeatherSystem.Season.AUTUMN:
			return {"r": 1.00, "c": 1.03, "i": 1.04, "tourism": 1.00}
		_:
			return {"r": 0.95, "c": 0.92, "i": 1.02, "tourism": 0.78}


## World-aware rush hour check: weekends do not have commuter rush hours.
static func is_rush_hour_for_world(world: SimWorld, time_of_day: float) -> bool:
	if is_weekend(world.tick_count, world.ticks_per_week):
		return false
	return is_rush_hour(time_of_day)


## World-aware road traffic share combining weekday/weekend curve, current season, and any active city event.
static func share_for_world(world: SimWorld, time_of_day: float) -> float:
	var base: float = weekend_share(time_of_day) if is_weekend(world.tick_count, world.ticks_per_week) else share(time_of_day)
	var season: int = WeatherSystem.season_for_month(world.month_count)
	var mult: float = season_traffic_mult(season) * world.events.traffic_mult()
	return clampf(base * mult, NIGHT, 1.35)


## Combined seasonal, weekend, and active city-event demand & traffic multipliers for SimWorld._update_demand_mods().
static func demand_multipliers(world: SimWorld) -> Dictionary:
	var season: int = WeatherSystem.season_for_month(world.month_count)
	var s_mods: Dictionary = season_demand_mods(season)
	var e_mods: Dictionary = world.events.demand_mods()
	var weekend: bool = is_weekend(world.tick_count, world.ticks_per_week)
	var wk_c: float = 1.06 if weekend else 1.0
	var wk_i: float = 0.94 if weekend else 1.0
	return {
		"r": float(s_mods["r"]) * float(e_mods["r"]),
		"c": float(s_mods["c"]) * wk_c * float(e_mods["c"]),
		"i": float(s_mods["i"]) * wk_i * float(e_mods["i"]),
		"tourism": float(s_mods["tourism"]),
		"traffic": season_traffic_mult(season) * world.events.traffic_mult(),
		"weekend": weekend,
		"season": season,
	}


static func _bump(h: float, centre: float, width: float) -> float:
	var d: float = (h - centre) / width
	return exp(-d * d)
