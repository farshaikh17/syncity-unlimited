class_name WeatherSystem
extends RefCounted
## P6-3 Weather and seasons. Fully deterministic from the city seed and the day, with its own number sequence so it never
## disturbs the city's random numbers. The view reads `state`, `wetness`, `snow_cover`, `season` and `autumn`.

enum State { CLEAR, CLOUDY, RAIN, STORM, FOG, SNOW }
enum Season { SPRING, SUMMER, AUTUMN, WINTER }

const STATE_NAMES: Array[String] = ["Clear", "Cloudy", "Rain", "Storm", "Fog", "Snow"]
const SEASON_NAMES: Array[String] = ["Spring", "Summer", "Autumn", "Winter"]
## Days one weather lasts at least, and the extra chance range.
const PERIOD_DAYS: int = 4
## Chances in percent, per season: clear, cloudy, rain, storm, fog (snow replaces rain and storm when it is cold).
const CHANCES: Array = [
	[38, 24, 24, 6, 8],
	[58, 20, 10, 8, 4],
	[28, 26, 22, 6, 18],
	[24, 28, 20, 4, 12],
]
## No weather makes a solar or wind plant fall below this share of its number.
const WORST_FOR_POWER: float = 0.8

signal weather_changed(state: int)
signal season_changed(season: int)

var seed_value: int = 1
var enabled: bool = true
var state: int = State.CLEAR
var season: int = Season.SPRING
var wetness: float = 0.0
var snow_cover: float = 0.0
var temperature: float = 15.0
var wind: float = 0.1
var _period: int = -1
## The climate of this map: temperate, cold, hot, wet or dry. It shifts the temperature and the weather chances.
var climate: String = "temperate"
## Active region pack ID if playing a region pack city.
var pack_id: String = ""
## Monthly mean temperature for this climate, indexed by month of year.
var _climate_temp: Array = []
## Per-season weather chances [clear, cloudy, rain, storm, fog] for this climate.
var _climate_weather: Dictionary = {}
## Tuning for the seasonal demand swing: heating in cold months, cooling in hot months, more water in heat.
var _seasons: Dictionary = {}

const CLIMATES_PATH: String = "res://data/climates.json"
static var _cached_climates: Dictionary = {}


func _init(p_seed: int = 1) -> void:
	seed_value = p_seed
	set_climate("temperate")


## Pick the climate of this map or region. temperate / cold / hot / wet / dry.
func set_climate(id: String) -> void:
	var climates: Dictionary = _climates()
	if not climates.has(id):
		id = "temperate"
	climate = id
	var data: Dictionary = climates.get(id) as Dictionary
	_climate_temp = (data.get("temp", []) as Array).duplicate()
	var w: Array = (data.get("weather", []) as Array).duplicate()
	_climate_weather = {}
	_climate_weather[Season.SPRING] = w[0] if w.size() > 0 else CHANCES[0]
	_climate_weather[Season.SUMMER] = w[1] if w.size() > 1 else CHANCES[1]
	_climate_weather[Season.AUTUMN] = w[2] if w.size() > 2 else CHANCES[2]
	_climate_weather[Season.WINTER] = w[3] if w.size() > 3 else CHANCES[3]


## All climates with monthly mean temperature and per-season weather chances.
static func _climates() -> Dictionary:
	if not _cached_climates.is_empty():
		return _cached_climates
	var file: FileAccess = FileAccess.open(CLIMATES_PATH, FileAccess.READ)
	if file != null:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if typeof(parsed) == TYPE_DICTIONARY:
			_cached_climates = parsed as Dictionary
			return _cached_climates
	_cached_climates = {
		"temperate": {"name": "Temperate", "temp": [2, 4, 9, 14, 18, 21, 23, 22, 18, 13, 7, 3], "weather": CHANCES.duplicate()},
		"cold": {"name": "Cold", "temp": [-6, -4, 1, 7, 13, 17, 20, 18, 13, 7, 1, -3], "weather": [[30, 22, 20, 5, 23], [55, 18, 12, 10, 5], [25, 24, 20, 5, 26], [20, 26, 18, 4, 32]]},
		"hot": {"name": "Hot", "temp": [22, 24, 28, 32, 35, 36, 35, 34, 32, 29, 25, 22], "weather": [[70, 15, 8, 4, 3], [80, 10, 5, 3, 2], [50, 20, 15, 5, 10], [60, 20, 10, 5, 5]]},
		"wet": {"name": "Wet", "temp": [24, 26, 28, 31, 33, 31, 29, 29, 29, 31, 29, 26], "weather": [[30, 20, 30, 10, 10], [50, 15, 25, 5, 5], [20, 15, 35, 10, 20], [30, 20, 30, 10, 10]]},
		"dry": {"name": "Dry", "temp": [18, 20, 25, 30, 34, 36, 35, 34, 32, 29, 23, 19], "weather": [[75, 15, 6, 3, 1], [85, 10, 3, 2, 0], [65, 20, 10, 4, 1], [70, 18, 8, 3, 1]]},
	}
	return _cached_climates


## Mean temperature for a month of this climate, in degrees Celsius.
func climate_temperature(month: int) -> float:
	if _climate_temp.is_empty():
		return base_temperature(month)
	var m: int = posmod(month, 12)
	return float(_climate_temp[m])


## The demand multiplier for `kind` ("power" or "water") in `month`, 1.0 .. 1.20.
## Cold places need more power in winter (heating); hot places more in summer (cooling);
## water use rises in hot months. The swing is moderate and starts at 20%.
func demand_multiplier(month: int, kind: String) -> float:
	if not pack_id.is_empty():
		var pack_mult: float = RegionPacks.get_seasonal_factor(pack_id, month, kind)
		if pack_mult > 0.0:
			return pack_mult
	if _seasons.is_empty():
		_seasons = (Tuning.load_from_file().get("seasons", {}) as Dictionary)
	var swing: float = float(_seasons.get("swing", 0.20))
	var temp: float = climate_temperature(month)
	var need: float = 0.0
	match kind:
		"power":
			var heat: float = float(_seasons.get("power_heat_threshold", 15.0))
			var cool: float = float(_seasons.get("power_cool_threshold", 25.0))
			if temp < heat:
				need = clampf((heat - temp) / maxf(1.0, heat), 0.0, 1.0)
			elif temp > cool:
				need = clampf((temp - cool) / maxf(1.0, cool - heat), 0.0, 1.0)
		"water":
			var hot: float = float(_seasons.get("water_hot_threshold", 20.0))
			if temp > hot:
				need = clampf((temp - hot) / maxf(1.0, 30.0 - hot), 0.0, 1.0)
	return 1.0 + clampf(need, 0.0, 1.0) * swing


static func season_for_month(month: int) -> int:
	match posmod(month, 12):
		2, 3, 4:
			return Season.SPRING
		5, 6, 7:
			return Season.SUMMER
		8, 9, 10:
			return Season.AUTUMN
		_:
			return Season.WINTER


## Colour change of leaves: 0 green, 1 full autumn colours, 0 again when the trees are bare in winter handled by the view.
static func autumn_amount(month: int, day_in_month: int) -> float:
	var m: float = float(posmod(month, 12)) + float(day_in_month) / 30.0
	if m >= 8.0 and m < 9.0:
		return m - 8.0
	if m >= 9.0 and m < 11.0:
		return 1.0
	if m >= 11.0 and m < 12.0:
		return 12.0 - m
	return 0.0


## How bare the broad-leaved trees are: 0 in the growing season, losing leaves from late autumn, bare in winter.
static func bare_amount(month: int, day_in_month: int) -> float:
	var m: float = float(posmod(month, 12)) + float(day_in_month) / 30.0
	if m >= 10.0:
		return clampf((m - 10.0) / 2.0, 0.0, 1.0)
	if m < 2.0:
		return 1.0
	if m < 3.0:
		return 3.0 - m
	return 0.0


## Mean temperature in degrees for a month, with a swing over the day.
static func base_temperature(month: int) -> float:
	var year_pos: float = float(posmod(month, 12)) / 12.0
	return 14.0 - 14.0 * cos((year_pos - 0.04) * TAU)


static func _hash(a: int, b: int) -> int:
	var h: int = (a * 73856093) ^ (b * 19349663) ^ 0x5bd1e995
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff


func step_day(world: SimWorld) -> void:
	if not enabled:
		_settle(0.05)
		return
	var tick: int = world.tick_count
	# The month of the date on screen, so the season can never say something else than the calendar.
	var month: int = world.month_count
	var new_season: int = season_for_month(month)
	if new_season != season:
		season = new_season
		season_changed.emit(season)
	var period: int = tick / PERIOD_DAYS
	temperature = climate_temperature(month) + 3.0 * sin(float(tick) * 0.9)
	if period != _period:
		_period = period
		var next: int = _roll(period)
		wind = 0.1 + float(_hash(seed_value + 7, period) % 40) / 100.0
		if climate == "cold" and temperature < 0.0:
			wind = maxf(wind, 0.5)
		if next != state:
			state = next
			weather_changed.emit(state)
	match state:
		State.RAIN:
			wetness = minf(1.0, wetness + 0.25)
		State.STORM:
			wetness = minf(1.0, wetness + 0.4)
			wind = maxf(wind, 0.7)
		State.SNOW:
			snow_cover = minf(1.0, snow_cover + 0.18)
			wetness = minf(1.0, wetness + 0.05)
		_:
			_settle(0.12)
	if state != State.SNOW and temperature > 1.0:
		snow_cover = maxf(0.0, snow_cover - 0.04 - maxf(0.0, temperature - 4.0) * 0.01)
	if state == State.STORM and world.wide.disasters.enabled:
		world.wide.disasters.lightning_check(world, _hash(seed_value + 11, tick))


## Off: always clear, and what lies on the ground dries up.
func set_enabled(on: bool) -> void:
	enabled = on
	if not on and state != State.CLEAR:
		state = State.CLEAR
		weather_changed.emit(state)
	_period = -1


func _settle(rate: float) -> void:
	wetness = maxf(0.0, wetness - rate)
	if temperature > 1.0:
		snow_cover = maxf(0.0, snow_cover - rate * 0.3)


func _roll(period: int) -> int:
	var r: int = _hash(seed_value, period) % 100
	var row: Array = _climate_weather.get(season, CHANCES[season]) as Array
	var cold: bool = temperature < 1.5
	var acc: int = 0
	for i: int in range(row.size()):
		acc += int(row[i])
		if r < acc:
			if cold and (i == State.RAIN or i == State.STORM):
				return State.SNOW
			return i
	return State.CLEAR


## 0 (clear) to 1 (very thick) fog amount for the sky and distance haze.
func fog_amount() -> float:
	match state:
		State.FOG:
			return 1.0
		State.RAIN, State.SNOW:
			return 0.22
		State.STORM:
			return 0.32
		State.CLOUDY:
			return 0.03
		_:
			return 0.0


## Amount of falling rain or snow for the particles, 0 to 1.
func precipitation() -> float:
	match state:
		State.RAIN:
			return 0.55
		State.STORM:
			return 1.0
		State.SNOW:
			return 0.6
		_:
			return 0.0


## How much slower cars drive: 1 normal.
func traffic_factor() -> float:
	var f: float = 1.0
	if wetness > 0.5:
		f -= 0.08
	if state == State.STORM:
		f -= 0.1
	if snow_cover > 0.3:
		f -= 0.15 * snow_cover
	if state == State.FOG:
		f -= 0.05
	return f


## Sunlight for solar plants. Around 0.97 over a year, so a plant's number on its card stays honest.
func solar_factor() -> float:
	if not enabled:
		return 1.0
	match state:
		State.CLEAR:
			return 1.1
		State.CLOUDY, State.FOG:
			return 0.9
		_:
			return WORST_FOR_POWER


## Wind for turbines, 0.8 in calm air to 1.3 in a storm, about 1 over a year.
func wind_factor() -> float:
	return clampf(0.7 + wind, WORST_FOR_POWER, 1.3) if enabled else 1.0


func state_name() -> String:
	return STATE_NAMES[state]


func season_name() -> String:
	return SEASON_NAMES[season]


func to_dict() -> Dictionary:
	return {"enabled": enabled, "state": state, "season": season, "wetness": wetness, "snow": snow_cover, "temp": temperature, "wind": wind, "period": _period, "climate": climate, "pack_id": pack_id}


func from_dict(d: Dictionary) -> void:
	enabled = bool(d.get("enabled", true))
	state = int(d.get("state", State.CLEAR))
	season = int(d.get("season", Season.SPRING))
	wetness = float(d.get("wetness", 0.0))
	snow_cover = float(d.get("snow", 0.0))
	temperature = float(d.get("temp", 15.0))
	wind = float(d.get("wind", 0.1))
	_period = int(d.get("period", -1))
	pack_id = str(d.get("pack_id", ""))
	set_climate(str(d.get("climate", "temperate")))
