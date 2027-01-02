class_name CityOptions
extends RefCounted
## How a city works: chosen before the start, changeable at any time, saved with the city. Some switches live in the system they
## belong to (weather, disasters, cheats, budget); read() and set_value() know where, so both option pages stay the same.

const GROWTH_NAMES: Array[String] = ["Slow", "Normal", "Fast"]
## When the buildings of the Future menu open.
const FUTURE_MODES: Array[String] = ["now", "never"]
const FUTURE_NAMES: Array[String] = ["Open from the start", "Never"]
## What counts as futuristic. New futuristic buildings and transport belong in this list.
const FUTURE_KEYS: Array[String] = ["fusion_plant", "future_arcology_spire_redo", "future_biodome_lab_redo", "future_quantum_nexus_redo", "future_skyport_hub_redo", "holo_plaza", "skyspire", "skytrain", "sky_well", "zero_waste_tower", "med_spire", "learning_spire", "sky_tether", "skyspire_mega",
	"x8_geodesic_biodome_civic", "x8_orbital_ring_campus", "x8_sail_wave_cultural", "x8_sweeping_arch_transit", "x8_tiered_lotus_arcology", "x8_twisting_helix_tower",
	"m1_6_future_sky_tether", "m1_7_future_mind_campus", "sc40_orbital_spaceport_center"]
## Every option with its value in a new city. The first page of a new city shows these, so Start works at once.
const DEFAULTS: Dictionary = {
	"growth": 1, "future": "now", "computer_towns": true, "disasters": 0, "weather": true, "resources_run_out": true,
	"dam_failures": true, "starting_policies": [],
	"small_streets": true, "homelessness": true, "slums": true, "road_wear": true, "parking": false, "beginner": false, "can_resign": true, "unlimited_money": false, "casinos": true, "smoke": true, "fires": true,
}

## 0 slow, 1 normal, 2 fast (see GrowthSystem.pick_lots).
var growth: int = 1
var future: String = "now"
## Off: mines and wells never empty the ground.
var resources_run_out: bool = true
## Off: dam failures are switched off and dams never flood downstream.
var dam_failures: bool = true
## Large new zones get their own small streets.
var small_streets: bool = true
## Off: nobody ever loses their home.
var homelessness: bool = true
## Off: people without a home put up no slums.
var slums: bool = true
## Off: roads never wear out and there are no accidents.
var road_wear: bool = true
## On: businesses and the city must find room for the cars. Off by default.
var parking: bool = false
## On: casinos may be built. Off: no new casinos and the existing ones close.
var casinos: bool = true
## Off: factory and power plant chimneys send up no smoke.
var smoke: bool = true
## Off: no building catches fire, and fires now burning go out.
var fires: bool = true
## On: tools the city has not grown into are left out of the menus, see Beginner.
var beginner: bool = false


## All options as they are now. The towns belong to the region, so the caller adds "computer_towns" when there is one.
static func read(world: SimWorld) -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate()
	for key: String in ["growth", "future", "resources_run_out", "dam_failures", "small_streets", "homelessness", "slums", "road_wear", "parking", "beginner", "casinos", "smoke", "fires"]:
		out[key] = world.options.get(key)
	out["disasters"] = world.wide.disasters.frequency
	out["weather"] = world.wide.weather.enabled
	out["can_resign"] = world.budget.bankruptcy_enabled
	out["unlimited_money"] = world.cheats.unlimited_money
	return out


static func set_value(world: SimWorld, key: String, value: Variant) -> void:
	match key:
		"growth":
			world.options.growth = clampi(int(value), 0, 2)
		"future":
			world.options.future = str(value) if FUTURE_MODES.has(str(value)) else "now"
			world.rules_changed.emit()
		"resources_run_out", "dam_failures", "small_streets", "homelessness", "slums":
			world.options.set(key, bool(value))
			if key == "homelessness" and not bool(value):
				world.housing.clear(world)
			if key in ["homelessness", "slums"] and not bool(value):
				world.slums.clear()
		"beginner":
			world.options.beginner = bool(value)
			world.rules_changed.emit()
		"parking":
			world.options.parking = bool(value)
			world.parking.step(world)
		"casinos":
			world.options.casinos = bool(value)
		"smoke":
			world.options.smoke = bool(value)
			world.rules_changed.emit()
		"fires":
			world.options.fires = bool(value)
			if not bool(value):
				world.fires.put_out_all()
		"road_wear":
			world.options.road_wear = bool(value)
			if not bool(value):
				world.road_wear.clear(world)
		"disasters":
			world.wide.disasters.frequency = clampi(int(value), 0, DisasterSystem.FREQUENCY_NAMES.size() - 1)
		"weather":
			world.wide.weather.set_enabled(bool(value))
			world.utilities.dirty = true
		"can_resign":
			world.budget.bankruptcy_enabled = bool(value)
		"unlimited_money":
			if world.cheats.unlimited_money != bool(value):
				world.cheats.set_flag(world, key, bool(value))


static func apply(world: SimWorld, values: Dictionary) -> void:
	for key_v: Variant in values.keys():
		set_value(world, str(key_v), values[key_v])
	var starting: Variant = values.get("starting_policies", [])
	if starting is Array and not starting.is_empty():
		world.policies.apply_starting_policies(starting)
		world.road_graph.set_lights_mult(world.policies.factor("junction_capacity"))
		world.utilities.dirty = true
		world._update_demand_mods()
		world.demand_model.recompute(world.buildings, world.tuning)
