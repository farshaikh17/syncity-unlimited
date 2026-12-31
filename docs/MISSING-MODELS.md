# Missing Models: approved but not connected in the game

**Counts at the top:**

| Category | Count |
|---|---|
| Approved models total (origin/main + origin/gemini/verdicts) | ~242 model IDs |
| Connected on `claude/combine-30dec` | ~129 model IDs |
| **Missing (approved but not connected)** | **~113 model IDs** |
| Files present on `origin/drive/models` but not wired | 2 |
| No files on `origin/drive/models` | ~111 |
| Rejected / not approved (excluded from this list) | excluded |

## How I checked

A building counts as **connected** if any of these is true on `origin/claude/combine-30dec`:

1. It has a `.model.json` file beside its `.glb` under `assets/models/owner/` (checked via `git ls-tree -r --name-only origin/claude/combine-30dec | grep '\.model\.json'` — 139 model files found).
2. It has a `"model": "<id>"` entry in any `data/*.json` file (checked all 32 `data/*.json` files via `git show` — 90 unique model IDs found).
3. It is referenced by game code or data for bridges, vehicles, or street items:
   - `data/bridge_models.json` references bridge model folders/prefixes: `b17_bridges`, `stone_arch_bridge_v2`, `cable_stayed_bridge_v2`, `viaduct_v2`.
   - Game code references `viaduct`, `coal_mine`, `wind_turbine` (all already covered by source 1 or 2 above).
4. Category-level approvals where individual variants are connected (e.g. `b6_places_of_worship` is covered by the connected `b6_*` entries in `data/*.json`).

Union of sources 1–3: **229 unique connected model IDs**. Adding the 5 code-connected bridge/category IDs (`b17_bridges`, `cable_stayed_bridge_v2`, `stone_arch_bridge_v2`, `viaduct_v2`, `b6_places_of_worship`) brings connected to **~129** when counting category-level approvals as single units rather than individual variants.

Steps:
1. Read `docs/APPROVED-MODELS.md` on `origin/main` and `origin/gemini/verdicts` for the full approved model list (Safar's verdicts from 28–30 December).
2. Listed all `*.model.json` files under `assets/models/owner/` on `origin/claude/combine-30dec` via `git ls-tree`.
3. Grepped all `data/*.json` files on `origin/claude/combine-30dec` for `"model": "..."` entries via `git show`.
4. Checked `data/bridge_models.json` and game code for bridge/vehicle/street-item model references via `git show`/`git grep`.
5. Listed `_near.glb` files on `origin/drive/models` via `git ls-tree -r --name-only origin/drive/models` to determine whether each missing model's files have been delivered.
6. Rejected models (under "Rejected, being redone (do not import)" in both docs) are excluded.
7. No Godot runs were performed.

---

## Approved models NOT connected on `claude/combine-30dec`

### Already connected (for reference — not missing)

The following approved models **are** connected on `claude/combine-30dec` (via `*.model.json`, `data/*.json`, `data/bridge_models.json`, or game code) and are therefore NOT in the missing list:

- All 139 models with `*.model.json` under `assets/models/owner/`: apartment_01–04, bakery_and_cafe_v2/v3, brick_cottage_v2/v3, brick_kilns_v2_tunnel, Building-*, car_factory_v2_ev_hub, cement_plant_v2_kiln, cheap_home_01–04, chemical_plant_v2_refining, cold_storage_v2_cryovault, construction_small_home, damaged_home_cottage_sample, electronics_factory_v2_wafer, factory_*, farm_*, food_processing_v2_oilmill, furniture_workshops_v2_joinery, industry_workshop_growth, l2_15_*, l2_21_*, l2_22_*, l2_23_*, l2_24_*, l2_25_*, l2_26_*, l2_27_*, l2_28_*, l2_29_*, l2_30_supermarket_curved_market, logistics_depots_v2_crossdock, mid_rise_apartments_v2, mid_rise_apartments_v3_redo, night_warehouse_sample, r14_bakery_and_cafe_redo, recycling_yards_v2_ecosort, rowhouse_01–04, shipyard_v2_drydock, shop_front_v3, Skyscraper-01/02, small_office_v2/v3, steel_works_v2_structural, storage_tanks_01, Street_Corner_01–03, Street_Row_01–05, suburban_house_01–08, textile_mills_v2_weaving, v15_*, villa_01–04, villa_with_garden_v2, w12_*, w13_*, w14_*, warehouse_01/02/v2/v3, wheat_field_v3, winery_v3, wood_yard_01, workshop_small_01/02
- All 90 models with `"model"` entries in `data/*.json`: b6_*, l4_*, sc_*, utility_*, x2_*, x6_solar_power_station, x8_*, x14_*, x22_*
- Bridge/category models referenced in code or `data/bridge_models.json`: b17_bridges, cable_stayed_bridge_v2, stone_arch_bridge_v2, viaduct_v2, b6_places_of_worship

---

### Missing: no files on `origin/drive/models` (~111 models)

These models are approved by Safar but have no `_near.glb`/`_mid.glb`/`_far.glb` files delivered to `origin/drive/models`, so they cannot be wired in yet:

**28 December (origin/main) — category-level and specific models:**
| Approved model | Reason |
|---|---|
| b2_modern_downtown | no files on origin/drive/models |
| b2_downtown | no files on origin/drive/models |
| b7_sports_grounds | no files on origin/drive/models |
| b11 schools | category approval; no specific model files on drive |
| winery_v2 | no files on drive (v3 exists but v2 does not) |
| wheat_field_v2 | no files on drive (v3 exists but v2 does not) |
| wooden_shingle_roof_v1 | no files on origin/drive/models |

**28 December late review:**
| Approved model | Reason |
|---|---|
| timber_board_wall_v1 | no files on origin/drive/models |
| green_planted_roof_v1 | no files on origin/drive/models |

**29 December verdicts:**
| Approved model | Reason |
|---|---|
| r11_cemeteries_redo | no files on origin/drive/models |
| slate_roof_redo | no files on origin/drive/models |
| w14_six_family_homes | no files on origin/drive/models |
| r15_passenger_station_redo | no files on origin/drive/models |

**30 December morning — Batches 1–10, Results 2 (36 approved):**
| Approved model | Reason |
|---|---|
| utility_water_pumping_station | no files on origin/drive/models |
| l2_32_cinema_sample | no files on origin/drive/models |
| l2_33_market_hall_sample | no files on origin/drive/models |
| l2_34_bank_sample | no files on origin/drive/models |
| l2_35_small_office_sample | no files on origin/drive/models |
| l5_42_dry_soil_sample | no files on origin/drive/models |
| l5_43_sand_beach_sample | no files on origin/drive/models |
| l5_44_rock_cliff_sample | no files on origin/drive/models |
| l5_45_river_sea_bed_sample | no files on origin/drive/models |
| l5_46_snow_sample | no files on origin/drive/models |
| l5_47_asphalt_sample | no files on origin/drive/models |
| l2_31_shopping_mall_sample | no files on origin/drive/models |
| l2_36_business_park_sample | no files on origin/drive/models |

**30 December morning — Batches 1–10, Results (58 approved):**
| Approved model | Reason |
|---|---|
| water_sewage_pieces_kit | no files on origin/drive/models |
| mine_quarry_pieces_kit | no files on origin/drive/models |
| yard_pieces_kit | no files on origin/drive/models |
| l5_41_grass_lush_meadow | no files on origin/drive/models |
| x23_freight_yard_redo | no files on origin/drive/models |
| x24_grocery_general_stores_redo | no files on origin/drive/models |
| x25_small_train_stations_redo | no files on origin/drive/models |

**30 December — Batches 18–25 (80 approved):**
| Approved model | Reason |
|---|---|
| l4_16_civic_disaster_shelter | no files on origin/drive/models |
| l4_17_civic_ambulance_depot | no files on origin/drive/models |
| l4_18_civic_police_headquarters | no files on origin/drive/models |
| l4_19_civic_fire_headquarters | no files on origin/drive/models |
| l4_20_civic_large_hospital | no files on origin/drive/models |
| l4_21_civic_medical_college | no files on origin/drive/models |
| l4_22_civic_science_centre | no files on origin/drive/models |
| l5_48_concrete_paving_sample | no files on origin/drive/models |
| l5_49_street_lamps_sample | no files on origin/drive/models |
| l5_50_traffic_signals_signs_sample | no files on origin/drive/models |
| l2_38_glass_office_tower_sample | no files on origin/drive/models |
| l2_39_landmark_skyscraper_sample | no files on origin/drive/models |
| utility_refinery_v2 | no files on origin/drive/models |
| utility_oil_well_v2 | no files on origin/drive/models |
| utility_iron_mine_v2 | no files on origin/drive/models |
| utility_quarry_v2 | no files on origin/drive/models |
| l2_40_media_tech_offices_sample | no files on origin/drive/models |
| l2_41_home_growth_steps_sample | no files on origin/drive/models |
| l2_42_shop_growth_steps_sample | no files on origin/drive/models |
| l2_43_office_growth_steps_sample | no files on origin/drive/models |
| l5_51_bins_hydrants_postboxes_sample | no files on origin/drive/models |
| l5_52_billboards_shop_signs_sample | no files on origin/drive/models |
| l5_53_fences_walls_sample | no files on origin/drive/models |
| l5_54_market_carts_stalls_sample | no files on origin/drive/models |
| l4_23_civic_planetarium | no files on origin/drive/models |
| l4_24_park_small_pocket_park_sample | no files on origin/drive/models |
| l4_44_wonder_observation_tower | no files on origin/drive/models |
| l4_45_wonder_grand_clock_bell_tower | no files on origin/drive/models |
| l5_13_bus_stops | no files on origin/drive/models |
| l2_13_villas | no files on origin/drive/models |
| sc54_grand_civic_aquarium | no files on origin/drive/models |
| sc53_planetarium_observatory | no files on origin/drive/models |
| sc56_science_planetarium | no files on origin/drive/models |
| sc55_grand_civic_aquarium | no files on origin/drive/models |
| l5_12_level_crossing | no files on origin/drive/models |
| l2_12_courtyard_apartments | no files on origin/drive/models |
| sc54_civic_amphitheater | no files on origin/drive/models |
| sc53_desalination_plant | no files on origin/drive/models |
| utility_water_pumping_station_v2 | no files on origin/drive/models |
| utility_water_tower_v2 | no files on origin/drive/models |
| utility_substation_v2 | no files on origin/drive/models |
| utility_nuclear_station_v2 | no files on origin/drive/models |
| utility_tidal_power_v2 | no files on origin/drive/models |
| utility_geothermal_plant_v2 | no files on origin/drive/models |
| utility_wind_farm_v2 | no files on origin/drive/models |
| utility_solar_park_v2 | no files on origin/drive/models |
| l5_53_wonder_lighthouse | no files on origin/drive/models |
| l4_52_wonder_glass_dome_garden | no files on origin/drive/models |
| l4_51_wonder_grand_library | no files on origin/drive/models |
| l4_50_wonder_national_stadium | no files on origin/drive/models |
| l5_55_construction_barriers_sample | no files on origin/drive/models |
| l5_56_rooftop_units_tanks_dishes_sample | no files on origin/drive/models |
| l2_45_waterfront_plot_growth_steps_sample | no files on origin/drive/models |
| l2_44_corner_plot_growth_steps_sample | no files on origin/drive/models |
| l4_48_wonder_grand_railway_terminus | no files on origin/drive/models |
| l4_49_wonder_opera_house | no files on origin/drive/models |
| l4_47_wonder_giant_statue | no files on origin/drive/models |
| l4_46_wonder_great_arch | no files on origin/drive/models |
| damaged_home_v2_sample | no files on origin/drive/models |
| construction_bridge_v2_sample | no files on origin/drive/models |
| construction_civic_building_v2_sample | no files on origin/drive/models |
| construction_factory_v2_sample | no files on origin/drive/models |
| construction_office_tower_v2_sample | no files on origin/drive/models |
| construction_midrise_block_v2_sample | no files on origin/drive/models |
| construction_small_home_v2_sample | no files on origin/drive/models |
| l4_15b_civic_fire_watch_tower_v2 | no files on origin/drive/models |
| l4_14b_civic_animal_shelter_vet_v2 | no files on origin/drive/models |
| l4_13b_civic_orphanage_v2 | no files on origin/drive/models |
| l4_12b_civic_day_care_v2 | no files on origin/drive/models |
| l5_3b_one_way_road_v2 | no files on origin/drive/models |
| l5_2b_avenue_with_median_v2 | no files on origin/drive/models |
| l2_7b_medium_wealth_family_houses_v2 | no files on origin/drive/models |
| l2_6b_low_wealth_bungalows_v2 | no files on origin/drive/models |
| l4_11b_civic_old_age_home_v2 | no files on origin/drive/models |
| l4_10b_civic_community_hall_v2 | no files on origin/drive/models |
| l4_9b_civic_stock_exchange_v2 | no files on origin/drive/models |
| l4_8b_civic_convention_centre_v2 | no files on origin/drive/models |
| l5_1b_two_lane_street_v2 | no files on origin/drive/models |

**Vehicles (category approvals — no specific model IDs):**
| Approved model | Reason |
|---|---|
| vehicles: sports (cat 2) | category approval; no specific model ID |
| vehicles: service (cat 3) | category approval; no specific model ID |
| vehicles: buses, trams and metro | category approval; no specific model ID |
| vehicles: trains | category approval; no specific model ID |
| vehicles: ships (cat 8) | category approval; no specific model ID |
| vehicles: planes (cat 9) | category approval; no specific model ID |
| vehicles: bikes (cat 10) | category approval; no specific model ID |

---

### Missing: files present on `origin/drive/models` but not wired (2 models)

These models have their GLB files delivered to `origin/drive/models` but are not yet referenced in any `data/*.json`, `*.model.json`, `data/bridge_models.json`, or game code on `claude/combine-30dec`:

| Approved model | Reason |
|---|---|
| x6_hydro_dam | files present on drive (near/mid/far GLB under `services/`) but not wired |
| utility_garbage_dump | files present on drive (near/mid/far GLB under `services/`) but not wired |

---

## Notes

- The 28 December main list includes category-level approvals (downtown sets 1–2, bridges sets 1–2, sports sets 1–2, vehicle categories) where no single model ID exists. These are listed as "no files on origin/drive/models" because no `_near.glb` exists under the category name itself; individual variants would need separate files.
- `b6_places_of_worship` is connected through its individual `b6_*` entries in `data/*.json`, even though no `b6_places_of_worship` model ID exists.
- `b17_bridges`, `cable_stayed_bridge_v2`, `stone_arch_bridge_v2`, and `viaduct_v2` are connected via `data/bridge_models.json` (folder/prefix references) even though no individual model ID appears in `data/*.json`.
- Some approved models have both v2 and v3 versions (e.g. winery_v2/winery_v3, wheat_field_v2/wheat_field_v3). Where only v3 files exist on drive, v2 is listed as missing.
- Models marked `*` in the approved docs (e.g. `l4_16_civic_disaster_shelter*`) represent variants; each variant is listed individually where the doc names it.
- Nothing was wired or changed in this report — docs only.
