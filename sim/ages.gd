class_name AgingSystem
extends RefCounted
## People are born, grow up and grow old. Each residential building tracks its
## population in three groups: children, adults, elderly. Numbers only, never
## individual people, so the system stays cheap for 200,000 people.

## Monthly: share of adults who have children (per 100 adults per month).
const BIRTH_RATE: float = 0.6
## Monthly: share of children who become adults (per 100 children per month).
const CHILD_TO_ADULT: float = 0.4
## Monthly: share of adults who become elderly (per 100 adults per month).
const ADULT_TO_ELDERLY: float = 0.15
## Monthly: share of elderly who die (per 100 elderly per month).
const ELDERLY_DEATH_RATE: float = 0.8
## Newcomers are mostly adults with some children.
const NEWCOMER_ADULT_SHARE: float = 0.8
## A generation takes about 20 game years (~240 months): children~6y, adults~12y, elderly~2y.

var ages: Dictionary = {} # building id -> {"children": int, "adults": int, "elderly": int}
var _rng: RandomNumberGenerator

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
	var births: int = 0
	var deaths: int = 0
	for bid_v: Variant in ages.keys():
		var bid: int = int(bid_v)
		var a: Dictionary = ages[bid] as Dictionary
		if not world.buildings.has(bid):
			ages.erase(bid)
			continue
		var c: int = int(a.get("children", 0))
		var ad: int = int(a.get("adults", 0))
		var el: int = int(a.get("elderly", 0))
		# Births from adults.
		var new_born: int = 0
		if ad > 0:
			new_born = int(float(ad) * BIRTH_RATE / 100.0)
			if _rng.randf() < float(ad) * BIRTH_RATE / 100.0 - float(new_born):
				new_born += 1
		births += new_born
		c += new_born
		# Children become adults.
		var grow_up: int = int(float(c) * CHILD_TO_ADULT / 100.0)
		if _rng.randf() < float(c) * CHILD_TO_ADULT / 100.0 - float(grow_up):
			grow_up += 1
		c -= grow_up
		ad += grow_up
		# Adults become elderly.
		var age_up: int = int(float(ad) * ADULT_TO_ELDERLY / 100.0)
		if _rng.randf() < float(ad) * ADULT_TO_ELDERLY / 100.0 - float(age_up):
			age_up += 1
		ad -= age_up
		el += age_up
		# Elderly die.
		var pass_on: int = int(float(el) * ELDERLY_DEATH_RATE / 100.0)
		if _rng.randf() < float(el) * ELDERLY_DEATH_RATE / 100.0 - float(pass_on):
			pass_on += 1
		deaths += pass_on
		el -= pass_on
		a["children"] = c
		a["adults"] = ad
		a["elderly"] = el
	return {"births": births, "deaths": deaths}


## Add newcomers to a building (growth). Mostly adults with some children.
func add_newcomers(building_id: int, count: int) -> void:
	if count <= 0:
		return
	var a: Dictionary = ages.get(building_id, {}) as Dictionary
	if a.is_empty():
		a = split_residents(count)
		ages[building_id] = a
		return
	var adults: int = int(float(count) * NEWCOMER_ADULT_SHARE)
	var children: int = count - adults
	a["adults"] = int(a.get("adults", 0)) + adults
	a["children"] = int(a.get("children", 0)) + children
