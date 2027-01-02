# Antigravity progress note

## Current Job
Job 21: Tourism — landmarks, airport and cruise port bring visitors and money.

## Status
- Files connected:
  - `data/services.json`: added `cruise_port` landmark service definition.
  - `data/specialisations.json`: added `transit_pass` price, `tourism_gateways` configuration, and updated tourism track buildings.
  - `sim/hotels.gd`: added `cruise_port` and `airport` as gateway magnets, and implemented `Hotels.hotel_tiles(world)` for visitor routing.
  - `sim/specialisations.gd`: added `tourism_breakdown`, seasonal tourism multiplier (`tourism_season_mult`), gateway arrivals (`airport` & `cruise_port`), transit pass revenue (`visitor_transit_riders`), and updated advisor hints.
  - `sim/travellers.gd`: expanded `_visitors` and `_visitor_gateways` to route visitor trips across gateways, sights, and hotels.
  - `tests/test_tourism_system.gd`: added integration test suite covering landmarks, hotel guests, airport arrivals, cruise port, trips routing, and save/load backward compatibility.
- What is pushed: none yet (this run's commit).
- Half done: none (Job 21 fully connected and ready).
- Exact next step: Push branch `ag2/tourism` and open draft pull request to `claude/final`.
