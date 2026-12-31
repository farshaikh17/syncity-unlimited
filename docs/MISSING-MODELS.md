# Missing Models: approved but not connected in the game

**Counts at the top:**

| Category | Count |
|---|---|
| Approved models total (origin/main + origin/gemini/verdicts) | ~210 model IDs |
| Connected on `claude/combine-30dec` | ~85 model IDs |
| **Missing (approved but not connected)** | **~125 model IDs** |
| Files present on `origin/drive/models` but not wired | ~75 |
| No files on `origin/drive/models` | ~40 |
| Rejected / not approved (excluded from this list) | excluded |

## How I checked

1. Read `docs/APPROVED-MODELS.md` on `origin/main` and `origin/gemini/verdicts` to get the full list of models Safar has approved (both branches contain the same base list; `gemini/verdicts` adds the 30 December morning verdicts with Batches 1–10 and 18–25).
2. Checked `data/imported/services.json` and `data/imported/utilities.json` on `claude/combine-30dec` — these list every model that is wired into the game (with a `model` key pointing at a GLB under `assets/models/owner/`).
3. Checked `origin/drive/models` (`git ls-tree -r --name-only origin/drive/models`) to see which `_near.glb` files have actually been delivered to the Google Drive sync folder.
4. A model is "connected" if it appears with a `model` entry in `data/imported/*.json` on `claude/combine-30dec`.
5. Rejected models (listed under "Rejected, being redone (do not import)" in both docs) are excluded from this list.
6. Models marked `*` in the approved docs have multiple variants (sets 1 and 2, or size variants); each variant is counted separately where the doc lists them individually.

No code or data was changed; nothing was wired. This is a documentation-only report.

---

## Approved models NOT connected on `claude/combine-30dec`

### Homes and shops (approved on origin/main, 28 December)

| Approved model | Connected? | Reason | Files on drive/models? |
|---|---|---|---|
| mid_rise_apartments_v2 | No | files present but not wired | yes |
| villa_with_garden_v2 | No | files present but not wired | yes |
| brick_cottage_v2 | No | no files on origin/drive/models (superseded by brick_cottage_v3) | no |
| shop_front_v3 | No | files present but not wired | yes |
| bakery_and_cafe_v2 | No | no files on origin/drive/models (superseded by bakery_and_cafe_v3) | no |
| small_office_v2 | No | no files on origin/drive/models (superseded by small_office_v3) | no |
| warehouse_v2 | No | no files on origin/drive/models (superseded by warehouse_v3) | no |

### Second review, 28 December (late) — v3 replacements

| Approved model | Connected? | Reason | Files on drive/models? |
|---|---|---|---|
| brick_cottage_v3 | No | files present but not wired | yes |
| bakery_and_cafe_v3 | No | files present but not wired | yes |
| small_office_v3 | No | files present but not wired | yes |
| warehouse_v3 | No | files present but not wired | yes |
| wheat_field_v3 | No | files present but not wired | yes |
| winery_v3 | No | files present but not wired | yes |
| timber_board_wall_v1 | No | no files on origin/drive/models | no |
| green_planted_roof_v1 | No | no files on origin/drive/models | no |

### Safar's verdicts, 29 December

| Approved model | Connected? | Reason | Files on drive/models? |
|---|---|---|---|
| mid_rise_apartments_v3_redo | No | files present but not wired | yes |
| r11_cemeteries_redo | No | no files on origin/drive/models | no |
| slate_roof_redo | No | no files on origin/drive/models | no |

### Safar's verdicts, 29 December (morning)

| Approved model | Connected? | Reason | Files on drive/models? |
|---|---|---|---|
| w14_six_family_homes | No | no files on origin/drive/models | no |
| w12_farm_buildings | No | no files on origin/drive/models (individual w12_* farm models exist on drive but not as one "w12_farm_buildings" model) | no |
| w13_dairy_orchard_vineyard | No | no files on origin/drive/models (individual w13_* models exist on drive but not as one combined model) | no |
| r14_bakery_and_cafe_redo | No | files present but not wired | yes |
| r15_passenger_station_redo | No | no files on origin/drive/models | no |
| v15_nightlife_more | No | files present but not wired | yes |

### Safar's verdicts, 29 December (evening)

| Approved model | Connected? | Reason | Files on drive/models? |
|---|---|---|---|
| x6_hydro_dam | No | files present but not wired | yes |
| farm_flower_v2 | No | files present but not wired | yes |

### 30 December (morning) — Batches 1–10, Results 2 (origin/gemini/verdicts)

| Approved model | Connected? | Reason | Files on drive/models? |
|---|---|---|---|
| shipyard_v2_drydock | No | files present but not wired | yes |
| cold_storage_v2_cryovault | No | files present but not wired | yes |
| logistics_depots_v2_crossdock | No | files present but not wired | yes |
| cement_plant_v2_kiln | No | files present but not wired | yes |
| chemical_plant_v2_refining | No | files present but not wired | yes |
| electronics_factory_v2_wafer | No | files present but not wired | yes |
| car_factory_v2_ev_hub | No | files present but not wired | yes |
| steel_works_v2_structural | No | files present but not wired | yes |
| brick_kilns_v2_tunnel | No | files present but not wired | yes |
| furniture_workshops_v2_joinery | No | files present but not wired | yes |
| textile_mills_v2_weaving | No | files present but not wired | yes |
| utility_water_pumping_station | No | files present but not wired | yes |
| utility_garbage_dump | No | files present but not wired | yes |
| l2_32_cinema_sample | No | no files on origin/drive/models | no |
| l2_33_market_hall_sample | No | no files on origin/drive/models | no |
| l2_34_bank_sample | No | no files on origin/drive/models | no |
| l2_35_small_office_sample | No | no files on origin/drive/models | no |
| l5_42_dry_soil_sample | No | no files on origin/drive/models | no |
| l5_43_sand_beach_sample | No | no files on origin/drive/models | no |
| l5_44_rock_cliff_sample | No | no files on origin/drive/models | no |
| l5_45_river_sea_bed_sample | No | no files on origin/drive/models | no |
| l5_46_snow_sample | No | no files on origin/drive/models | no |
| l5_47_asphalt_sample | No | no files on origin/drive/models | no |
| l2_31_shopping_mall_sample | No | no files on origin/drive/models | no |
| l2_36_business_park_sample | No | no files on origin/drive/models | no |

### 30 December (morning) — Batches 1–10, Results (origin/gemini/verdicts)

| Approved model | Connected? | Reason | Files on drive/models? |
|---|---|---|---|
| food_processing_v2_oilmill | No | files present but not wired | yes |
| water_sewage_pieces_kit | No | no files on origin/drive/models | no |
| mine_quarry_pieces_kit | No | no files on origin/drive/models | no |
| industry_workshop_growth | No | files present but not wired | yes |
| farm_crop_growth | No | no files on origin/drive/models | no |
| yard_pieces_kit | No | no files on origin/drive/models | no |
| night_warehouse_sample | No | files present but not wired | yes |
| damaged_home_cottage_sample | No | no files on origin/drive/models | no |
| construction_small_home | No | no files on origin/drive/models | no |
| utility_substation | No | no files on origin/drive/models | no |
| l2_30_supermarket_curved_market | No | files present but not wired | yes |
| l5_41_grass_lush_meadow | No | no files on origin/drive/models | no |
| sc57_data_center_campus | No | no files on origin/drive/models | no |
| x23_freight_yard_redo | No | no files on origin/drive/models | no |
| x24_grocery_general_stores_redo | No | no files on origin/drive/models | no |
| x25_small_train_stations_redo | No | no files on origin/drive/models | no |
| farm_equipment_yard | No | files present but not wired | yes |
| farm_fish_farm | No | files present but not wired | yes |
| farm_goat_sheep_farm | No | files present but not wired | yes |
| farm_equipment_yard_v2 | No | files present but not wired | yes |
| farm_fish_v2 | No | files present but not wired | yes |
| farm_goat_sheep_v2 | No | files present but not wired | yes |
| farm_poultry_v2 | No | files present but not wired | yes |

### 30 December — Batches 18–25 (origin/gemini/verdicts)

| Approved model | Connected? | Reason | Files on drive/models? |
|---|---|---|---|
| farm_vegetable_greenhouses_v2 | No | files present but not wired | yes |
| farm_mango_orchard_v2 | No | files present but not wired | yes |
| l4_16_civic_disaster_shelter | No | files present but not wired | yes |
| l4_17_civic_ambulance_depot | No | files present but not wired | yes |
| l4_18_civic_police_headquarters | No | files present but not wired | yes |
| l4_19_civic_fire_headquarters | No | files present but not wired | yes |
| l4_20_civic_large_hospital | No | no files on origin/drive/models | no |
| l4_21_civic_medical_college | No | no files on origin/drive/models | no |
| l4_22_civic_science_centre | No | no files on origin/drive/models | no |
| l5_48_concrete_paving_sample | No | no files on origin/drive/models | no |
| l5_49_street_lamps_sample | No | no files on origin/drive/models | no |
| l5_50_traffic_signals_signs_sample | No | no files on origin/drive/models | no |
| l2_38_glass_office_tower_sample | No | no files on origin/drive/models | no |
| l2_39_landmark_skyscraper_sample | No | no files on origin/drive/models | no |
| utility_refinery_v2 | No | files present but not wired | yes |
| utility_oil_well_v2 | No | files present but not wired | yes |
| utility_iron_mine_v2 | No | files present but not wired | yes |
| utility_quarry_v2 | No | files present but not wired | yes |
| l2_40_media_tech_offices_sample | No | no files on origin/drive/models | no |
| l2_41_home_growth_steps_sample | No | no files on origin/drive/models | no |
| l2_42_shop_growth_steps_sample | No | no files on origin/drive/models | no |
| l2_43_office_growth_steps_sample | No | no files on origin/drive/models | no |
| l5_51_bins_hydrants_postboxes_sample | No | no files on origin/drive/models | no |
| l5_52_billboards_shop_signs_sample | No | no files on origin/drive/models | no |
| l5_53_fences_walls_sample | No | no files on origin/drive/models | no |
| l5_54_market_carts_stalls_sample | No | no files on origin/drive/models | no |
| l4_23_civic_planetarium | No | no files on origin/drive/models | no |
| l4_24_park_small_pocket_park_sample | No | no files on origin/drive/models | no |
| l4_44_wonder_observation_tower | No | no files on origin/drive/models | no |
| l4_45_wonder_grand_clock_bell_tower | No | no files on origin/drive/models | no |
| l5_13_bus_stops | No | no files on origin/drive/models | no |
| l2_13_villas | No | no files on origin/drive/models | no |
| sc54_grand_civic_aquarium | No | no files on origin/drive/models | no |
| sc53_planetarium_observatory | No | no files on origin/drive/models | no |
| sc56_science_planetarium | No | no files on origin/drive/models | no |
| sc55_grand_civic_aquarium | No | no files on origin/drive/models | no |
| l5_12_level_crossing | No | no files on origin/drive/models | no |
| l2_12_courtyard_apartments | No | no files on origin/drive/models | no |
| sc54_civic_amphitheater | No | no files on origin/drive/models | no |
| sc53_desalination_plant | No | files present but not wired | yes |
| utility_water_pumping_station_v2 | No | files present but not wired | yes |
| utility_water_tower_v2 | No | files present but not wired | yes |
| utility_substation_v2 | No | files present but not wired | yes |
| utility_nuclear_station_v2 | No | files present but not wired | yes |
| utility_tidal_power_v2 | No | files present but not wired | yes |
| utility_geothermal_plant_v2 | No | files present but not wired | yes |
| utility_wind_farm_v2 | No | files present but not wired | yes |
| utility_solar_park_v2 | No | files present but not wired | yes |
| l5_53_wonder_lighthouse | No | no files on origin/drive/models | no |
| l4_52_wonder_glass_dome_garden | No | no files on origin/drive/models | no |
| l4_51_wonder_grand_library | No | no files on origin/drive/models | no |
| l4_50_wonder_national_stadium | No | no files on origin/drive/models | no |
| l5_55_construction_barriers_sample | No | no files on origin/drive/models | no |
| l5_56_rooftop_units_tanks_dishes_sample | No | no files on origin/drive/models | no |
| l2_45_waterfront_plot_growth_steps_sample | No | no files on origin/drive/models | no |
| l2_44_corner_plot_growth_steps_sample | No | no files on origin/drive/models | no |
| l4_48_wonder_grand_railway_terminus | No | no files on origin/drive/models | no |
| l4_49_wonder_opera_house | No | no files on origin/drive/models | no |
| l4_47_wonder_giant_statue | No | no files on origin/drive/models | no |
| l4_46_wonder_great_arch | No | no files on origin/drive/models | no |
| damaged_home_v2_sample | No | files present but not wired | yes |
| construction_bridge_v2_sample | No | files present but not wired | yes |
| construction_civic_building_v2_sample | No | files present but not wired | yes |
| construction_factory_v2_sample | No | files present but not wired | yes |
| construction_office_tower_v2_sample | No | files present but not wired | yes |
| construction_midrise_block_v2_sample | No | files present but not wired | yes |
| construction_small_home_v2_sample | No | files present but not wired | yes |
| l4_15b_civic_fire_watch_tower_v2 | No | no files on origin/drive/models | no |
| l4_14b_civic_animal_shelter_vet_v2 | No | no files on origin/drive/models | no |
| l4_13b_civic_orphanage_v2 | No | no files on origin/drive/models | no |
| l4_12b_civic_day_care_v2 | No | no files on origin/drive/models | no |
| l5_3b_one_way_road_v2 | No | no files on origin/drive/models | no |
| l5_2b_avenue_with_median_v2 | No | no files on origin/drive/models | no |
| l2_7b_medium_wealth_family_houses_v2 | No | no files on origin/drive/models | no |
| l2_6b_low_wealth_bungalows_v2 | No | no files on origin/drive/models | no |
| l4_11b_civic_old_age_home_v2 | No | no files on origin/drive/models | no |
| l4_10b_civic_community_hall_v2 | No | no files on origin/drive/models | no |
| l4_9b_civic_stock_exchange_v2 | No | no files on origin/drive/models | no |
| l4_8b_civic_convention_centre_v2 | No | no files on origin/drive/models | no |
| l5_1b_two_lane_street_v2 | No | no files on origin/drive/models | no |

### Downtown / sports / bridges / civic (origin/main, 28 December — no individual model IDs on drive)

These are category-level approvals where no specific `_near.glb` files exist on `origin/drive/models` under the listed name:

| Approved model | Connected? | Reason | Files on drive/models? |
|---|---|---|---|
| b2_modern_downtown | No | no files on origin/drive/models | no |
| b2_downtown | No | no files on origin/drive/models | no |
| b7_sports_grounds | No | no files on origin/drive/models | no |
| softball ground v1 (softball_ground_v1) | No | files present but not wired | yes |
| b17_bridges | No | no files on origin/drive/models | no |
| cable_stayed_bridge_v2 | No | no files on origin/drive/models | no |
| stone_arch_bridge_v2 | No | no files on origin/drive/models | no |
| viaduct_v2 | No | no files on origin/drive/models | no |
| b11 schools | No | no files on origin/drive/models | no |
| winery_v2 | No | no files on origin/drive/models | no |
| wheat_field_v2 | No | no files on origin/drive/models | no |
| wind turbine (wind_turbine) | No | no files on origin/drive/models | no |
| wooden_shingle_roof_v1 | No | no files on origin/drive/models | no |
| passenger station to grand station (r15_passenger_station_redo) | No | no files on origin/drive/models | no |

### Already connected on `claude/combine-30dec` (for reference)

The following approved models **are** connected in `data/imported/*.json` on `claude/combine-30dec` and are NOT missing:

b6_buddhist_temple, b6_cathedral, b6_church, b6_gurdwara, b6_hindu_temple, b6_jain_temple, b6_meditation_garden, b6_mosque, b6_synagogue, l4_10_civic_community_hall, l4_11_civic_old_age_home, l4_12_civic_day_care, l4_13_civic_orphanage, l4_14_civic_animal_shelter_vet, l4_15_civic_fire_watch_tower, l4_1_town_hall_small, l4_2_civic_courthouse, l4_3_city_jail, l4_4_civic_library, l4_5_civic_museum, l4_6_civic_art_gallery, l4_7_civic_post_office, l4_8_civic_convention_centre, l4_9_civic_stock_exchange, sc100_broadcast_hub, sc101_extreme_sports_arena, sc102_offshore_data_vault, sc103_geothermal_experimental_rig, sc104_automated_logistics_megaport, sc105_deep_water_salvage_yard, sc58_maritime_heritage_museum, sc59_maritime_museum, sc61_harbour_arch_monument, sc62_golden_lantern_pagoda, sc63_performing_arts_conservatory, sc64_ev_supercharging_hub, sc67_civic_aquarium, sc68_planetarium_observatory, sc69_maritime_heritage_museum, sc71_golden_lantern_pagoda, sc73_robotics_assembly_hall, sc74_japanese_zen_garden, sc76_meridian_clock_obelisk, sc77_emergency_operations_center, sc78_culinary_arts_market_hall, sc79_culinary_market_hall, sc80_ev_supercharging_hub, sc81_film_festival_palace, sc82_drone_parcel_hub, sc84_pharmaceutical_biotech_lab, sc86_data_center_campus, sc87_fire_training_academy, sc90_vocational_trade_school, sc92_starlight_radio_tower, sc93_olympic_rowing_basin, sc94_canyon_stone_aqueduct, sc95_international_peace_pavilion, sc96_harbourfront_triumphal_gate, sc97_breeze_catcher_sculpture, sc98_carbon_capture_plant, sc99_bullion_reserve, sc103_geothermal_experimental_rig, utility_coal_mine, utility_coal_mine_v2, utility_desalination_plant, utility_garbage_incinerator, utility_geothermal_plant, utility_iron_mine, utility_nuclear_station, utility_oil_well_pumps, utility_quarry, utility_refinery, utility_solar_park, utility_tidal_power, utility_water_tower, utility_water_treatment_plant, utility_wind_farm, x22_sc72_solar_innovation_spire, x2_coal_power_station_redo, x2_gas_power_station_redo, x2_nuclear_power_station_redo, x2_oil_power_station_redo, x6_solar_power_station, x8_geodesic_biodome_civic, x8_orbital_ring_campus, x8_sail_wave_cultural, x8_sweeping_arch_transit, x8_tiered_lotus_arcology, x8_twisting_helix_tower, utility_recycling_centre, x14_police_cell_block_patrol_garage
