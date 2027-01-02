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

# Antigravity progress note

## Current Job
Job 22: Time and events — seasons, weekends, rush hours and city events that change traffic and demand.

## Status
- Files connected:
  - `data/events.json`: extended existing events (`street_festival`, `concert`, `big_match`) with traffic/demand multipliers and preferred seasons; added seasonal/citywide event profiles (`winter_market`, `summer_carnival`, `tech_expo`).
  - `sim/city_events.gd`: added event boosts (`traffic_boost`, `demand_c_boost`, `demand_r_boost`, `demand_i_boost`), preferred-season turnout multiplier (`season_turnout_mult`), and query methods (`traffic_mult`, `demand_mods`).
  - `sim/traffic_clock.gd`: added weekend/weekday schedule (`day_of_week`, `is_weekend`, `day_name`, `weekend_share`), seasonal multipliers (`season_traffic_mult`, `season_demand_mods`), and world-aware query methods (`share_for_world`, `is_rush_hour_for_world`, `demand_multipliers`).
  - `sim/sim_world.gd`: wired `TrafficClock.demand_multipliers(self)` into `_update_demand_mods()`.
  - `game/car_sampler.gd`: updated car animation traffic density to use `TrafficClock.share_for_world` when `sim_world` is present.
  - `tests/test_time_and_events.gd`: added integration test suite covering weekday/weekend curves, rush hours, seasonal demand and traffic shifts, weekend commercial/industrial effects, event execution and decay, and save/load backward compatibility.
- What is pushed: this commit.
- Half done: none (Job 22 fully connected and verified).
- Exact next step: Push branch `ag2/time-and-events` and open draft pull request to `claude/final`.

# Antigravity progress note

## Current Job
Job 23: City achievements and rewards that unlock nothing but are recorded and saved (there is no locking of buildings).

## Status
- Files connected:
  - `sim/achievements.gd`: extended `AchievementSystem` with `LOCKS_BUILDINGS = false`, unlock month tracking (`unlock_months`), reward grants (`_grant_reward`), civic titles (`earned_titles`), total grants (`total_grants_earned`), recent unlocks (`recent_unlocks`), card progress (`progress_for`), screen-ready summary (`summary`), and save/load serialization (`to_dict`, `from_dict`).
  - `sim/wide_world.gd`: updated `WideWorld.to_dict()` and `from_dict()` to serialize `achievement_records` while keeping legacy `achievements` key for backward compatibility.
  - `data/achievements.json`: preserved all 51 achievements with enriched categories and non-locking reward definitions (`grant`, `title`, `trophy`).
  - `tests/test_city_rewards.gd`: integration test suite verifying non-locking rewards, no milestone building changes, cheat-city lock, save/load roundtrip, and legacy save migration without retroactive cash payout.
- What is pushed: this run's commit.
- Half done: none (Job 23 fully connected, checked, and ready).
- Exact next step: Push branch `ag2/achievements` and open draft pull request to `claude/final`.
# Antigravity progress note

## Current Job
Job A1: Gemini's icon set (Results 2 / ICON_SET) into the game.

## Status
- Files connected:
  - `assets/icons/icon_set/`: 100 icons with `ICON_SET_MANIFEST.json`, `ICON_SET_SHEET_DARK.png`, `ICON_SET_SHEET_LIGHT.png`, `png_24/`, `png_48/`, `png_96/`, and `svg/` (400 asset files).
  - `assets/CREDITS.md`: added CC0 1.0 license credit for the icon set.
  - `ui/icon_set.gd`: added `IconSet` resolution manager with manifest loading, alias resolution, high-DPI tier selection (24px, 48px, 96px, SVG), and texture caching.
  - `ui/tool_icon.gd`: integrated `IconSet.get_texture()` into `ToolIcon._draw()` with fallback to procedural drawing.
  - `tests/test_icon_set.gd`: added unit/integration tests for manifest loading, 100 icon counts, aliases, tier resolution, and ToolIcon instantiation.
  - `docs/captures/icons/ICON_SET_SHEET_DARK.png`: visual showcase sheet of all 100 icons.
  - `docs/TESTED.md`: added test report line.
- What is pushed: this run's commit.
- Half done: none (Job A1 fully connected, checked, and ready).
- Exact next step: Push branch `ag2/icon-set` and open draft pull request to `claude/final`.

# Antigravity progress note

## Current Job
Job A2: Gemini's menu pictures (Results 2 / MENU_PICTURES): roads first.

## Status
- Files connected:
  - `assets/menu_pictures/roads/`: 38 master high-resolution (512x304) 3D rendered menu illustrations from Gemini's `Results 2 / MENU_PICTURES` with `MANIFEST.json`.
  - `assets/cards/`: updated 17 existing road mesh cards and connected 21 previously missing road, traffic, and bridge style illustrations at standard card resolution (256x152) for instant loading in `CardPicture` and `MenuArt`.
  - `docs/captures/menus/`: dark and light contact sheets (`MENU_PICTURES_ROADS_TRANSIT_DARK.png` and `MENU_PICTURES_ROADS_TRANSIT_LIGHT.png`) for Safar's visual inspection.
  - `assets/CREDITS.md`: added CC0 1.0 credit entry for Gemini build menu pictures.
  - `ui/card_picture.gd`: updated `has_picture()` fallback to support `grand_boulevard`, `expressway`, and `bridge_*` styles.
  - `tests/test_road_menu_pictures.gd`: added test suite exercising road cards, traffic tool cards, road size options, bridge styles, texture loading, and manifest/contact sheet existence.
  - `docs/TESTED.md`: added test report line.
- What is pushed: this run's commit.
- Half done: none (Job A2 fully connected, tested, and ready).
- Exact next step: Push branch `ag2/menu-pictures-roads` and open draft pull request to `claude/final`.

Job 24: A short report each game month — what changed, why, and what to do, as data the screens can show.

## Status
- Files connected:
  - `sim/monthly_report.gd`: added `MonthlyReport` pure deterministic simulation builder returning screen-ready Dictionaries (`changes`, `budget_breakdown`, `reasons`, `actions`, `highlights`, `mood`, `headline`).
  - `sim/city_history.gd`: extended `CityHistory` with `MAX_MONTHLY_REPORTS = 24`, `monthly_report_ready(report)` signal, `monthly_reports` storage, `latest_monthly_report()`, `get_monthly_report(month)`, and `get_monthly_reports(limit)`.
  - `sim/sim_world.gd`: moved `history.record(self)` after `wide.step_month(self)` in `_step_monthly_sliced` and `_close_month` so current month achievements and goals are included in monthly report highlights.
  - `tests/test_monthly_report.gd`: added test suite covering first/second month deltas, causal explanations, actionable recommendations, 24-month cap, and save/load persistence and legacy save compatibility.
- What is pushed: this run's commit.
- Half done: none (Job 24 fully connected, checked, and ready).
- Exact next step: Push branch `ag2/monthly-report` and open draft pull request to `claude/final`.

# Antigravity progress note

## Current Job
Job A4 & A6: Indian regional shops set (in_shop_*) and catalogue description repairs.

## Status
- Files connected:
  - `assets/models/owner/shops/`: 12 Indian regional commercial shop models (`in_shop_bengaluru_highstreet`, `in_shop_chai_dhaba`, `in_shop_chandni_shophouse`, `in_shop_jaipur_bazaar`, `in_shop_kirana_corner`, `in_shop_kolkata_arcade`, `in_shop_metro_mall`, `in_shop_mumbai_irani_corner`, `in_shop_sabzi_mandi`, `in_shop_saree_emporium`, `in_shop_shopping_complex`, `in_shop_sweet_mithai`) with full `near`, `mid`, and `far` LOD meshes and `.model.json` catalogue descriptions.
  - Repaired UTF-8 byte order mark (`\xef\xbb\xbf`) corruption in 5 catalogue description files (`assets/models/owner/homes/brick_cottage_v2.model.json`, `assets/models/owner/shops/bakery_and_cafe_v2.model.json`, `assets/models/owner/shops/small_office_v2.model.json`, `assets/models/owner/industry/warehouse_v2.model.json`, `assets/models/owner/industry/night_warehouse_sample.model.json`) so they parse under strict UTF-8 JSON.
  - `tools/model_import/source_shas.txt`: updated git blob SHA-1 references for all 36 newly imported GLB meshes.
  - `tests/test_indian_shops.gd`: added test suite covering 12 Indian shop definitions, 36 LOD meshes with glTF magic verification, 5 repaired catalogue BOM validations, and ModelCatalogue parsing.
  - `docs/captures/regional/INDIAN_SHOPS_SHOWCASE.png`: 1920x1080 contact sheet showing 3D isometric renders, facade textures, scales, and triangle budgets for Safar's visual review.
  - `docs/TESTED.md`: added test report entry.
- What is pushed: this run's commit.
- Half done: none (Job A4/A6 and catalogue repair fully connected, tested, and ready).
- Exact next step: Push branch `ag2/rebuilt-models` and open draft pull request to `claude/final`.

