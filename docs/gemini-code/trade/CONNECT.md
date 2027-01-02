JOB TRADE CONNECT (Worker 5 — NOT RUN)

Status: NOT RUN — statically verified against branch claude/final (commit 7fb292a); not executed in Godot.
Drive Folder: Syncity queue / Results 2 / GAME_CODE / JOB TRADE

# 1. Files Delivered and Project Paths
- trade_prices.gd -> res://sim/trade_prices.gd (replaces existing TradePrices in place)
- trade_deals.gd -> res://sim/trade_deals.gd (replaces existing TradeDeals in place)
- neighbours.gd -> res://sim/neighbours.gd (replaces existing NeighbourSystem in place)
- freight.gd -> res://sim/freight.gd (replaces existing Freight in place)
- trade_market.json -> res://data/trade_market.json (new data file with neighbour profiles, market shocks, and freight constants)
- test_trade_system.gd -> res://tests/test_trade_system.gd (auto-discovered by res://tests/test_runner.gd)

# 2. Exact Lines in Existing Files That Call the New Code
- res://sim/budget.gd line 175 (existing monthly settlement):
- Existing line: last_deal_net = world.neighbours.settle_month(world) - world.housing.next_door_bill(world)
- Add directly after line 175: world.neighbours.generate_monthly_offers(world)
- Effect: each month after settling active deals, connected neighbours expire stale offers and propose fresh floating or fixed-price contracts.
- res://sim/traffic.gd line 505 (already wired — no edit required):
- Existing line: _st_freight.append_array(Freight.plan(world))
- Effect: Freight.plan(world) now appends Freight.trade_deal_routes(world), so active neighbour deals automatically spawn real truck traffic between city trade anchors/industry and the matching neighbour border gate.
- res://sim/budget.gd line 182 (already wired — no edit required):
- Existing line: last_freight_income = Freight.monthly_income(world)
- Effect: Freight.monthly_report(world) now includes trade_deal_trucks, trade_deal_trains, and rail_dispatches alongside all existing hub counts.
- Optional UI hooks (res://ui/world_panel.gd around line 646):
- Call world.deposits.drift.market_snapshot() to display moving prices, 12-month history, trends ("rising" / "falling" / "steady"), and active regional shocks.
- Call world.neighbours.offered_deals / accept_trade_deal(offer_id, world) / decline_trade_deal(offer_id) and Freight.rail_plan(world) to show pending neighbour offers, locked vs floating contract prices, and active freight train dispatches.
- Call world.deposits.drift.apply_market_shock(good, delta, months, label) from regional/city event triggers when a regional shortage or surplus occurs.

# 3. What Is Saved With the City
- ResourceSystem.drift (TradePrices.to_dict()) saved inside sim/resources.gd line 632 ("drift": drift.to_dict()):
- Existing keys: base_prices, multipliers, last_deltas, months_elapsed.
- New keys: history (Dictionary of good -> Array[float], up to 12 months) and shocks (Array[Dictionary] of active regional shocks).
- NeighbourSystem saved automatically via SaveLoad._dump_object (sim/save_load.gd):
- Existing properties: city_names, connected, roads_out, deals, offered_deals (each offer now also stores locked: bool and expires_month: int), trade_deals_state (each deal inside TradeDeals now also stores locked_price: int and last_delivery_ratio: float), last_trade_deal_net, last_trade_deal_warnings, last_trade_deal_ended, _next_offer_id.
- New properties: last_trade_deal_deliveries: Array, last_trade_traffic_report: Dictionary.

# 4. How Old Saved Cities Keep Loading
- TradePrices.from_dict(): If history or shocks are absent from an old save, history[good] initializes cleanly to [current_multiplier] and _shocks initializes to [].
- TradeDeals.from_dict(): If locked_price or last_delivery_ratio are absent on saved deals, they default to 0 (floating market price, matching original behavior) and 1.0.
- NeighbourSystem via SaveLoad._restore_object(): Missing last_trade_deal_deliveries and last_trade_traffic_report keep their default [] and {} values. Old offers without locked or expires_month default to false and -1 (never expires unexpectedly).
- All existing tests (test_trade_prices.gd, test_trade_deals.gd, test_trade_deals_live.gd, test_trade_live.gd, test_freight.gd) keep identical default behavior when no locked deals, shocks, or active neighbour deals are present.
