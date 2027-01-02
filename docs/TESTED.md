# What has been tested

Read this before testing anything. Made on 1 January from `docs/HANDOFF-FINISH.md` and `docs/TECHNICAL-FINISH.md` on `claude/final`, both playtest pages and `tests/`.

**How:** AUTO = automatic test (`tests/test_<name>.gd`); the whole set passed on GitHub on 1 January on `claude/final` (commit 992d24b72). LONG = 4 cities played for 20 years without screens, 31 December, no crash. GAME = seen in the running game (Safar's play on 27 or 28 December on older builds, or pictures taken from the game). AUTO proves the logic, not what the player sees.

## Seen in the running game

| Feature | How, when | Result |
|---|---|---|
| Music and sound controls | GAME 28 Dec; AUTO audio, screen_sounds | Controls liked. Soundtrack fix since then: not heard |
| Pause | GAME 28 Dec | Works |
| Graphics settings | GAME 28 Dec; AUTO quality_presets | Make sense; Low and Medium look alike |
| Drawing curved roads | GAME 28 Dec; AUTO road_shapes, road_bend | Liked |
| Flyovers | GAME 28 Dec; AUTO flyovers | Look good once built; the refusal message confused |
| Wind turbine placing | GAME 28 Dec; AUTO turbine_construction | Prompts and animation liked |
| Main menu | GAME 28 Dec; AUTO main_menu | Better then; new look still to come |
| Frame rate | GAME 28 Dec | Below 30 on the laptop on every setting; not measured since |
| Graphics memory and draw calls | Measured 31 Dec | Memory down about 36%; draw calls within budget; triangles over at near zoom |
| Footpath streets | AUTO pedestrian_streets; pictures 31 Dec | Passes |
| Saving and loading | AUTO save_load, save_exit, rotating_autosaves; LONG | Saves reload identical |
| Month-end slowdown | Measured 31 Dec | Reduced; longest day 184 ms in a 34k city |

## Tested automatically (and in long games where marked)

All pass on 1 January.

| Feature | Tests |
|---|---|
| Zoning and growth (LONG) | zoning, growth_balance, zone_rescan, zone_streets, hospital_growth |
| Money, budget, loans, debt (LONG) | budget, lending, cash_warning, debt_warning, oc_hunt_money_loans |
| Power, water, sewage, garbage (LONG) | utilities, sewage, landfill, rubbish_trucks, dams |
| Services: police, fire, health, schools (LONG) | services, fire_and_rescue, crime, school_years |
| Traffic and junctions (LONG) | traffic, traffic_puzzle, lane_control, signal_timing, jam_finder |
| Public transport (LONG) | public_transport, transit_line_edit, ticket_price, rail_network |
| Freight and trade (LONG) | freight_system, trade_deals_live, supply_chain, buy_connections |
| Bridges, tunnels, highways | bridge_types, auto_bridge, highway_ramp, road_widening |
| Terrain and land tools | terrain, terrain_brush_plan, water_edge, deposit_brush |
| Farms and seasons | farm_types, living_farms, crop_seasons_live, calendar_season |
| Mines and goods | coal_mine, mines_menu, goods, fuel_refinery |
| Parks, sports, leisure | park_layout, park_recreation, casinos, hotels, wonders |
| Disasters and fires | disaster_damage, oc_disasters_recover, consequences |
| Region play (code only) | region_play, region_trade, region_found_and_expand |
| Sample cities load | oc_v3_802_sample_cities_load, v3_882_sample_cities |
| Undo and bulldoze | undo, undo_bulldoze, confirm_big_placement |
| Advisers, news, guide, goals | advisors, news, next_steps, goals, missions, milestones |
| Screens and menus (logic only) | side_menu, settings_menu, city_hall, graphs, info_views |
| Camera, keys, accessibility | city_camera, camera_limits, shortcut_rebinding, access_settings |
| Models load and have cards | every_model_reachable, glb_validation, model_card_pictures |
| Construction stages and cranes | construction_models, construction_animation, crane_and_scaffold |

## Road work, 2 January

- Big zones with small streets: AUTO script on 2 Jan over water, a slope and the map edge: every new street joins the road, none on water. Zoning over an existing road now lays small streets on each side of it (automated test). The preview was seen in game pictures on flat land only.
- Road & traffic menu pictures (Job A2): AUTO test_road_menu_pictures (38 illustrations across roads, lane options, bridge styles and traffic tools verified; contact sheets in docs/captures/menus/).


## Never tried: do these next, in this order

| What | Owner |
|---|---|
| 1. The Windows build opened and played on a real Windows machine | OpenCode chat 1 |
| 2. The first ten minutes in one go on an empty region plot, in the running game | Sakshi's Claude |
| 3. A farming-only town and an industry-only town, played until they work or fail | Sakshi's Claude (farming: build chat) |
| 4. Spending down to nothing and into bankruptcy in the running game | Sakshi's Claude |
| 5. Random clicking and every tool on every kind of tile, including water, hills and edges (T5) | Sakshi's Claude |
| 7. Opening each sample city from the menu in the running game, then building on it and saving | Sakshi's Claude |
| 8. Every screen at 1366x768 and 1920x1080: nothing cut off | OpenCode chat 1 |
| 9. Every connected model loaded one by one, with failures listed | OpenCode chat 2 |
| 10. People, cars, smoke and farm animals moving when zoomed in | Animated models thread |
| 11. Building work visibly moving on a site | Gemini Worker 3 makes the kit; the "new models" thread puts it in the game |
| 12. Frame rate on the laptop with a big city (not a condition for the next version) | OpenCode chat 1 |

## After a test
Add or change one line here: what, how, date, result. Move it out of "Never tried".

- 2 January 2027: malformed simulation definition regression (extensions, events, missions, specialties) and existing feature suites, Godot 4.8 asset-light import then seven headless suites: 296/296 assertions passed. Actual UI interaction not seen; full asset import and CI not yet complete.

- 2 January 2027: operational readiness audit #5/#7/#17/#24: new 24-assertion regression reproduced 14 failures on unchanged code, then passed; ten focused Godot 4.8 headless suites 187/187 assertions passed after asset-light import. Actual moving/clicking not seen.

- 2 January 2027: utility operating/ledger audit #19/#20/#23; 36-assertion regression reproduced 19 failures before fix; after import with relevant utility models, eleven focused Godot 4.8 suites 251/251 passed, including save/power/water. Actual UI interaction not seen.

- 2 January 2027: Job A1 IconSet integration: 100-icon unified set in assets/icons/icon_set/ (svg, 24px, 48px, 96px PNG and dark/light sheets) verified across all 400 asset files; manifest loaded, aliases mapped, IconSet tier resolution and ToolIcon instantiation tested with test_icon_set.gd.

- 2 January 2027: Job A4/A6 Indian shops and catalogue repairs: connected 12 Indian regional shop models (in_shop_*) with near, mid, and far LOD GLB meshes (194-954 near triangles, 34-72 far triangles) and .model.json descriptions; repaired UTF-8 byte order mark (BOM) corruption in 5 catalogue descriptions (brick_cottage_v2, bakery_and_cafe_v2, small_office_v2, warehouse_v2, night_warehouse_sample) to restore standard JSON parsing; verified across 173 assertions in tests/test_indian_shops.gd.

