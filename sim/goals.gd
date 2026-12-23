class_name CityGoals
extends RefCounted
## Goals that never run out (V3-217): three are open at a time, each pays a prize, and a reached one comes back later asking
## more. Reaching them is never needed to go on playing.

const OPEN: int = 3
const HOLD: int = 12
## Kinds in the order they come up. "hold" goals must stay true for a year.
const KINDS: Array[String] = ["people", "popular", "housed", "jobs", "clean", "schooled", "visitors"]

var queue: Array = KINDS.duplicate()
var level: Dictionary = {} # kind -> times reached
var target: Dictionary = {} # kind -> number asked for now
var held: Dictionary = {} # kind -> months in a row
var reached: int = 0
## Title of the goal reached last month and its prize, for the notice.
var last_title: String = ""
var last_prize: int = 0


static func _nice(v: float) -> int:
	var step: float = pow(10.0, floorf(log(maxf(10.0, v)) / log(10.0)) - 1.0)
	return roundi(ceilf(v / step) * step)


## 230000 -> "230,000".
static func _commas(n: int) -> String:
	var text: String = str(n)
	for i: int in range(text.length() - 3, 0, -3):
		text = text.insert(i, ",")
	return text


## The number this goal is about, as the city stands.
static func now_of(world: SimWorld, kind: String) -> float:
	match kind:
		"people":
			return world.demand_model.pop_total
		"popular":
			return world.civics.rating
		"housed":
			return world.housing.homeless
		"jobs":
			return world.demand_model.jobs_c + world.demand_model.jobs_i
		"clean":
			return world.civics.avg_air
		"schooled":
			return world.civics.education
		"visitors":
			return float(world.specialisations.amounts.get("tourism", 0.0))
	return 0.0


## A new target, always some way beyond where the city is when the goal opens.
func _aim(world: SimWorld, kind: String) -> int:
	var n: int = int(level.get(kind, 0))
	var now: float = now_of(world, kind)
	match kind:
		"people":
			return _nice(maxf(500.0, now * 1.25))
		"jobs":
			return _nice(maxf(200.0, now * 1.25))
		"visitors":
			return _nice(maxf(150.0, now * 1.3))
		"popular":
			return mini(85, 55 + n * 5)
		"schooled":
			return mini(85, 45 + n * 8)
		"clean":
			return maxi(2, 12 - n * 2)
		"housed":
			return maxi(0, roundi(world.demand_model.pop_total * maxf(0.0, 0.01 - 0.003 * n)))
	return 0


func title(kind: String) -> String:
	var t: String = _commas(int(target.get(kind, 0)))
	match kind:
		"people":
			return "Grow to %s people" % t
		"jobs":
			return "Have %s shop, office and factory jobs" % t
		"visitors":
			return "Draw %s visitors a month" % t
		"popular":
			return "Stay at %s or more popularity for a year" % t
		"schooled":
			return "Keep education at %s or more for a year" % t
		"clean":
			return "Keep air pollution at %s or less for a year" % t
		"housed":
			return "Keep people without a home at %s or fewer for a year" % t
	return kind


static func is_hold(kind: String) -> bool:
	return kind != "people" and kind != "jobs" and kind != "visitors"


func met(world: SimWorld, kind: String) -> bool:
	var v: float = now_of(world, kind)
	var t: float = float(target[kind])
	return v <= t if kind == "clean" or kind == "housed" else v >= t


## Grows with the city and with each time, so a prize is always worth having.
func prize(world: SimWorld, kind: String) -> int:
	return _nice(float(maxi(1000, world.demand_model.pop_total)) * 2.0 * float(int(level.get(kind, 0)) + 1))


func open_goals(world: SimWorld) -> Array[String]:
	var out: Array[String] = []
	for i: int in range(mini(OPEN, queue.size())):
		var kind: String = str(queue[i])
		if not target.has(kind):
			target[kind] = _aim(world, kind)
		out.append(kind)
	return out


func step_month(world: SimWorld) -> void:
	last_title = ""
	last_prize = 0
	if world.demand_model.pop_total < 100:
		return # nothing to aim at yet
	for kind: String in open_goals(world):
		if not met(world, kind):
			held.erase(kind)
			continue
		held[kind] = int(held.get(kind, 0)) + 1
		if is_hold(kind) and int(held[kind]) < HOLD:
			continue
		last_title = title(kind)
		last_prize = prize(world, kind)
		world.funds += last_prize
		reached += 1
		level[kind] = int(level.get(kind, 0)) + 1
		target.erase(kind)
		held.erase(kind)
		queue.erase(kind)
		queue.append(kind)
		return # one at a time, so each gets its moment
