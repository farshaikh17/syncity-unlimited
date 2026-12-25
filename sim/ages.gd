class_name AgingSystem
extends RefCounted
## People are born, grow up and grow old. Each residential building tracks its
## population in three groups: children, adults, elderly. Numbers only, never
## individual people, so the system stays cheap for 200,000 people.

var ages: Dictionary = {} # building id -> {"children": int, "adults": int, "elderly": int}
var _rng: RandomNumberGenerator
var deaths_last: int = 0

func _init() -> void:
	_rng = RandomNumberGenerator.new()


## Split a building's residents into a balanced age mix. Used for new buildings
## and for old saves that only know the total resident count.
func split_residents(residents: int) -> Dictionary:
	var adults: int = int(float(residents) * 0.6)
	var children: int = int(float(residents) * 0.25)
	var elderly: int = residents - adults - children
	if elderly < 0:
		elderly = 0
		adults = residents - children
	return {"children": children, "adults": adults, "elderly": elderly}


## Register a building with the aging system. Called when a building is created.
func register_building(building_id: int, residents: int) -> void:
	if ages.has(building_id):
		return
	ages[building_id] = split_residents(residents)


## Remove a building from the aging system (demolished or abandoned).
func remove_building(building_id: int) -> void:
	ages.erase(building_id)


## Number of children in a building.
func children(building_id: int) -> int:
	var a: Dictionary = ages.get(building_id, {}) as Dictionary
	return int(a.get("children", 0))


## Number of adults in a building (the working-age population).
func adults(building_id: int) -> int:
	var a: Dictionary = ages.get(building_id, {}) as Dictionary
	return int(a.get("adults", 0))


## Number of elderly in a building.
func elderly(building_id: int) -> int:
	var a: Dictionary = ages.get(building_id, {}) as Dictionary
	return int(a.get("elderly", 0))


## Total residents across all tracked buildings.
func total_residents() -> int:
	var total: int = 0
	for a_v: Variant in ages.values():
		var a: Dictionary = a_v as Dictionary
		total += int(a.get("children", 0)) + int(a.get("adults", 0)) + int(a.get("elderly", 0))
	return total


## Total adults across all tracked buildings (workers).
func total_adults() -> int:
	var total: int = 0
	for a_v: Variant in ages.values():
		var a: Dictionary = a_v as Dictionary
		total += int(a.get("adults", 0))
	return total


## One month of aging: births, children become adults, adults become elderly,
## elderly die. Returns the number of births and deaths this month.
func step_month(world: SimWorld) -> Dictionary:
	_rng.seed = hash([world.seed_value, world.month_count])
	var rates: Dictionary = world.tuning.get("aging", {})
	var birth_rate: float = float(rates.get("birth_rate", 0.69))
	var child_to_adult: float = float(rates.get("child_to_adult", 1.39))
	var adult_to_elderly: float = float(rates.get("adult_to_elderly", 0.69))
	var elderly_death_rate: float = float(rates.get("elderly_death_rate", 4.17))
	var births: int = 0
	var deaths: int = 0
	var building_ids: Array = ages.keys()
	building_ids.sort()
	for bid_v: Variant in building_ids:
		var bid: int = int(bid_v)
		var a: Dictionary = ages[bid] as Dictionary
		if not world.buildings.has(bid) or bool(world.buildings[bid].get("abandoned", false)):
			ages.erase(bid)
			continue
		var c: int = int(a.get("children", 0))
		var ad: int = int(a.get("adults", 0))
		var el: int = int(a.get("elderly", 0))
		# Births from adults.
		var new_born: int = 0
		if ad > 0:
			new_born = int(float(ad) * birth_rate / 100.0)
			if _rng.randf() < float(ad) * birth_rate / 100.0 - float(new_born):
				new_born += 1
		births += new_born
		c += new_born
		# Children become adults.
		var grow_up: int = int(float(c) * child_to_adult / 100.0)
		if _rng.randf() < float(c) * child_to_adult / 100.0 - float(grow_up):
			grow_up += 1
		c -= grow_up
		ad += grow_up
		# Adults become elderly.
		var age_up: int = int(float(ad) * adult_to_elderly / 100.0)
		if _rng.randf() < float(ad) * adult_to_elderly / 100.0 - float(age_up):
			age_up += 1
		ad -= age_up
		el += age_up
		# Elderly die.
		var pass_on: int = int(float(el) * elderly_death_rate / 100.0)
		if _rng.randf() < float(el) * elderly_death_rate / 100.0 - float(pass_on):
			pass_on += 1
		deaths += pass_on
		el -= pass_on
		a["children"] = c
		a["adults"] = ad
		a["elderly"] = el
	deaths_last = deaths
	return {"births": births, "deaths": deaths}


## Add newcomers to a building (growth). Mostly adults with some children.
func add_newcomers(building_id: int, count: int, adult_share: float = 0.8) -> void:
	if count <= 0:
		return
	var a: Dictionary = ages.get(building_id, {}) as Dictionary
	var adults: int = roundi(float(count) * clampf(adult_share, 0.0, 1.0))
	var children: int = count - adults
	a["adults"] = int(a.get("adults", 0)) + adults
	a["children"] = int(a.get("children", 0)) + children
	a["elderly"] = int(a.get("elderly", 0))
	ages[building_id] = a


func seed_missing_homes(buildings: Dictionary) -> void:
	for building: Dictionary in buildings.values():
		if int(building.get("zone_cat", Zones.Category.NONE)) != Zones.Category.RESIDENTIAL:
			continue
		var id: int = int(building["id"])
		if bool(building.get("abandoned", false)):
			remove_building(id)
		else:
			register_building(id, int(building.get("residents", 0)))
