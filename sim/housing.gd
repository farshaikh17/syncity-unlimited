class_name HousingSystem
extends RefCounted
## Home prices, living space and homelessness (V3-211, V3-219). Rent follows land value and how short the city is of homes;
## people who can't pay it, or have no work, lose their home over some months. Numbers in tuning "housing".

const PLACES: int = 5

var homeless: int = 0
## Homes found for people who would have none: improved slums, council homes and homes next door, then shelter beds.
var rehoused: int = 0
var sheltered: int = 0
## Places rented in a neighbouring city, and how many of them are in use.
var next_door: int = 0
var next_door_used: int = 0
## Of those, how many lost their home over the rent and how many for want of work.
var by_rent: int = 0
var by_work: int = 0
## Averages over everyone who has a home, from the last month: rent for one person a month, square metres for one person.
var rent: float = 0.0
var space: float = 0.0
var crowded: int = 0
var housed: int = 0
## The homes that lost the most people: [{"tile", "people"}], worst first.
var places: Array[Dictionary] = []


static func part(world: SimWorld, key: String, fallback: Variant) -> Variant:
	return (world.tuning.get("housing", {}) as Dictionary).get(key, fallback)


## Everything about prices that is the same for every home, looked up once.
class Prices:
	var base: float
	var market: float
	var short: float
	var help: float
	var limit: float
	var steep: float
	var most: float
	var dear: float
	var by_tier: Array
	var by_density: Array
	var income: Array[float] = [0.0, 0.0, 0.0]

	func _init(world: SimWorld) -> void:
		var cfg: Dictionary = world.tuning.get("housing", {}) as Dictionary
		var bar: float = world.demand_model.bar_r
		base = float(cfg.get("rent_base", 30.0))
		market = 1.0 + float(cfg.get("market_weight", 0.4)) * clampf(bar, -0.5, 1.0)
		short = 1.0 + 0.25 * maxf(0.0, bar)
		help = 1.0 - float(world.policies.points("rent_help"))
		limit = float(cfg.get("affordable", 0.36))
		steep = float(cfg.get("steepness", 1.5))
		most = float(cfg.get("most_priced_out", 0.35))
		dear = float(cfg.get("dear_space", 0.6))
		by_tier = cfg.get("space", [22.0, 34.0, 60.0]) as Array
		by_density = cfg.get("density_space", [1.2, 1.0, 0.75]) as Array
		var pay: Array = cfg.get("income", [100.0, 200.0, 400.0]) as Array
		for i: int in range(3):
			income[i] = float(pay[i]) * world.policies.factor("pay") * (1.09 - world.demand_model.get_tax_rate(Zones.Category.RESIDENTIAL, i + 1) / 100.0)

	func rent(tier: int, value: float) -> float:
		return base * (0.4 + value / 100.0) * market * (help if tier < 3 else 1.0)

	func space(tier: int, density: int, value: float) -> float:
		return float(by_tier[tier - 1]) * float(by_density[density - 1]) / (1.0 + dear * maxf(0.0, value - 60.0) / 100.0) / short

	func priced_out(tier: int, value: float) -> float:
		return clampf((rent(tier, value) / income[tier - 1] - limit) * steep, 0.0, most)


static func _value(world: SimWorld, b: Dictionary) -> float:
	var o: Vector2i = b["origin"] as Vector2i
	return world.land_value_layer.get_value(o.x, o.y)


## True when council homes stand near this tile, so sea-view homes do not push poorer households out.
static func council_near(world: SimWorld, tile: Vector2i, radius: int = 8) -> bool:
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s.get("def_id", "")) != "council_homes" or s.has("broken") or s.has("unfinished"):
			continue
		var o: Vector2i = s["origin"] as Vector2i
		if o.distance_squared_to(tile) <= radius * radius:
			return true
	return false


## Rent for one person a month in this home.
static func rent_of(world: SimWorld, b: Dictionary) -> float:
	return Prices.new(world).rent(clampi(int(b.get("tier", 1)), 1, 3), _value(world, b))


## Square metres for one person in this home.
static func space_of(world: SimWorld, b: Dictionary) -> float:
	return Prices.new(world).space(clampi(int(b.get("tier", 1)), 1, 3), clampi(int(b.get("density", 1)), 1, 3), _value(world, b))


## Share of the people who sleep rough, of all who live in the city or would.
func share() -> float:
	return float(homeless) / float(maxi(1, homeless + housed))


## How much less the shops and factories make, because people who sleep rough work less.
func work_factor(in_slums: int = 0) -> float:
	# A home of any kind near the work lets people turn up half as well as before.
	return 1.0 - minf(float(0.15), share() * (1.0 - 0.5 * float(in_slums) / float(maxi(1, homeless))))


func step(world: SimWorld) -> void:
	homeless = 0
	by_rent = 0
	by_work = 0
	crowded = 0
	housed = 0
	places.clear()
	var on: bool = world.options.homelessness and world.demand_model.pop_total >= int(part(world, "from_population", 300))
	var pace: float = float(part(world, "monthly_change", 0.2))
	var idle: float = float(part(world, "jobless_share", 0.2))
	var most: float = float(part(world, "most_homeless", 0.5))
	var tight: float = float(part(world, "crowded_under", 13.0))
	var prices: Prices = Prices.new(world)
	var training: float = world.policies.factor("jobless_homes")
	var values: PackedFloat32Array = world.land_value_layer.raw_floats()
	var width: int = world.width
	var rent_sum: float = 0.0
	var space_sum: float = 0.0
	var rent_out: float = 0.0
	var work_out: float = 0.0
	var total: float = 0.0
	for b: Dictionary in world.buildings.values():
		if int(b.get("zone_cat", Zones.Category.NONE)) != Zones.Category.RESIDENTIAL:
			continue
		var empty: bool = bool(b.get("abandoned", false))
		var people: int = 0 if empty else int(b.get("residents", 0))
		var priced: float = 0.0
		var workless: float = 0.0
		if people > 0:
			var o: Vector2i = b["origin"] as Vector2i
			var value: float = values[o.y * width + o.x]
			var tier: int = clampi(int(b.get("tier", 1)), 1, 3)
			var r: float = prices.rent(tier, value)
			var s: float = prices.space(tier, clampi(int(b.get("density", 1)), 1, 3), value)
			rent_sum += r * people
			space_sum += s * people
			housed += people
			if s < tight:
				crowded += people
			if on:
				priced = prices.priced_out(tier, value)
				workless = float(b.get("unemployed_ratio", 0.0)) * idle * training
		# "lost" is who the home no longer holds; "homeless" is who of them nobody has found a place for.
		var had: float = float(b.get("lost", b.get("homeless", 0.0)))
		var want: float = float(people) * minf(most, priced + workless)
		# An empty house keeps its people on the street until others have found them something.
		var now: float = lerpf(had, want, pace) if on else 0.0
		if now < 0.05:
			b.erase("lost")
			b.erase("homeless")
			continue
		b["lost"] = now
		total += now
		if priced + workless > 0.0:
			rent_out += now * priced / (priced + workless)
			work_out += now * workless / (priced + workless)
		_note_place(b["origin"] as Vector2i, roundi(now))
	var street: int = _place(world, roundi(total))
	var left: float = float(street) / maxf(1.0, total)
	for b: Dictionary in world.buildings.values():
		if b.has("lost"):
			b["homeless"] = float(b["lost"]) * left
	homeless = street
	by_rent = roundi(rent_out * left)
	by_work = roundi(work_out * left)
	rent = rent_sum / maxf(1.0, float(housed))
	space = space_sum / maxf(1.0, float(housed))


## Gives the people who lost their homes the places the city has for them, and returns how many are still without.
func _place(world: SimWorld, lost: int) -> int:
	var left: int = lost
	var own: int = mini(left, world.slums.improved_places() + roundi(world.services.sum_bonus("homes")))
	left -= own
	next_door_used = 0 if world.neighbours.connected.is_empty() else mini(left, next_door)
	left -= next_door_used
	rehoused = own + next_door_used
	sheltered = mini(left, roundi(world.services.sum_bonus("shelter")))
	return left - sheltered


## What the homes rented next door cost this month. Empty places cost nothing.
func next_door_bill(world: SimWorld) -> int:
	return next_door_used * int(part(world, "next_door_cost", 6))


static func improve_price(world: SimWorld) -> int:
	return world.slums.servable(world).size() * int(part(world, "improve_cost", 150))


static func clear_price(world: SimWorld) -> int:
	return world.slums.homes.size() * int(part(world, "clear_cost", 30))


## The player's answers to slums (V3-213). Returns why it can't be done, or "".
static func act(world: SimWorld, what: String, places: int = 0) -> String:
	match what:
		"improve":
			if world.slums.servable(world).is_empty():
				return "No slum home is in reach of a clinic. Build one close by first."
			var price: int = improve_price(world)
			if world.funds < price:
				return "Not enough money"
			world.funds -= price
			world.slums.improve(world)
		"clear":
			if world.slums.homes.is_empty():
				return "There are no slums to clear"
			var cost: int = clear_price(world)
			if world.funds < cost:
				return "Not enough money"
			world.funds -= cost
			world.slums.clear()
		"next_door":
			if places > 0 and world.neighbours.connected.is_empty():
				return "Build a road to a neighbouring city first"
			world.housing.next_door = clampi(places, 0, int(part(world, "next_door_most", 4000)))
		_:
			return "Unknown action"
	return ""


## Keeps the few homes that lost the most people.
func _note_place(tile: Vector2i, people: int) -> void:
	if people <= 0 or (places.size() >= PLACES and people <= int(places[-1]["people"])):
		return
	var i: int = 0
	while i < places.size() and int(places[i]["people"]) >= people:
		i += 1
	places.insert(i, {"tile": tile, "people": people})
	if places.size() > PLACES:
		places.pop_back()


## Everyone gets a home again (the cheat menu, and the switch turned off).
func clear(world: SimWorld) -> void:
	for b: Dictionary in world.buildings.values():
		b.erase("homeless")
		b.erase("lost")
	rehoused = 0
	sheltered = 0
	next_door_used = 0
	homeless = 0
	by_rent = 0
	by_work = 0
	places.clear()
