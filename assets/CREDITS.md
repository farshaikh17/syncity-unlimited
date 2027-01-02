# Asset Credits

All 3D models in `assets/models/` are **original low-poly architectural meshes** created specifically for **Syncity Unlimited** and dedicated to the public domain under **CC0 1.0 Universal (CC0 1.0)**.

No assets, textures, meshes, or formats were copied from EA, Maxis, Paradox, or any commercial game.

| File | Description | Author | License |
| --- | --- | --- | --- |
| `assets/models/res_cottage.glb` | Low-density T1 residential cottage (gable roof, chimney, porch) | Syncity Unlimited | CC0 1.0 |
| `assets/models/res_suburban.glb` | Low-density T2 residential house (hip roof, garage wing, chimney) | Syncity Unlimited | CC0 1.0 |
| `assets/models/res_villa.glb` | Low-density T3 residential villa (stepped terrace, balcony) | Syncity Unlimited | CC0 1.0 |
| `assets/models/res_mid.glb` | Medium-density residential apartment block (cornice, penthouse, HVAC) | Syncity Unlimited | CC0 1.0 |
| `assets/models/res_high.glb` | High-density residential tower (podium, pilasters, crown, spire) | Syncity Unlimited | CC0 1.0 |
| `assets/models/com_low.glb` | Low-density commercial storefront (awning canopy, parapet sign) | Syncity Unlimited | CC0 1.0 |
| `assets/models/com_mid.glb` | Medium-density commercial office block (curtain wall, penthouse) | Syncity Unlimited | CC0 1.0 |
| `assets/models/com_high.glb` | High-density corporate skyscraper (tapered tiers, twin spires) | Syncity Unlimited | CC0 1.0 |
| `assets/models/ind_low.glb` | Low-density industrial workshop (sawtooth roof, dock bays, vent) | Syncity Unlimited | CC0 1.0 |
| `assets/models/ind_mid.glb` | Medium-density factory hall (silo, annex, dual smokestacks) | Syncity Unlimited | CC0 1.0 |
| `assets/models/ind_high.glb` | High-density industrial complex (cooling towers, pipe gantry, stacks) | Syncity Unlimited | CC0 1.0 |
| `assets/icon/icon.png`, `assets/icon/icon.ico` | Game icon, drawn in code for this game | Syncity Unlimited | CC0 1.0 |
| `assets/icons/icon_set/` | 100 UI icons in SVG, 24px, 48px, 96px PNG and sheets for tools, menus, maps, roads, transit, and notices | Syncity Unlimited | CC0 1.0 |
| `assets/cards/*.png` | Pictures for the build menu, drawn from the game's own models by `tools/make_card_pictures.gd`; road cards use actual road meshes via `tools/make_road_card_pictures.gd`, transit and additional utility/landmark cards via `tools/make_transit_card_pictures.gd` | Syncity Unlimited | CC0 1.0 |
| `assets/showcase/title.city` | The city behind the main menu, built with the game itself | Syncity Unlimited | CC0 1.0 |
| `assets/showcase/sample_*.city` | Sample cities for every map type and Mumbai, built through the game command bus by `tools/sample_city.gd` | Syncity Unlimited | CC0 1.0 |
| `assets/showcase/grown_*.city` | Sample cities grown by 20 years of automatic play (`tools/long_play.gd`, saved by `tools/save_grown_samples.gd`) | Syncity Unlimited | CC0 1.0 |
| `assets/fonts/Overpass-*.ttf` | Overpass typeface, from github.com/RedHatOfficial/Overpass | Red Hat and the Overpass authors | SIL Open Font License 1.1 (`assets/fonts/OFL.txt`) |

## Original procedural street art

Pedestrian geometry in `game/vehicle_models.gd`, clothing palette in `game/pedestrian_view.gd`, and skin, hair, clothing and shoe shading in `game/shaders/pedestrian.gdshader` are original code-made art, created for Syncity Unlimited (CC0 1.0). No external meshes or textures.
| `game/shaders/road_surface.gdshader`, `game/road_mesh_builder.gd` | Original procedural asphalt wear, concrete joints and gutter grates, 2026-12-23 | Syncity Unlimited | CC0 1.0 |
| `game/shaders/terrain_ground.gdshader`, `game/shaders/water.gdshader`, `game/tree_models.gd` | Original landscape palette and terrain/shore material patterns, 2026-12-23 | Syncity Unlimited | CC0 1.0 |

Original code-made balcony slab, double-sided guard panels and door in `game/buildinggen/building_shapes.gd` (V3-165): Syncity Unlimited, CC0 1.0. No external assets.

## Music

The ten tracks in `assets/music/` are original. `tools/music/compose.py` writes the notes from rules and computes the instruments, so no recording, sample or tune of anyone else is used. Author: Syncity Unlimited. License: CC0 1.0.

## Fonts

The original game lettering was **Overpass** (Regular and SemiBold), in `assets/fonts/` with its licence. Signs that no font of ours covers fall back to the font built into the Godot engine. Godot's own `COPYRIGHT.txt` (checked on its master branch, 22 Dec 2026) lists the fonts it bundles as Open Sans, Noto Sans, Inter, JetBrains Mono and Vazirmatn under the SIL Open Font License 1.1, and DroidSans under Apache-2.0. These licences allow shipping the fonts inside a game. Godot itself is MIT licensed. The game shows Godot's licence text, with those of the parts inside the engine, under Settings, Credits and licences.

## Map data

`assets/maps/mumbai.bin` (the Mumbai map) is made by `tools/maps/make_mumbai.py` from the Copernicus DEM GLO-30. It is free to use, also in a game that is sold, under the [Copernicus WorldDEM-30 licence](https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N19_00_E072_00_DEM/INFO/eula_F.pdf), with these notices (the game shows them when the Mumbai map is picked and on its Credits page):

> produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.

> The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30.

### The real-data regions (Mumbai coast, Mountain valley, Island chain, Desert river, Northern lakes, Tropical delta, High plateau)

Heights are `assets/maps/<region>.bin` (Mumbai uses `mumbai.bin`): `assets/maps/mountain_valley.bin`, `assets/maps/island_chain.bin`, `assets/maps/desert_river.bin`, `assets/maps/northern_lakes.bin`, `assets/maps/tropical_delta.bin`, `assets/maps/high_plateau.bin`, from the **Copernicus DEM GLO-30** (licence and notices above; the tiles used are listed in each `data/regions/<region>.json`). Highways, railways, places and peaks in `data/regions/*.json` are from **OpenStreetMap**, © OpenStreetMap contributors, under the **Open Database Licence (ODbL) 1.0**, https://www.openstreetmap.org/copyright. Both notices are on the game's Credits page (`ui/licences.gd`). The shaded pictures of the region chooser (`assets/regions/`) are drawn from the same heights by `tools/regions/make_pictures.py`.

## Free CC0 PBR Surfaces and Nature Textures (V3-720)

Downloaded 2026-12-23 under **CC0 1.0 Universal** (no sign-up, no payment, commercial use allowed). All textures are capped at <= 1024 px and <= 2 MB per folder. Poly Haven high-poly tree meshes were not bundled because no Blender binary was available to decimate them under 3,000 triangles; bark textures are provided instead. No realistic unbadged CC0 car pack was found, so no cars were added.

| Folder | Asset | Source & Link | Licence | Date |
| --- | --- | --- | --- | --- |
| `assets/textures/asphalt_01/` | Asphalt 033 (1K JPG: color, normal, roughness) (717 KB) | ambientCG (https://ambientcg.com/a/Asphalt033) | CC0 1.0 | 2026-12-23 |
| `assets/textures/asphalt_02/` | Asphalt 031 (1K JPG: color, normal, roughness) (987 KB) | ambientCG (https://ambientcg.com/a/Asphalt031) | CC0 1.0 | 2026-12-23 |
| `assets/textures/concrete_01/` | Concrete 049 (1K JPG: color, normal, roughness) (1019 KB) | ambientCG (https://ambientcg.com/a/Concrete049) | CC0 1.0 | 2026-12-23 |
| `assets/textures/concrete_02/` | Concrete 048 (1K JPG: color, normal, roughness) (551 KB) | ambientCG (https://ambientcg.com/a/Concrete048) | CC0 1.0 | 2026-12-23 |
| `assets/textures/brick_01/` | Bricks 113 A (1K JPG: color, normal, roughness) (595 KB) | ambientCG (https://ambientcg.com/a/Bricks113A) | CC0 1.0 | 2026-12-23 |
| `assets/textures/brick_02/` | Bricks 105 (1K JPG: color, normal, roughness) (289 KB) | ambientCG (https://ambientcg.com/a/Bricks105) | CC0 1.0 | 2026-12-23 |
| `assets/textures/brick_03/` | Bricks 108 A (1K JPG: color, normal, roughness) (587 KB) | ambientCG (https://ambientcg.com/a/Bricks108A) | CC0 1.0 | 2026-12-23 |
| `assets/textures/plaster_01/` | Plaster 001 (1K JPG: color, normal, roughness) (484 KB) | ambientCG (https://ambientcg.com/a/Plaster001) | CC0 1.0 | 2026-12-23 |
| `assets/textures/plaster_02/` | Plaster 007 (1K JPG: color, normal, roughness) (667 KB) | ambientCG (https://ambientcg.com/a/Plaster007) | CC0 1.0 | 2026-12-23 |
| `assets/textures/plaster_03/` | Painted Plaster 017 (1K JPG: color, normal, roughness) (257 KB) | ambientCG (https://ambientcg.com/a/PaintedPlaster017) | CC0 1.0 | 2026-12-23 |
| `assets/textures/gravel_01/` | Gravel 043 (1K JPG: color, normal, roughness) (1027 KB) | ambientCG (https://ambientcg.com/a/Gravel043) | CC0 1.0 | 2026-12-23 |
| `assets/textures/grass_01/` | Grass 005 (1K JPG: color, normal, roughness) (1012 KB) | ambientCG (https://ambientcg.com/a/Grass005) | CC0 1.0 | 2026-12-23 |
| `assets/textures/grass_02/` | Grass 004 (1K JPG: color, normal, roughness) (1162 KB) | ambientCG (https://ambientcg.com/a/Grass004) | CC0 1.0 | 2026-12-23 |
| `assets/textures/soil_01/` | Ground 037 (1K JPG: color, normal, roughness) (1181 KB) | ambientCG (https://ambientcg.com/a/Ground037) | CC0 1.0 | 2026-12-23 |
| `assets/textures/rock_01/` | Rock 064 (1K JPG: color, normal, roughness) (751 KB) | ambientCG (https://ambientcg.com/a/Rock064) | CC0 1.0 | 2026-12-23 |
| `assets/textures/rock_02/`, `assets/textures/snow_01/` | Cliff rock (color, normal) and windswept snow (color), seamless textures l5_44 and l5_46 | Made for this game, supplied and approved by the owner | Own work | 2026-12-31 |
| `assets/textures/sand_01/` | Ground 054 (1K JPG: color, normal, roughness) (736 KB) | ambientCG (https://ambientcg.com/a/Ground054) | CC0 1.0 | 2026-12-23 |
| `assets/textures/bark_01/` | Bark 016 (1K JPG: color, normal, roughness) (870 KB) | ambientCG (https://ambientcg.com/a/Bark016) | CC0 1.0 | 2026-12-23 |
| `assets/textures/bark_02/` | Bark 014 (1K JPG: color, normal, roughness) (829 KB) | ambientCG (https://ambientcg.com/a/Bark014) | CC0 1.0 | 2026-12-23 |
| `assets/textures/tree_bark_ph_01/` | Poly Haven bark_brown_02 (1K JPG: color, normal, roughness) (817 KB) | Poly Haven (https://polyhaven.com/a/bark_brown_02) | CC0 1.0 | 2026-12-23 |
| `assets/textures/tree_bark_ph_02/` | Poly Haven bark_willow (1K JPG: color, normal, roughness) (747 KB) | Poly Haven (https://polyhaven.com/a/bark_willow) | CC0 1.0 | 2026-12-23 |
| `assets/textures/paving_01/` | Paving Stones 153 (1K JPG: color, normal, roughness) (359 KB) | ambientCG (https://ambientcg.com/a/PavingStones153) | CC0 1.0 | 2026-12-23 |
| `assets/textures/paving_02/` | Paving Stones 152 (1K JPG: color, normal, roughness) (626 KB) | ambientCG (https://ambientcg.com/a/PavingStones152) | CC0 1.0 | 2026-12-23 |
| `assets/textures/roof_tiles_01/` | Roofing Tiles 013 A (1K JPG: color, normal, roughness) (317 KB) | ambientCG (https://ambientcg.com/a/RoofingTiles013A) | CC0 1.0 | 2026-12-23 |
| `assets/textures/roof_tiles_02/` | Roofing Tiles 014 A (1K JPG: color, normal, roughness) (377 KB) | ambientCG (https://ambientcg.com/a/RoofingTiles014A) | CC0 1.0 | 2026-12-23 |
| `assets/textures/leaf_cutout_01/` | Leaf Set 010 (cut-out RGBA PNG, <=1024 px) (606 KB) | ambientCG (https://ambientcg.com/a/LeafSet010) | CC0 1.0 | 2026-12-23 |
| `assets/textures/leaf_cutout_02/` | Leaf Set 009 (cut-out RGBA PNG, <=1024 px) (1016 KB) | ambientCG (https://ambientcg.com/a/LeafSet009) | CC0 1.0 | 2026-12-23 |


The buff, red, white and brown apartments and their `_mid` meshes in `assets/models/blender/` are original Syncity Unlimited geometry generated by `tools/blender/make_apartment.py`, released under CC0 1.0. The GLBs contain no external textures. The game uses the credited `brick_02`, `plaster_01`, `concrete_02` and `gravel_01` surface maps above.

Shops and offices made by `tools/blender/make_commercial.py` (V3-812): original geometry, Syncity Unlimited, CC0 1.0. Close and `_mid` files: `assets/models/blender/commercial_shop_brick.glb`, `assets/models/blender/commercial_shop_brick_mid.glb`, `assets/models/blender/commercial_shop_arcade.glb`, `assets/models/blender/commercial_shop_arcade_mid.glb`, `assets/models/blender/commercial_office_stone.glb`, `assets/models/blender/commercial_office_stone_mid.glb`, `assets/models/blender/commercial_office_glass.glb`, `assets/models/blender/commercial_office_glass_mid.glb`, `assets/models/blender/commercial_office_deco.glb`, `assets/models/blender/commercial_office_deco_mid.glb`.

The hatchback, sedan, SUV, estate, pickup, taxi, van and city bus GLBs in `assets/models/blender/vehicles/` were made for Syncity Unlimited with `tools/blender/make_vehicles.py` on 2026-12-24 (CC0 1.0).

`assets/fonts/Figtree.ttf` (with licence `assets/fonts/OFL-figtree.txt`): Figtree variable font, Erik Kennedy / Google Fonts, SIL Open Font License 1.1 (allows commercial distribution with the game), copied from `docs/design/ui2/source/figtree.ttf` on 2026-12-25.

## Quaternius CC0 3D Model Packs (V3-926)

Added 2026-12-26 under **CC0 1.0 Universal** (public domain, commercial use allowed). Each folder includes its original licence file. Textures in `downtown_city/` are capped at <= 1024 px. Total staged size: 44.15 MB.

| Folder | Pack & Contents | Author | Licence | Date |
| --- | --- | --- | --- | --- |
| `assets/models/quaternius/downtown_city/` | Downtown City MegaKit (Standard) — 153 glTF buildings & city props + 29 PNG textures (<=1024 px) (36.29 MB) | Quaternius (https://quaternius.com) | CC0 1.0 (`License_Standard.txt`) | 2026-12-26 |
| `assets/models/quaternius/cars/` | Realistic Car Pack — 7 OBJ vehicles (Cop, NormalCar1/2, SportsCar/2, SUV, Taxi) (0.95 MB) | Quaternius (https://quaternius.com) | CC0 1.0 (`License.txt`) | 2026-12-26 |
| `assets/models/quaternius/trains/` | Train Pack — 14 OBJ train cars & track pieces (2.67 MB) | Quaternius (https://quaternius.com) | CC0 1.0 (`License.txt`) | 2026-12-26 |
| `assets/models/quaternius/farm_animals/` | Farm Animals Pack — 7 OBJ animals (Cow, Horse, Llama, Pig, Pug, Sheep, Zebra) (0.24 MB) | Quaternius (https://quaternius.com) | CC0 1.0 (`License.txt`) | 2026-12-26 |
| `assets/models/quaternius/men/` | Animated Men Characters (OBJ static set) — 8 OBJ characters (2.11 MB) | Quaternius (https://quaternius.com) | CC0 1.0 (`License.txt`) | 2026-12-26 |
| `assets/models/quaternius/women/` | Animated Women Characters (OBJ static set) — 8 OBJ characters (1.90 MB) | Quaternius (https://quaternius.com) | CC0 1.0 (`License.txt`) | 2026-12-26 |
| `assets/models/quaternius/public_transport/` | Public Transport / More Cars Pack — 12 OBJ vehicles & street signs (Ambulance, Bus, SchoolBus, Bicycle, Taxi, Train, TrafficLight/Signs) (0.53 MB) | Quaternius (https://quaternius.com) | CC0 1.0 (`License.txt`) | 2026-12-26 |

## Owner models, part 2 (`assets/models/owner/`)

- `towers/`, `houses/`, `services/`, `industry/`, `street_buildings/`, `decorations/`, `homes/`, `parks/`, `advisers/`: models supplied by the owner and coloured in Blender by Gemini for Syncity Unlimited. The source and licence of the original uncoloured packs are not recorded here.

## Owner textures (approved by the owner, 28 December 2026)

- `assets/textures/wood_shingle_01/`, `assets/textures/timber_board_01/`, `assets/textures/planted_roof_01/`: colour maps of `wooden_shingle_roof_v1`, `timber_board_wall_v1` and `green_planted_roof_v1`, supplied by the owner for Syncity Unlimited.

## Approved interface font (29 December 2026)

`assets/fonts/SpaceGrotesk-*.ttf` (with licence `assets/fonts/OFL-space-grotesk.txt`): Space Grotesk Regular and Bold, Copyright 2020 The Space Grotesk Project Authors ([upstream](https://github.com/floriankarsten/space-grotesk)), SIL Open Font License 1.1. Unmodified static files from the cloud machine's open fonts collection; now the default interface font.

## Owner icons (X4B side menu 3D icons, approved 29 December 2026)

`assets/icons/menu_x4b/`: 43 3D-style icons in the X4B aesthetic, drawn by Gemini for Syncity Unlimited from approved reference images. CC0 1.0.

## Owner wood shingle roof texture (approved 30 December 2026)

`assets/textures/wooden_shingle_roof_v1/`: PBR texture set (albedo, normal, roughness) from `wooden_shingle_roof_v1`, supplied by the owner for Syncity Unlimited. CC0 1.0.

## B17 bridge models (approved models set 1 and 2)

`assets/models/b17_bridges/`: Cable-stayed, cantilever, and causeway bridge meshes and preview textures from `b17_bridges` packs 1 and 2, supplied by B17. CC0 1.0.

`assets/models/cable_stayed_bridge_v2/`: Cable-stayed bridge GLB models from approved pack v2, supplied by the owner. CC0 1.0.

`assets/models/stone_arch_bridge_v2/`: Stone arch and arch bridge GLB models from approved pack v2, supplied by the owner. CC0 1.0.

`assets/models/viaduct_v2/`: Viaduct bridge GLB models from approved pack v2, supplied by the owner. CC0 1.0.

## Six family homes (approved 29 December 2026 morning)

`assets/models/owner/homes/w14_six_family_homes/`: 6 variants (colonial, contemporary, craftsman, modern, ranch, victorian) from the w14 six family homes pack, supplied by the owner. CC0 1.0.

## Bakery and cafe redo (approved 29 December 2026 morning)

`assets/models/owner/shops/r14_bakery_and_cafe_redo/`: Redo pack for bakery and cafe shops, supplied by the owner. CC0 1.0.

## Gemini build menu pictures (Results 2 / MENU_PICTURES, approved 2 January 2027)

`assets/menu_pictures/roads/` and `assets/cards/`: 38 road, bridge and traffic tool menu illustrations rendered in 3D isometric perspective by Gemini for Syncity Unlimited. CC0 1.0.
`assets/menu_pictures/` (zones, services, utilities, transport, parks, landmarks) and `assets/cards/`: 98 build menu illustrations rendered in 3D isometric perspective by Gemini for Syncity Unlimited (Job A3). CC0 1.0.

