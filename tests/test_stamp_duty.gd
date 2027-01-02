extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(12.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(25, 10), "street")
	world.command_bus.zone_area(Rect2i(9, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(9, 11)
	var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2").duplicate()
	def["tier"] = 3
	def["residents"] = 20
	check.call(world.policies.stamp_arrivals(3, 20) == 20, "Old and new cities default to zero stamp duty")
	check.call(world.command_bus.set_stamp_duty(250), "Stamp duty is an actual player command")
	check.call(world.policies.stamp_arrivals(3, 20) == 15, "Mid duty deters a quarter of prospective rich arrivals")
	check.call(world.policies.stamp_arrivals(1, 20) == 20 and world.policies.stamp_arrivals(2, 20) == 20, "Other incomes are unaffected")
	check.call(world.command_bus.set_stamp_duty(900) and world.policies.stamp_duty_rate == 500, "Duty is bounded")
	GrowthSystem._replace(world, int(lot["id"]), Zones.Category.RESIDENTIAL, def, {})
	var bid: int = int(lot["building_id"])
	check.call(int(world.buildings[bid]["residents"]) == 10, "High stamp duty halves newcomers in actual new home growth")
	check.call(world.policies.stamp_duty_pending == 5000, "Actual rich arrivals accrue their charge only once")
	var old_mix: Dictionary = world.aging.ages[bid].duplicate()
	var existing: Dictionary = world.buildings[bid]
	def["residents"] = 30
	GrowthSystem._replace(world, int(lot["id"]), Zones.Category.RESIDENTIAL, def, existing)
	bid = int(lot["building_id"])
	AgingSystem.add_mix(old_mix, world.aging.newcomers(10))
	check.call(world.aging.ages[bid] == old_mix and world.policies.stamp_duty_pending == 10000, "Upgrading preserves old residents and charges only additional arrivals")
	var snapshot: Dictionary = SaveLoad.save_to_dict(world)
	var copy: SimWorld = SaveLoad.load_from_dict(snapshot)
	check.call(copy != null and copy.state_hash() == world.state_hash(), "Stamp duty rate and pending income round-trip")
	var before: int = world.funds
	world.budget.step_month(world)
	check.call(world.budget.last_stamp_duty == 10000 and world.policies.stamp_duty_pending == 0 and world.funds == before + world.budget.last_net, "Monthly budget collects accrued duty exactly once")
	world.budget.step_month(world)
	check.call(world.budget.last_stamp_duty == 0, "No fee repeats without newcomers")
	snapshot["runtime"]["policies"].erase("stamp_duty_rate")
	snapshot["runtime"]["policies"].erase("stamp_duty_pending")
	snapshot["runtime"]["budget"].erase("last_stamp_duty")
	copy = SaveLoad.load_from_dict(snapshot)
	check.call(copy.policies.stamp_duty_rate == 0 and copy.policies.stamp_duty_pending == 0 and copy.budget.last_stamp_duty == 0, "Legacy saves without duty fields load as zero")
	var panel: BudgetPanel = BudgetPanel.new()
	panel.setup(world)
	panel.open_tab(3)
	var count: int = 0
	for child: Node in panel._rules_box.get_children():
		if child is PanelContainer:
			count += 1
	check.call(count == world.policies.defs.size(), "Each data-driven policy is present as a card")
	var effects: Dictionary = BudgetPanel.policy_effects({"effects": {"fire": -0.25, "power": 0.05, "education": 2}})
	check.call(str(effects["good"]).contains("fire risk") and str(effects["good"]).contains("education") and str(effects["bad"]).contains("power demand"), "Benefits and downsides follow actual policy effects")
	panel._stamp_slider.value_changed.emit(100.0)
	check.call(world.policies.stamp_duty_rate == 100 and panel._stamp_amount.text.contains("10.0%"), "Slider changes actual rate and explains the deterrent")
	var dropdown: OptionButton = panel._rules_box.get_child(0).get_child(1) as OptionButton
	dropdown.item_selected.emit(1)
	check.call(not panel._policy_group.is_empty() and panel._rules_box.get_child_count() < count, "Policy group filter reveals a smaller group")
	panel.free()
