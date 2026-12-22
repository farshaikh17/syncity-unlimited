class_name TestCheats
extends RefCounted
## The cheat menu changes only what it says, saves with the city, and is off in a new one.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	assert_fn.call(not w.cheats.any_on() and not w.cheats.used, "A new city has no cheat on")
	w.funds = 1000
	w.cheats.add_money(w, 250_000)
	assert_fn.call(w.funds == 251_000 and w.cheats.used, "Adding money adds exactly that")
	w.cheats.set_flag(w, "unlimited_money", true)
	w.funds = 5
	w.tick(w.ticks_per_month)
	assert_fn.call(w.funds >= Cheats.RICH, "Unlimited money keeps the city rich (%d)" % w.funds)
	w.cheats.set_flag(w, "unlimited_money", false)
	w.funds = 10
	w.tick(1)
	assert_fn.call(w.funds < 100_000, "Switching it off stops the top-up")
	assert_fn.call(w.utilities.get_balance(w, "power_plant")["supply"] < 1_000_000, "Power is short before the cheat")
	w.cheats.set_flag(w, "unlimited_power", true)
	assert_fn.call(int(w.utilities.get_balance(w, "power_plant")["supply"]) >= 1_000_000_000, "Power never runs short with the cheat")
	assert_fn.call(int(w.utilities.get_balance(w, "water_source")["supply"]) < 1_000_000, "Water is not changed by the power cheat")
	w.cheats.set_flag(w, "high_demand", true)
	assert_fn.call(w.demand_model.bar_r == 1.0 and w.demand_model.bar_c == 1.0 and w.demand_model.bar_i == 1.0 and w.demand_model.held_back.is_empty(), "High demand fills every bar")
	w.cheats.set_flag(w, "high_demand", false)
	assert_fn.call(w.demand_model.bar_r < 1.0 or w.demand_model.bar_c < 1.0, "High demand switches off again")
	assert_fn.call(not w.cheats.set_flag(w, "nonsense", true), "An unknown cheat is refused")
	w.cheats.unlock_everything(w)
	assert_fn.call(w.milestones.is_unlocked("anything_at_all"), "Unlock everything unlocks everything")
	w.cheats.set_disasters(w, true)
	assert_fn.call(w.wide.disasters.enabled, "Disasters can be switched on")
	w.cheats.set_disasters(w, false)
	assert_fn.call(not w.wide.disasters.enabled, "Disasters can be switched off")
	var saved: Dictionary = SaveLoad.save_to_dict(w)
	var back: SimWorld = SaveLoad.load_from_dict(saved)
	assert_fn.call(back.cheats.unlimited_power and back.cheats.used and not back.cheats.unlimited_money, "Cheats are saved with the city")
	var panel: CheatPanel = CheatPanel.new()
	panel.setup(w, null, null)
	panel.toggle_visible()
	assert_fn.call(panel.is_open() and panel.has_deposits(), "The panel opens and offers the resource brush")
	var spot: Vector2i = Vector2i(-1, -1)
	for i: int in range(w.width * w.height):
		if not w.terrain.is_water_tile(i % w.width, i / w.width):
			spot = Vector2i(i % w.width, i / w.width)
			break
	var before: float = w.deposits.amount("coal", spot)
	assert_fn.call(w.deposits.paint("coal", spot, 1, 50.0) and w.deposits.amount("coal", spot) > before, "The brush puts coal in the ground")
	panel.free()
