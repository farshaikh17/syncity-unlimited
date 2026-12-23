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
| `assets/cards/*.png` | Pictures for the build menu, drawn from the game's own models by `tools/make_card_pictures.gd` | Syncity Unlimited | CC0 1.0 |
| `assets/showcase/title.city` | The city behind the main menu, built with the game itself | Syncity Unlimited | CC0 1.0 |
| `assets/fonts/Overpass-*.ttf` | Overpass typeface, from github.com/RedHatOfficial/Overpass | Red Hat and the Overpass authors | SIL Open Font License 1.1 (`assets/fonts/OFL.txt`) |

## Original procedural street art

Pedestrian geometry in `game/vehicle_models.gd`, clothing palette in `game/pedestrian_view.gd`, and skin, hair, clothing and shoe shading in `game/shaders/pedestrian.gdshader` are original code-made art, created for Syncity Unlimited (CC0 1.0). No external meshes or textures.
| `game/shaders/road_surface.gdshader`, `game/road_mesh_builder.gd` | Original procedural asphalt wear, concrete joints and gutter grates, 2026-12-23 | Syncity Unlimited | CC0 1.0 |
| `game/shaders/terrain_ground.gdshader`, `game/shaders/water.gdshader`, `game/tree_models.gd` | Original landscape palette and terrain/shore material patterns, 2026-12-23 | Syncity Unlimited | CC0 1.0 |

## Music

The ten tracks in `assets/music/` are original. `tools/music/compose.py` writes the notes from rules and computes the instruments, so no recording, sample or tune of anyone else is used. Author: Syncity Unlimited. License: CC0 1.0.

## Fonts

The game's words are set in **Overpass** (Regular and SemiBold), in `assets/fonts/` with its licence. Signs that no font of ours covers fall back to the font built into the Godot engine. Godot's own `COPYRIGHT.txt` (checked on its master branch, 22 Dec 2026) lists the fonts it bundles as Open Sans, Noto Sans, Inter, JetBrains Mono and Vazirmatn under the SIL Open Font License 1.1, and DroidSans under Apache-2.0. These licences allow shipping the fonts inside a game. Godot itself is MIT licensed. The game shows Godot's licence text, with those of the parts inside the engine, under Settings, Credits and licences.

## Map data

`assets/maps/mumbai.bin` (the Mumbai map) is made by `tools/maps/make_mumbai.py` from the Copernicus DEM GLO-30. It is free to use, also in a game that is sold, under the [Copernicus WorldDEM-30 licence](https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N19_00_E072_00_DEM/INFO/eula_F.pdf), with these notices (the game shows them when the Mumbai map is picked and on its Credits page):

> produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.

> The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30.

## V3-134 material study

`game/buildinggen/material_detail.gd` generates an original seamless 256 × 256 packed surface detail texture (render, masonry, roof aggregate and glazing). `game/shaders/building_facade.gdshader` includes original analytical running-bond mortar, weathered render, concrete panel joints, roof laps, industrial metal and material colours. The shared atlas contains both fine grain and metre-scale variation, without baked lighting. Both are made for Syncity Unlimited, CC0 1.0; no external art or photos.
