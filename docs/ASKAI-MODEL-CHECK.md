# Approved models check

Compared: `docs/APPROVED-MODELS.md` on `main` against `assets/models/owner` on `claude/playtest` (commit 1fe3b5e).

## How this was matched
The approved list uses Drive names (for example `mid_rise_apartments_v2`). The owner folder uses game file names (for example `apartment_01_near.glb`, `warehouse_01`). A model counts as present only if its approved name appears in a file name. Files in the owner folder do not carry the Drive names or version numbers, so a name match is not possible for most items. A human needs to map them. Nothing here is a judgement of how anything looks.

## Result
None of the approved names below appears as a file name in `assets/models/owner` (subfolders advisers, decorations, homes, houses, industry, parks, services, street_buildings, street_items, towers, trees, vehicles). They are listed as not found by name.

### Not found by name
- Homes and shops: mid_rise_apartments_v2, mid_rise_apartments_v3_redo, villa_with_garden_v2, brick_cottage_v3, shop_front_v3, bakery_and_cafe_v3, r14_bakery_and_cafe_redo, small_office_v3, warehouse_v3, w14_six_family_homes
- Downtown: b2_modern_downtown, b2_downtown
- Sports: b7_sports_grounds, softball ground v1
- Bridges: b17_bridges, cable_stayed_bridge_v2, stone_arch_bridge_v2, viaduct_v2
- Civic and other: b6_places_of_worship, b11 schools, winery_v3, wheat_field_v3, job4 benches, wind turbine, r11_cemeteries_redo, slate_roof_redo
- Transport: ferry to cruise terminal, r15_passenger_station_redo (grand station), vehicles (sports cat 2, service cat 3, trams and metro, ships cat 8, planes cat 9)
- Farm and energy: w12_farm_buildings, w13_dairy_orchard_vineyard, x2_power_stations_v3_redo (coal, oil, gas, nuclear), x6_* hydro and solar redo, flower farm, coal mine
- Other approved: v15_nightlife_more, x7_* vans, lorries and machines, x8_* future buildings, data center campus (SC-86), electric car charging hub (SC-64), X4B_side_menu_3d_icons
- Textures: wooden_shingle_roof_v1, timber_board_wall_v1, green_planted_roof_v1

### Possible same-family files that exist (unconfirmed, name does not match)
- industry: warehouse_01, warehouse_02, coal_mine_01, farm_barn_01, farm_greenhouse_01, farm_house_01, farm_field_wheat
- decorations and street_items: bench_01, bench_02, bench
- vehicles: Bus, SchoolBus, Taxi, Train, Bicycle, Ambulance
- homes: apartment_01 to 04, villa_01 to 04, cheap_home_01 to 04, rowhouse_01 to 04

Whether these are the approved versions cannot be told from file names.

## Coverage
All twelve subfolders were listed. Names were searched in full for houses, services, street_buildings and towers. Nothing was opened beyond one model.json. Nothing was modified in the game.
