class_name StationCrowd
extends RefCounted
## How crowded a station is and what to do about it.
## The transit panel and the transport adviser use it through TransitSystem.stop_crowd.

const DEFAULT_PLATFORM_CAPACITY: int = 250
const MAX_PEOPLE_WAITING: int = 10000000
const MAX_TRAINS_PER_HOUR: float = 600.0
const MIN_EFFECTIVE_TPH: float = 0.05
const MINUTES_PER_HOUR: float = 60.0
const MAX_HEADWAY_MINUTES: float = 1200.0
const MAX_WAIT_MINUTES: float = 120.0
const MAX_LOAD_FACTOR: float = 99.99
const COMFORT_WAIT_MINUTES: float = 12.0
const GIVE_UP_FULL_WAIT_MINUTES: float = 60.0
const CROWD_TOLERANCE: float = 0.75
const WAIT_STRESS_WEIGHT: float = 0.70
const CROWD_STRESS_WEIGHT: float = 0.25
const MAX_ACTIVE_GIVE_UP_RATE: float = 0.90
const HIGH_HEADWAY_MINUTES: float = 20.0
const BUSY_WAIT_MINUTES: float = 20.0
const SEVERE_FULLNESS: float = 0.90
const BACKLOG_WAVES_THRESHOLD: float = 1.25


static func evaluate(
	people_waiting: int,
	trains_per_hour: float,
	seats_per_train: int,
	platform_capacity: int = DEFAULT_PLATFORM_CAPACITY
) -> Dictionary:
	var waiting: int = clampi(people_waiting, 0, MAX_PEOPLE_WAITING)
	var tph: float = clampf(trains_per_hour, 0.0, MAX_TRAINS_PER_HOUR)
	var seats: int = clampi(seats_per_train, 0, MAX_PEOPLE_WAITING)
	var cap: int = clampi(platform_capacity, 1, MAX_PEOPLE_WAITING)

	var platform_fullness: float = clampf(float(waiting) / float(cap), 0.0, 1.0)

	if waiting == 0:
		var empty_hourly_cap: int = 0
		if tph > 0.0 and seats > 0:
			empty_hourly_cap = clampi(int(round(tph * float(seats))), 0, MAX_PEOPLE_WAITING)
		return {
			"people_waiting": 0,
			"boarded_count": 0,
			"give_up_count": 0,
			"hourly_capacity": empty_hourly_cap,
			"load_factor": 0.0,
			"wait_minutes": 0.0,
			"platform_fullness": 0.0,
			"status": "clear",
			"advice": "Platform is clear and service is keeping up easily.",
		}

	if tph <= 0.0 or seats <= 0:
		return {
			"people_waiting": waiting,
			"boarded_count": 0,
			"give_up_count": waiting,
			"hourly_capacity": 0,
			"load_factor": MAX_LOAD_FACTOR,
			"wait_minutes": MAX_WAIT_MINUTES,
			"platform_fullness": snappedf(platform_fullness, 0.0001),
			"status": "no_service",
			"advice": "No trains are serving this station; restore power or check station access.",
		}

	var safe_tph: float = maxf(MIN_EFFECTIVE_TPH, tph)
	var headway_min: float = minf(MAX_HEADWAY_MINUTES, MINUTES_PER_HOUR / safe_tph)
	var waves: float = float(waiting) / float(seats)
	var effective_waves: float = maxf(1.0, waves)
	var wait_minutes: float = clampf(0.5 * headway_min * effective_waves, 0.0, MAX_WAIT_MINUTES)

	var hourly_cap_raw: float = tph * float(seats)
	var hourly_cap: int = clampi(int(round(hourly_cap_raw)), 1, MAX_PEOPLE_WAITING)
	var load_factor: float = minf(MAX_LOAD_FACTOR, float(waiting) / maxf(1.0, hourly_cap_raw))

	var wait_denom: float = maxf(1.0, GIVE_UP_FULL_WAIT_MINUTES - COMFORT_WAIT_MINUTES)
	var wait_stress: float = clampf((wait_minutes - COMFORT_WAIT_MINUTES) / wait_denom, 0.0, 1.0)
	var crowd_denom: float = maxf(0.01, 1.0 - CROWD_TOLERANCE)
	var crowd_stress: float = clampf((platform_fullness - CROWD_TOLERANCE) / crowd_denom, 0.0, 1.0)

	var give_up_rate: float = clampf(
		wait_stress * WAIT_STRESS_WEIGHT + crowd_stress * CROWD_STRESS_WEIGHT,
		0.0,
		MAX_ACTIVE_GIVE_UP_RATE
	)
	var give_up_count: int = clampi(int(round(float(waiting) * give_up_rate)), 0, waiting)
	var boarded_count: int = waiting - give_up_count

	var classification: Dictionary = _classify(wait_minutes, platform_fullness, headway_min, waves)

	return {
		"people_waiting": waiting,
		"boarded_count": boarded_count,
		"give_up_count": give_up_count,
		"hourly_capacity": hourly_cap,
		"load_factor": snappedf(load_factor, 0.0001),
		"wait_minutes": snappedf(wait_minutes, 0.01),
		"platform_fullness": snappedf(platform_fullness, 0.0001),
		"status": str(classification["status"]),
		"advice": str(classification["advice"]),
	}


static func estimate_needed_trains_per_hour(
	people_waiting: int,
	seats_per_train: int,
	target_wait_min: float = COMFORT_WAIT_MINUTES
) -> float:
	var waiting: int = clampi(people_waiting, 0, MAX_PEOPLE_WAITING)
	var seats: int = clampi(seats_per_train, 0, MAX_PEOPLE_WAITING)
	var target: float = clampf(target_wait_min, 1.0, MAX_WAIT_MINUTES)
	if waiting == 0 or seats == 0:
		return 0.0
	var effective_waves: float = maxf(1.0, float(waiting) / float(seats))
	var needed: float = (0.5 * MINUTES_PER_HOUR * effective_waves) / target
	return snappedf(clampf(needed, MIN_EFFECTIVE_TPH, MAX_TRAINS_PER_HOUR), 0.01)


static func _classify(
	wait_minutes: float,
	platform_fullness: float,
	headway_min: float,
	waves: float
) -> Dictionary:
	if platform_fullness >= SEVERE_FULLNESS and wait_minutes >= BUSY_WAIT_MINUTES:
		return {
			"status": "overcrowded",
			"advice": "This station is severely overcrowded; build a nearby relief station or upgrade it.",
		}
	if headway_min >= HIGH_HEADWAY_MINUTES and waves <= 1.0:
		return {
			"status": "busy",
			"advice": "Trains arrive too infrequently; upgrade the station to boost service frequency.",
		}
	if waves > BACKLOG_WAVES_THRESHOLD or wait_minutes >= BUSY_WAIT_MINUTES:
		return {
			"status": "crowded",
			"advice": "Crowds exceed train seats; upgrade the station or add a second stop nearby.",
		}
	if platform_fullness >= CROWD_TOLERANCE:
		return {
			"status": "crowded",
			"advice": "The platform is getting tight; consider upgrading the station before crowds spill over.",
		}
	if wait_minutes >= COMFORT_WAIT_MINUTES:
		return {
			"status": "busy",
			"advice": "Waits are creeping up; keep an eye on ridership as the neighbourhood grows.",
		}
	return {
		"status": "smooth",
		"advice": "Service is running smoothly with comfortable wait times.",
	}
