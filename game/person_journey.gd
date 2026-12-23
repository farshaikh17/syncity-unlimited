class_name PersonJourney
extends RefCounted
## A person's day played as one short film: a pause at each place and the way between them, along the road tiles of the simulated trips.
## Nothing is stored and nothing runs in the simulation; the game clock is not used, so it also plays while paused or when the sun stands still.

const STAY_SECONDS: float = 3.0
const TILES_PER_SECOND: float = 9.0
const GO_MIN_SECONDS: float = 3.0
const GO_MAX_SECONDS: float = 9.0
## How long a trip takes on the clock that is shown.
const GO_HOURS: float = 0.5


## The steps of a day from PersonDay.plan: {"go": bool, "stop": index stayed at or walked to, "tiles", "seconds", "from": hour, "to": hour}.
static func steps(day: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var stops: Array = day.get("stops", []) as Array
	for i: int in range(stops.size()):
		var s: Dictionary = stops[i] as Dictionary
		var arrived: float = float(s["from"]) + (GO_HOURS if i > 0 else float(s["to"]) - GO_HOURS)
		var here: Array[Vector2i] = [s["tile"] as Vector2i]
		out.append({"go": false, "stop": i, "tiles": here, "seconds": STAY_SECONDS, "from": arrived, "to": float(s["to"])})
		if i + 1 >= stops.size():
			break
		var tiles: Array[Vector2i] = _way(s, stops[i + 1] as Dictionary)
		var seconds: float = clampf(float(tiles.size()) / TILES_PER_SECOND, GO_MIN_SECONDS, GO_MAX_SECONDS)
		out.append({"go": true, "stop": i + 1, "tiles": tiles, "seconds": seconds, "from": float(s["to"]), "to": float(s["to"]) + GO_HOURS})
	return out


## Where the person is `t` seconds into the film: {"at": tile position, "stop", "go", "hour", "done"}.
static func sample(all: Array[Dictionary], t: float) -> Dictionary:
	var left: float = maxf(0.0, t)
	for i: int in range(all.size()):
		var step: Dictionary = all[i]
		var seconds: float = float(step["seconds"])
		var last: bool = i == all.size() - 1
		if left < seconds or last:
			var k: float = clampf(left / seconds, 0.0, 1.0)
			var tiles: Array[Vector2i] = step["tiles"] as Array[Vector2i]
			var along: float = k * float(tiles.size() - 1)
			var a: int = mini(int(along), tiles.size() - 1)
			var b: int = mini(a + 1, tiles.size() - 1)
			return {"at": Vector2(tiles[a]).lerp(Vector2(tiles[b]), along - float(a)), "stop": int(step["stop"]), "go": bool(step["go"]),
				"hour": lerpf(float(step["from"]), float(step["to"]), k), "done": last and left >= seconds}
		left -= seconds
	return {}


## Home, down the street of the trips, and back the same way: between two places that are not home the way goes past the house's street.
static func _way(a: Dictionary, b: Dictionary) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = [a["tile"] as Vector2i]
	var back: Array[Vector2i] = []
	back.assign(a.get("way", []) as Array)
	back.reverse()
	tiles.append_array(back)
	var there: Array[Vector2i] = []
	there.assign(b.get("way", []) as Array)
	tiles.append_array(there)
	tiles.append(b["tile"] as Vector2i)
	return tiles
