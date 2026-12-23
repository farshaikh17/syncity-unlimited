class_name PersonDay
extends RefCounted
## One day for a person seen on a pavement: home, then work or school, then the shops, then home.
## Nothing is stored. The home is the nearest occupied house, and the places come from the trips the traffic step already simulates from that house's street.

const SEARCH: int = 6
const FIRST: Array[String] = ["Aarav", "Meera", "Liam", "Sofia", "Noah", "Priya", "Emma", "Rohan", "Lucas", "Ananya", "Mia", "Karan", "Hugo", "Isha", "Oliver", "Zara", "Arjun", "Chloe", "Ethan", "Nina", "Vikram", "Lena", "Mateo", "Tara"]
const LAST: Array[String] = ["Sharma", "Rossi", "Miller", "Kapoor", "Novak", "Singh", "Garcia", "Bennett", "Iyer", "Fischer", "Patel", "Dubois", "Reyes", "Khan", "Larsen", "Mehta", "Walker", "Costa", "Nair", "Hughes"]


## The day of whoever walks near `tile`. {"ok": false, "why": ...} when no occupied home is close.
## Each stop is {"place": "Home"/"Work"/"School"/"Shops", "name": what stands there, "tile": Vector2i, "from": hour, "to": hour}.
static func plan(world: SimWorld, tile: Vector2i, seed_v: int) -> Dictionary:
	var home: Dictionary = _nearest_home(world, tile)
	if home.is_empty():
		return {"ok": false, "why": "Nobody lives close enough to this spot to say where they go."}
	var rg: RoadGraph = world.road_graph
	var home_rt: Vector2i = world.traffic.building_road_tile(home, world)
	var origin: Vector2i = home["origin"] as Vector2i
	var home_edge: int = rg.get_edge_for_tile(home_rt) if home_rt.x >= 0 else -1
	var work: Dictionary = {}
	var school: Dictionary = {}
	var shop: Dictionary = {}
	for entry: Dictionary in world.traffic.trip_paths:
		if bool(entry.get("truck", false)):
			continue
		var tiles: Array[Vector2i] = entry["tiles"] as Array[Vector2i]
		if tiles.size() < 2 or home_rt.x < 0:
			continue
		var start: Vector2i = tiles[0]
		if start != home_rt and (home_edge < 0 or rg.get_edge_for_tile(start) != home_edge):
			continue
		var end: Vector2i = tiles[tiles.size() - 1]
		var kind: String = _kind_of(world, end)
		var stop: Dictionary = {"tile": end, "len": tiles.size(), "way": tiles}
		if kind == "school":
			if school.is_empty() or tiles.size() < int(school["len"]):
				school = stop
		elif kind == "shops" or kind == "work":
			# The longest trip is the commute; the shortest other one is the nearby shop.
			if work.is_empty() or tiles.size() > int(work["len"]):
				if not work.is_empty() and (shop.is_empty() or int(work["len"]) < int(shop["len"])):
					shop = work
				work = stop
			elif shop.is_empty() or tiles.size() < int(shop["len"]):
				shop = stop
	var student: bool = not school.is_empty() and (work.is_empty() or absi(seed_v) % 4 == 0)
	var stops: Array[Dictionary] = []
	var home_tile: Vector2i = origin
	stops.append({"place": "Home", "tile": home_tile, "from": 0.0, "to": 8.0})
	if student:
		stops.append({"place": "School", "tile": school["tile"], "way": school["way"], "from": 8.0, "to": 15.0})
	elif not work.is_empty():
		stops.append({"place": "Work", "tile": work["tile"], "way": work["way"], "from": 8.0, "to": 17.0})
	if not shop.is_empty() and not student:
		stops.append({"place": "Shops", "tile": shop["tile"], "way": shop["way"], "from": 17.0, "to": 19.0})
	elif student and not shop.is_empty():
		stops.append({"place": "Shops", "tile": shop["tile"], "way": shop["way"], "from": 15.0, "to": 17.0})
	stops.append({"place": "Home", "tile": home_tile, "from": 19.0 if stops.size() > 1 else 8.0, "to": 24.0})
	for s: Dictionary in stops:
		s["name"] = str(home.get("name", "")) if str(s["place"]) == "Home" else _name_near(world, s["tile"] as Vector2i, str(s["place"]))
	var note: String = ""
	if stops.size() == 2:
		note = "No trips from this street have been simulated yet, so this person stays at home."
	var seed_name: int = absi(hash(origin)) + absi(seed_v)
	var travel: String = ""
	if not student and not work.is_empty():
		travel = TrafficReason.explain(world, work["way"] as Array[Vector2i], seed_v)
	return {"ok": true, "travel": travel, "name": "%s %s" % [FIRST[seed_name % FIRST.size()], LAST[(seed_name / 7) % LAST.size()]], "home": origin, "stops": stops, "note": note}


## The stop a person is at (or on the way to) at this hour (0 to 24).
static func stop_at(day: Dictionary, hour: float) -> int:
	var stops: Array = day.get("stops", []) as Array
	var h: float = fposmod(hour, 24.0)
	for i: int in range(stops.size()):
		var s: Dictionary = stops[i] as Dictionary
		if h >= float(s["from"]) and h < float(s["to"]):
			return i
	return maxi(0, stops.size() - 1)


static func clock_text(hour: float) -> String:
	var h: float = fposmod(hour, 24.0)
	return "%02d:%02d" % [int(h), int((h - floorf(h)) * 60.0)]


## Text for the panel. `going` says the person is still on the way there.
static func describe(day: Dictionary, hour: float, going: bool = false) -> String:
	if not bool(day.get("ok", false)):
		return str(day.get("why", ""))
	var lines: Array[String] = []
	var now: int = stop_at(day, hour)
	var stops: Array = day["stops"] as Array
	for i: int in range(stops.size()):
		var s: Dictionary = stops[i] as Dictionary
		var line: String = "%s %02d:00  %s" % [">" if i == now else " ", int(float(s["from"])), str(s["place"])]
		if not str(s.get("name", "")).is_empty():
			line += ": " + str(s["name"])
		lines.append(line)
	var place: String = str((stops[now] as Dictionary)["place"])
	if going:
		place = "On the way home" if place == "Home" else "On the way to " + place.to_lower()
	var out: String = "Now %s: %s\n%s" % [clock_text(hour), place, "\n".join(lines)]
	if str(day.get("travel", "")) != "":
		out += "\n" + str(day["travel"])
	if str(day.get("note", "")) != "":
		out += "\n" + str(day["note"])
	return out


static func _nearest_home(world: SimWorld, tile: Vector2i) -> Dictionary:
	var best: Dictionary = {}
	var best_d: int = 1 << 30
	for dy: int in range(-SEARCH, SEARCH + 1):
		for dx: int in range(-SEARCH, SEARCH + 1):
			var b: Dictionary = world.get_building_at(tile.x + dx, tile.y + dy)
			if b.is_empty() or bool(b.get("abandoned", false)) or int(b.get("zone_cat", -1)) != Zones.Category.RESIDENTIAL or int(b.get("residents", 0)) <= 0:
				continue
			var d: int = maxi(absi(dx), absi(dy))
			if d < best_d:
				best_d = d
				best = b
	return best


## What a trip ends at: a school, a shop or office, a factory, or a home.
static func _kind_of(world: SimWorld, end: Vector2i) -> String:
	for r: int in range(0, 4):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var x: int = end.x + dx
				var y: int = end.y + dy
				if x < 0 or y < 0 or x >= world.width or y >= world.height:
					continue
				var sid: int = world.services.tile_to_service[y * world.width + x]
				if sid >= 0 and world.services.service_buildings.has(sid):
					var s: Dictionary = world.services.service_buildings[sid] as Dictionary
					if str(world.services.get_def(str(s["def_id"])).get("category", "")) == "education":
						return "school"
				var b: Dictionary = world.get_building_at(x, y)
				if not b.is_empty():
					var cat: int = int(b["zone_cat"])
					if cat == Zones.Category.COMMERCIAL:
						return "shops"
					if cat != Zones.Category.RESIDENTIAL:
						return "work"
	return "other"


## The name of the building a trip ends at, or "" when nothing stands close to it.
static func _name_near(world: SimWorld, end: Vector2i, place: String) -> String:
	for r: int in range(0, 4):
		for y: int in range(maxi(0, end.y - r), mini(world.height, end.y + r + 1)):
			for x: int in range(maxi(0, end.x - r), mini(world.width, end.x + r + 1)):
				if place == "School":
					var sid: int = world.services.tile_to_service[y * world.width + x]
					if sid >= 0 and world.services.service_buildings.has(sid):
						var def: Dictionary = world.services.get_def(str((world.services.service_buildings[sid] as Dictionary)["def_id"]))
						if str(def.get("category", "")) == "education":
							return str(def.get("name", ""))
					continue
				var b: Dictionary = world.get_building_at(x, y)
				if b.is_empty():
					continue
				var cat: int = int(b["zone_cat"])
				if cat == Zones.Category.COMMERCIAL or (place == "Work" and cat == Zones.Category.INDUSTRIAL):
					return str(b.get("name", ""))
	return ""
