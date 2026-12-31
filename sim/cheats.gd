class_name Cheats
extends RefCounted
## The cheat menu's switches. Everything here is off in a new city and is saved with the city.
## A cheat never changes the rules for anyone else: it only keeps the city's own numbers where the player asked.

const RICH: int = 500_000_000

var unlimited_money: bool = false
var unlimited_power: bool = false
var unlimited_water: bool = false
var high_demand: bool = false
var used: bool = false ## true once any cheat has been used in this city


func has_used() -> bool:
	# Old saves may contain active switches but omit the historical used flag.
	return used or any_on()


func any_on() -> bool:
	return unlimited_money or unlimited_power or unlimited_water or high_demand


## Called every day by the city.
func apply(world: SimWorld) -> void:
	used = has_used()
	if unlimited_money and world.funds < RICH:
		world.funds = RICH
	if world.demand_model.force_high != high_demand:
		world.demand_model.force_high = high_demand
		world.demand_model.recompute(world.buildings, world.tuning)


func add_money(world: SimWorld, amount: int) -> void:
	used = true
	world.funds += amount


func set_flag(world: SimWorld, flag: String, on: bool) -> bool:
	var previously_used: bool = has_used()
	match flag:
		"unlimited_money":
			unlimited_money = on
		"unlimited_power":
			unlimited_power = on
		"unlimited_water":
			unlimited_water = on
		"high_demand":
			high_demand = on
		_:
			return false
	if on or previously_used:
		used = true
	apply(world)
	if flag == "unlimited_power" or flag == "unlimited_water":
		world.utilities.recompute(world)
	world.utilities_changed.emit()
	return true


func unlock_everything(world: SimWorld) -> void:
	used = true
	world.milestones.unlock_all()
	world.options.future = "now"
	world.rules_changed.emit()


## Cheat: unlock one research branch on its own, as if it had been researched.
func unlock_branch(world: SimWorld, branch: String) -> bool:
	used = true
	return world.research.unlock_branch(world, branch)


## Cheat: unlock every research branch at once.
func unlock_all_research(world: SimWorld) -> void:
	used = true
	world.research.unlock_all(world)


func set_resources_lasting(world: SimWorld, on: bool) -> void:
	used = true
	world.options.resources_run_out = not on


func set_disasters(world: SimWorld, on: bool) -> void:
	used = true
	world.wide.disasters.enabled = on
	if not on:
		world.wide.disasters.events.clear()
