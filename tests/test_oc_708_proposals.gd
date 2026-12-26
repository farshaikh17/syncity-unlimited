class_name TestOc708Proposals
extends RefCounted
## V3-708: adviser proposals - reward, bribe, the off switch, a fired adviser, and
## approve-only building through CommandBus.

static func _city() -> SimWorld:
	var world: SimWorld = ShowcaseBuilder.build_showcase_world()
	world.funds = 120000
	return world

static func _empty_tile(w: SimWorld, service_id: String) -> Vector2i:
	for y: int in range(w.height):
		for x: int in range(w.width):
			var t: Vector2i = Vector2i(x, y)
			if w.get_placement_problem(service_id, t) == "":
				return t
	return Advisors.NO_PLACE

static func _inject_no_park(s: AdvisorState, tile: Vector2i) -> void:
	var np: Problem = Problem.new()
	np.id = "no_park"
	np.severity = Advisors.Severity.WARN
	np.months = 0
	np.tile = tile
	np.tool = "park"
	s.problems.append(np)

static func run(assert_fn: Callable) -> void:
	_off_switch(assert_fn)
	_fired_is_silent(assert_fn)
	_no_proposal_no_build(assert_fn)
	_insufficient_funds(assert_fn)
	_reward_then_approve(assert_fn)
	_bribe_shape(assert_fn)

static func _off_switch(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	var a: Advisors = Advisors.new()
	a.setup()
	a.set_proposals_enabled(false)
	var prop: Dictionary = a.propose(Advisors.Id.UTILITIES, w, 1)
	assert_fn.call(prop.is_empty(), "Advisers: no proposals when switched off")

static func _fired_is_silent(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	var a: Advisors = Advisors.new()
	a.setup()
	a.fire(Advisors.Id.UTILITIES)
	var prop: Dictionary = a.propose(Advisors.Id.UTILITIES, w, 1)
	assert_fn.call(prop.is_empty(), "Advisers: a fired adviser makes no proposal")

static func _no_proposal_no_build(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	var a: Advisors = Advisors.new()
	a.setup()
	assert_fn.call(not a.approve(Advisors.Id.UTILITIES, w), "Advisers: nothing is built without a proposal")

static func _insufficient_funds(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	w.funds = 0
	var a: Advisors = Advisors.new()
	a.setup()
	var victim: Dictionary = w.buildings.values()[0] as Dictionary
	victim["has_power"] = false
	a.evaluate(w, 1)
	var prop: Dictionary = a.propose(Advisors.Id.UTILITIES, w, 1)
	assert_fn.call(prop.is_empty(), "Advisers: no proposal when the city cannot pay")

static func _reward_then_approve(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	var a: Advisors = Advisors.new()
	a.setup()
	var tile: Vector2i = _empty_tile(w, "park")
	assert_fn.call(tile != Advisors.NO_PLACE, "Advisers: the showcase has an empty buildable tile")
	var s: AdvisorState = a.advisor_state(Advisors.Id.ENVIRONMENT)
	_inject_no_park(s, tile)
	var prop: Dictionary = a.propose(Advisors.Id.ENVIRONMENT, w, 1, false)
	assert_fn.call(not prop.is_empty(), "Advisers: a proposal is offered for an open problem")
	assert_fn.call(str(prop.get("kind", "")) == "reward", "Advisers: a reward proposal is open")
	assert_fn.call(bool(prop.get("approved", false)) == false, "Advisers: nothing is built before approval")
	var payload: Dictionary = prop.get("payload", {}) as Dictionary
	assert_fn.call(str(payload.get("op", "")) == "place_service", "Advisers: the proposal places a service")
	assert_fn.call(str(payload.get("service_id", "")) == "park", "Advisers: the proposal plants a park")
	var price: int = int(prop.get("price", 0))
	assert_fn.call(price > 0, "Advisers: the proposal quotes a real price")
	assert_fn.call(w.funds >= price, "Advisers: the city can afford it")
	var index: int = tile.y * w.width + tile.x
	assert_fn.call(int(w.services.tile_to_service[index]) < 0, "Advisers: no park stands before approval")
	assert_fn.call(a.approve(Advisors.Id.ENVIRONMENT, w), "Advisers: approving builds the proposal through CommandBus")
	assert_fn.call(bool(prop.get("approved", false)), "Advisers: the proposal is marked approved")
	assert_fn.call(int(w.services.tile_to_service[index]) >= 0, "Advisers: the park stands after approval")
	assert_fn.call(s.loyalty == 75.0, "Advisers: a reward lifts the adviser's loyalty")

static func _bribe_shape(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	var a: Advisors = Advisors.new()
	a.setup()
	var tile: Vector2i = _empty_tile(w, "park")
	assert_fn.call(tile != Advisors.NO_PLACE, "Advisers: the showcase has an empty buildable tile")
	var s: AdvisorState = a.advisor_state(Advisors.Id.ENVIRONMENT)
	_inject_no_park(s, tile)
	var prop_r: Dictionary = a.propose(Advisors.Id.ENVIRONMENT, w, 1, false)
	var price_r: int = int(prop_r.get("price", 0))
	var prop_b: Dictionary = a.propose(Advisors.Id.ENVIRONMENT, w, 2, true)
	assert_fn.call(not prop_b.is_empty(), "Advisers: a bribe proposal is offered")
	assert_fn.call(str(prop_b.get("kind", "")) == "bribe", "Advisers: the bribe is marked a bribe")
	assert_fn.call(int(prop_b.get("price", 0)) < price_r, "Advisers: a bribe costs less than the reward")
	assert_fn.call(prop_b.has("drawback") and str(prop_b.get("drawback", "")).contains("scandal"), "Advisers: a bribe's drawback warns of scandal")
	assert_fn.call(prop_r.has("drawback") and str(prop_r.get("drawback", "")).contains("scandal") == false, "Advisers: a reward's drawback names no scandal")
