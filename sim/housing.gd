class_name HousingSystem
extends RefCounted
## Home prices, living space and homelessness (V3-211, V3-219). Rent follows land value and how short the city is of homes;
## people who can't pay it, or have no work, lose their home over some months. Numbers in tuning "housing".

const PLACES: int = 5

var homeless: int = 0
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


## Rent for one person a month in this home.
static func rent_of(world: SimWorld, b: Dictionary) -> float:
	var o: Vector2i = b["origin"] as Vector2i
	var lv: float = world.land_value_layer.get_value(o.x, o.y)
	var market: float = 1.0 + float(part(world, "market_weight", 0.4)) * clampf(world.demand_model.bar_r, -0.5, 1.0)
	var help: float = 1.0 - (float(world.policies.points("rent_help")) if int(b.get("tier", 1)) < 3 else 0.0)
	return float(part(world, "rent_base", 30.0)) * (0.4 + lv / 100.0) * market * help


## Square metres for one person in this home.
static func space_of(world: SimWorld, b: Dictionary) -> float:
	var o: Vector2i = b["origin"] as Vector2i
	var lv: float = world.land_value_layer.get_value(o.x, o.y)
	var by_tier: Array = part(world, "space", [22.0, 34.0, 60.0]) as Array
	var by_density: Array = part(world, "density_space", [1.2, 1.0, 0.75]) as Array
	var dear: float = 1.0 + float(part(world, "dear_space", 0.6)) * maxf(0.0, lv - 60.0) / 100.0
	var short: float = 1.0 + 0.25 * maxf(0.0, world.demand_model.bar_r)
	return float(by_tier[clampi(int(b.get("tier", 1)), 1, 3) - 1]) * float(by_density[clampi(int(b.get("density", 1)), 1, 3) - 1]) / dear / short


## Share of this home's people who can't pay for it.
static func priced_out(world: SimWorld, b: Dictionary) -> float:
	var tier: int = clampi(int(b.get("tier", 1)), 1, 3)
	var income: float = float((part(world, "income", [100.0, 200.0, 400.0]) as Array)[tier - 1])
	income *= 1.09 - world.demand_model.get_tax_rate(Zones.Category.RESIDENTIAL, tier) / 100.0
	var over: float = rent_of(world, b) / income - float(part(world, "affordable", 0.36))
	return clampf(over * float(part(world, "steepness", 1.5)), 0.0, float(part(world, "most_priced_out", 0.35)))


## Share of the people who sleep rough, of all who live in the city or would.
func share() -> float:
	return float(homeless) / float(maxi(1, homeless + housed))


## How much less the shops and factories make, because people who sleep rough work less.
func work_factor() -> float:
	return 1.0 - minf(float(0.15), share())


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
			var r: float = rent_of(world, b)
			var s: float = space_of(world, b)
			rent_sum += r * people
			space_sum += s * people
			housed += people
			if s < tight:
				crowded += people
			if on:
				priced = priced_out(world, b)
				workless = float(b.get("unemployed_ratio", 0.0)) * idle
		var had: float = float(b.get("homeless", 0.0))
		var want: float = float(people) * minf(most, priced + workless)
		# An empty house keeps its people on the street until others have found them something.
		var now: float = lerpf(had, want, pace) if on else 0.0
		if now < 0.05:
			b.erase("homeless")
			continue
		b["homeless"] = now
		total += now
		if priced + workless > 0.0:
			rent_out += now * priced / (priced + workless)
			work_out += now * workless / (priced + workless)
		_note_place(b["origin"] as Vector2i, roundi(now))
	homeless = roundi(total)
	by_rent = roundi(rent_out)
	by_work = roundi(work_out)
	rent = rent_sum / maxf(1.0, float(housed))
	space = space_sum / maxf(1.0, float(housed))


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
	homeless = 0
	by_rent = 0
	by_work = 0
	places.clear()
