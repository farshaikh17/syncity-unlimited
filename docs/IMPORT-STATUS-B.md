# Import Status - Batch B

Tracking import of approved models from docs/APPROVED-MODELS.md (origin/main branch)

## Downtown Towers (b2_modern_downtown) - COMPLETED ✅
- dt_01_apex_spire - imported (GLB files present, .model.json preserved - zone building)
- dt_02_meridian_bank - imported
- dt_03_horizon_plaza - imported
- dt_04_cobalt_exchange - imported
- dt_05_solstice_residences - imported
- dt_06_vertex_tech - ⏳ INCOMPLETE (only has far.glb, missing near/mid; .model.json deleted)
- dt_07_beacon_media - imported
- dt_08_granite_chambers - imported
- dt_09_prisma_square - imported
- dt_10_citadel_north - ⏳ INCOMPLETE (has mid/far, missing near; .model.json deleted)

## Sports (b7_sports_grounds sets 1 & 2, softball ground v1) - COMPLETED ✅
- b7_athletics_track - imported (GLB in parks/, .model.json deleted - non-zone)
- b7_baseball_field - imported
- b7_basketball_court - imported
- b7_cricket_ground - imported
- b7_football_ground - imported
- b7_swimming_pool - imported
- b7_tennis_court - imported
- b7_volleyball_court - imported
- softball_ground_v1 - imported

## Places of Worship (b6) - COMPLETED ✅
- b6_buddhist_temple - imported (GLB in civic/, .model.json deleted - non-zone)
- b6_cathedral - imported
- b6_church - imported
- b6_gurdwara - imported
- b6_hindu_temple - imported
- b6_jain_temple - imported
- b6_meditation_garden - imported
- b6_mosque - imported
- b6_synagogue - imported

## Schools (B11) - COMPLETED ✅
- high_school_l1 - imported (GLB in services/, .model.json deleted - non-zone)
- primary_school_l1 - imported
- university_campus_l1 - imported

## Job4 Benches - COMPLETED ✅
- w19_park_benches - imported (GLB in parks/, .model.json deleted - non-zone)

## Cemeteries Redo (R11) - COMPLETED ✅
- cem_01_classic_lawn_redo - imported (GLB in parks/, .model.json deleted - non-zone)
- cem_02_victorian_garden_redo - imported
- cem_03_memorial_park_redo - imported
- cem_04_columbarium_wall_redo - imported
- cem_05_forest_burial_redo - imported
- cem_06_modern_chapel_redo - imported

## Nightlife (V15/G6_more_choices) - COMPLETED ✅
- nl_01_jazz_club - imported (GLB in services/, .model.json deleted - non-zone)
- nl_02_rooftop_lounge - imported
- nl_03_live_music_hall - imported
- nl_04_night_club - imported
- nl_05_retro_arcade - imported
- nl_06_cocktail_bar - imported

## Passenger Station to Grand Station (R15 redo / B16_rail_l3) - COMPLETED ✅
- b16_rail_l3_grand_station - imported (GLB in services/, .model.json deleted - non-zone)

## Ferry to Cruise Terminal (B16_ferry_l3) - COMPLETED ✅
- b16_ferry_l3_cruise_port - imported

## Wind Turbine - COMPLETED ✅
- wind_turbine - imported (GLB in services/, .model.json deleted - non-zone)

## Power Stations v3 (coal, oil, gas, nuclear only) - COMPLETED ✅
- g2_coal_power_station - imported (GLB in services/, .model.json deleted - non-zone)
- g2_gas_power_station - imported
- g2_oil_power_station - imported
- b12_nuclear_power_station - imported

## Data Center Campus (SC57, SC86) - COMPLETED ✅
- sc57_data_center_campus - imported (GLB in services/, .model.json deleted - non-zone)
- sc86_data_center_campus - imported

## EV Supercharging Hub (SC64) - COMPLETED ✅
- sc64_ev_supercharging_hub - imported

## Coal Mine - COMPLETED ✅
- utility_coal_mine - renamed to coal_mine (GLB in industry/, .model.json deleted - non-zone)

## Flower Farm - COMPLETED ✅
- farm_flower_farm - imported (GLB in industry/, .model.json deleted - non-zone)

## Farm Buildings (W12) - COMPLETED ✅
- w12_farm_barn - imported (GLB in industry/, .model.json deleted - non-zone)
- w12_farm_house - imported
- w12_farm_sheds - imported
- w12_farm_silo - imported

## Dairy/Orchard/Vineyard (W13) - COMPLETED ✅
- w13_dairy_farm - imported (GLB in industry/, .model.json deleted - non-zone)
- w13_orchard_farm - imported
- w13_vineyard_farm - imported

## Future Buildings (X8/R9_redo) - COMPLETED ✅
- future_arcology_spire_redo - imported (GLB in services/, .model.json deleted - non-zone)
- future_biodome_lab_redo - imported
- future_quantum_nexus_redo - imported
- future_skyport_hub_redo - imported

---

**Legend:**
- ✅ = Completed and committed
- 🔄 = In progress
- ⏳ = Pending/Incomplete
- ❌ = Failed/Blocked

**Notes:**
- All sports grounds, places of worship, schools, nightlife, stations, data centers, EV hub, cemeteries, benches, future buildings, and farm models are non-zone buildings
- .model.json files deleted from non-zone building folders (civic, parks, services, industry)
- dt_06_vertex_tech and dt_10_citadel_north are incomplete (missing near GLB files) - .model.json files deleted pending regeneration
- Def_ids added to data/services.json for: nightlife (nl_*), schools (high_school_l1, primary_school_l1, university_campus_l1), places of worship (b6_*), data centers (sc57_*, sc86_*), EV hub (sc64_*), future buildings (future_*), benches (w19_park_benches), cemeteries (cem_*), flower farm, farm buildings (w12_*, w13_*), stations (b16_*)
- Def_ids added to data/utilities.json for: wind_turbine, coal_mine, power stations (g2_*, b12_nuclear_power_station)
- Coal mine GLB files renamed from utility_coal_mine_* to coal_mine_* to match existing entry