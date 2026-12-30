class_name TestBridgeTypes
extends RefCounted

static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 64, 64)
	w.milestones.unlock_all()
	w.funds = 5000000
	w.terrain.heights.fill(2.0)
	var a: Vector2i = Vector2i(8, 10)
	var b: Vector2i = Vector2i(14, 10)
	var t: Vector2i = Vector2i(11, 10)
	var line: Array[Vector2i] = TilePicking.axis_line_to_tiles(a,b,Rect2i(0,0,64,64))
	var base: int = int(RoadBuilder.check(w,line,"road",RoadGraph.LEVEL_BRIDGE)["cost"])
	var funds: int = w.funds
	var extra: int = BridgeTypes.build_extra(w.road_graph,line,"road",RoadGraph.LEVEL_BRIDGE,"truss")
	check.call(w.command_bus.place_shaped_road(a,b,"road","straight",false,"bridge",Vector2i(-1,-1),false,"truss"), "Chosen road bridge builds")
	check.call(w.funds == funds-base-extra, "Bridge debit matches displayed total")
	check.call(w.road_graph.extras.bridge_style.get(t) == "truss", "Bridge keeps chosen type")
	check.call(BridgeTypes.deck_tiles(w.road_graph,t).size() == 5, "Retrofit targets entire deck only")
	var price: int = BridgeTypes.retrofit_cost(w.road_graph,t,"stone")
	funds = w.funds
	check.call(w.command_bus.change_bridge_style(t,"stone") and w.funds == funds-price, "Retrofit debits exact price")
	check.call(w.road_graph.extras.bridge_style.get(t) == "stone", "Retrofit changes type")
	check.call(not w.command_bus.change_bridge_style(t,"stone") and w.funds == funds-price, "Same style is not charged")
	check.call(not w.command_bus.change_bridge_style(t,"invalid"), "Unknown style rejected")
	check.call(BridgeTypes.TYPES.size()==12,"All twelve styles available")
	var e: RoadExtras = RoadExtras.new()
	e.set_tile_state(t, w.road_graph.extras.tile_state(t))
	check.call(e.bridge_style.get(t)=="stone","Undo snapshot includes style")
	e.set_tile_state(t, w.road_graph.extras.tile_state(t).slice(0,14))
	check.call(e.bridge_style.is_empty(),"Old tile data still loads without a stored style")

	var saved: Dictionary = SaveLoad.save_to_dict(w)
	var loaded: SimWorld = SaveLoad.load_from_dict(saved)
	check.call(loaded != null and loaded.road_graph.extras.bridge_style.get(t) == "stone", "Saved bridge type survives reload")

	check.call(w.command_bus.change_bridge_style(t, "beam") and w.road_graph.extras.bridge_style.get(t) == "beam", "Explicit beam is a real saved style")
	check.call(w.command_bus.change_bridge_style(t, BridgeTypes.AUTO) and w.road_graph.extras.bridge_style.get(t) == BridgeTypes.AUTO, "Automatic selection is independently selectable")
	var automatic: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(automatic != null and automatic.road_graph.extras.bridge_style.get(t) == BridgeTypes.AUTO, "Automatic style survives save and reload")
