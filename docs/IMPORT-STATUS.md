# Import Status for Approved Models

Last updated: December 30, 2026 (night)

## Zone Buildings (handled by model_catalogue.gd)

### Homes (assets/models/owner/homes/)
| Model | Status | Notes |
|-------|--------|-------|
| mid_rise_apartments_v2 | ✅ IMPORTED | v2 approved, v3 redo in progress |
| villa_with_garden_v2 | ✅ IMPORTED | v3 redo being handled by other chat |
| brick_cottage_v2 | ✅ IMPORTED | v3 replaces v2 |
| brick_cottage_v3 | ✅ IMPORTED | replaces v2 |
| bakery_and_cafe_v2 | ✅ IMPORTED | shops |
| bakery_and_cafe_v3 | ✅ IMPORTED | shops, replaces v2 |
| small_office_v2 | ✅ IMPORTED | shops |
| small_office_v3 | ✅ IMPORTED | shops, replaces v2 |
| warehouse_v2 | ✅ IMPORTED | industry |
| warehouse_v3 | ✅ IMPORTED | industry, replaces v2 |
| construction_small_home | ✅ IMPORTED | homes (fixed _s1_ suffix in file names) |
| damaged_home_cottage_sample | ✅ IMPORTED | homes |

### Shops (assets/models/owner/shops/)
| Model | Status | Notes |
|-------|--------|-------|
| shop_front_v3 | ✅ IMPORTED | shops |
| mid_rise_apartments_v2 | N/A | in homes folder |
| w14_six_family_homes | ✅ IMPORTED | 6 variants: colonial, contemporary, craftsman, modern, ranch, victorian |
| r14_bakery_and_cafe_redo | ✅ IMPORTED | shops |
| r15_passenger_station_redo | ⏳ PENDING | handled by other chat |

### Industry (assets/models/owner/industry/)
| Model | Status | Notes |
|-------|--------|-------|
| warehouse_v2 | ✅ IMPORTED | |
| warehouse_v3 | ✅ IMPORTED | |
| wheat_field_v3 | ✅ IMPORTED | farm model |
| winery_v3 | ✅ IMPORTED | civic/agriculture |
| night_warehouse_sample | ✅ IMPORTED | |
| farm_crop_growth | ✅ IMPORTED | |
| industry_workshop_growth | ✅ IMPORTED | |
| v15_nightlife_more | ⏳ PENDING | handled by other chat |
| coal_mine | ⏳ PENDING | handled by other chat |
| flower_farm | ⏳ PENDING | handled by other chat |

### Decorations (assets/models/owner/decorations/)
| Model | Status | Notes |
|-------|--------|-------|
| mine_quarry_pieces_kit | ✅ IMPORTED | |
| yard_pieces_kit | ✅ IMPORTED | |
| water_sewage_pieces_kit | ✅ IMPORTED | |
| job4_benches | ⏳ PENDING | handled by other chat |

## Other Approved Models (not in model_catalogue - handled by code)

### Bridges (assets/models/)
| Model | Status | Notes |
|-------|--------|-------|
| b17_bridges | ✅ IMPORTED | full sets: cable-stayed, cantilever, causeway (GLB models integrated in game) |
| cable_stayed_bridge_v2 | ✅ IMPORTED | GLB files ready (uses b17_bridges cable_stayed parts) |
| stone_arch_bridge_v2 | ✅ IMPORTED | GLB models integrated in game (stone, arch bridge styles) |
| viaduct_v2 | ✅ IMPORTED | GLB models integrated in game (viaduct bridge style) |

### Textures
| Model | Status | Notes |
|-------|--------|-------|
| wooden_shingle_roof_v1 | ✅ IMPORTED | assets/textures/ |
| slate_roof_redo | ⏳ PENDING | handled by other chat |
| green_planted_roof_v1 | ⏳ PENDING | handled by other chat |
| timber_board_wall_v1 | ⏳ PENDING | handled by other chat |

### Icons
| Model | Status | Notes |
|-------|--------|-------|
| X4B_side_menu_3d_icons | ✅ IMPORTED | assets/icons/menu_x4b/ |

### Documentation
| Item | Status | Notes |
|------|--------|-------|
| STYLE_GUIDE | ✅ IMPORTED | docs/style-guide/ |

## MISSING FROM RESULTS ZIP
These models were approved but NOT found in the Results folder:
- freight_port_cranes_kit
- food_processing_v2_oilmill

## PENDING (handled by other chat)
| Model | Handler | Notes |
|-------|---------|-------|
| b2_modern_downtown | other chat | towers |
| b2_downtown | other chat | towers |
| b6_places_of_worship | other chat | civic |
| b7_sports_grounds | other chat | sports |
| softball_ground_v1 | other chat | sports |
| b11_schools | other chat | education |
| cruise_terminal | other chat | transport |
| grand_passenger_station | other chat | transport |
| r11_cemeteries_redo | other chat | civic |
| wind_turbine | other chat | energy |
| power_stations_x2_v3 | other chat | energy |
| x6_hydro_and_solar | other chat | energy |
| w12_farm_buildings | other chat | farm |
| w13_dairy_orchard_vineyard | other chat | farm |
| x8_future_buildings | other chat | future |
| data_center_campus | other chat | commercial |
| electric_charging_hub | other chat | transport |
| mid_rise_apartments_v3_redo | other chat | homes |
| x7_vehicles_lorries_machines | other chat | vehicles (merge from ag/approved-vehicles) |

## Summary
- **Zone buildings imported**: ~25 models (homes, shops, industry)
- **Decorations imported**: 3 kits
- **Bridges imported**: 4 bridge types (GLB models integrated in game rendering)
- **Textures imported**: 3 textures
- **Icons imported**: 1 set
- **Style guide**: 1 copy

## Current State
- ✅ All 80 zone building models pass validation (0 refused)
- ✅ construction_small_home model file names fixed (removed _s1_ suffix)
- ✅ Bridge GLB models imported and available at assets/models/b17_bridges/, assets/models/cable_stayed_bridge_v2/, assets/models/stone_arch_bridge_v2/, assets/models/viaduct_v2/
- ✅ Bridge GLB models integrated into game rendering via new BridgeModels class (game/bridge_models.gd) and modified _emit_bridge_style in road_mesh_builder.gd
- ✅ w14_six_family_homes (6 variants) and r14_bakery_and_cafe_redo imported from Results folder