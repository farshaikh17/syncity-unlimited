# 07. Wonders and landmarks (V3-168)

## In the game
Built once per city; they draw visitors. Code: `game/buildinggen/wonder_landmarks.gd` (`build(st, def_id, w, d)`, +Z is the street front); sizes from `data/services.json`. All our own designs, classical in spirit, no copy of a protected building, name or logo.

| id | Tiles (m) | Design and height |
|---|---|---|
| `crown_tower` | 3x3 (24) | Stepped 1930s stone skyscraper, 150 m: setbacks, vertical piers, lit crown, grand entrance |
| `great_arena` | 5x5 (40) | Oval of stacked arches, 30 m; seating bowl and floor visible from above; floodlit |
| `great_lighthouse` | 2x2 (16) | Three tapering stone stages, 70 m, lantern with a turning beam at night |
| `hanging_gardens` | 4x4 (32) | Terraces with arcades, trees, vines and water falling between levels, 30 m |
| `grand_pagoda` | 3x3 (24) | Tiers with deep curved roofs and brackets, gold finial, 45 m, lantern light |
| `column_temple` | 4x4 (32) | Fluted columns with capitals all round, pediment with relief, steps, 22 m |
| `victory_arch` | 2x2 (16) | One large and two small arches, carved panels, attic, 25 m, uplit |
| `sun_pyramid`, `iron_spire`, `marble_dome` | 5x5, 2x2, 4x4 | Same care: stone courses and entrance; riveted lattice; ribbed dome with drum and lantern |

The heights above are targets set by this brief, not the stand-ins' current heights (the Crown Tower's 150 m is the game's own figure). Change one if it clips the footprint or looks wrong, and say so in the pull request. Each sits on a landscaped plot (paving, steps, lamps, planting, people). Also give the same care to `stadium`, `opera_house`, `museum`, `city_hall`, `clock_tower`, `observation_tower`, `university` (`civic_landmarks.gd`, `landmark_builder.gd`, `special_landmarks.gd`).
## Look
Close: joints, mouldings, window depth. Far: a silhouette you can name at once. Night: warm floodlight from below. Seasons: snow on ledges.
## Budget
Each under 12,000 triangles close, 3,000 mid, 300 far.
## Screenshots
Add a camera that shows all of them in a row, plus one at night.
