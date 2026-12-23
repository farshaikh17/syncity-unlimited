# 04. Land, trees and water (V3-167)

## In the game
`sim/terrain.gd` holds the heights (tiles of 8 m, sea level 0). The **Maps** team is adding real hills, mountains, rivers, seas and a Mumbai map (V3-173, V3-174): read `main` before you start and do not change the heights yourself. Ground: `game/map_view.gd` and `terrain_ground.gdshader`; trees, bushes, rocks: `game/nature_view.gd`, `tree_models.gd`, `foliage.gdshader`; water: `water.gdshader`.

## Ground
Tiling photo-based materials blended by slope, height, moisture and noise: lush grass, dry grass, bare soil, forest floor, sand, wet shore, scree, rock cliffs, snow. Break tiling with two scales. Colours darker and greyer than now (grass `#4F6232` to `#74874A`). No visible tile grid on empty or zoned-but-unbuilt land: rough earth, weeds, rubble, fences of building sites. Land **outside the city edge** continues with hills, woods, fields and water, fading in haze (today it is flat and pale).

## Trees
At least 8 kinds built from scratch: oak-like, beech-like, birch, pine, spruce, cypress, willow, palm; plus street trees, shrubs, hedges, grass tufts, reeds. Trunk, branches and leaf clumps (alpha cards or many small faces), 8 to 20 m for large trees, three sizes each, crowns with darker insides. Close 800 to 2,500 triangles, mid under 300, far a billboard or under 40. Forests have a closed canopy and soft edges. Wind sway; autumn colours; bare in winter; snow on conifers.

## Water
Deep blue-green (`#24393F` to `#3D5A5E`), two layers of moving ripples, sky and sun reflection, depth fade to a muddy shallow, thin foam only at the edge; **rivers flow** along their course; quays in built-up places, beaches and banks elsewhere; lights mirrored at night.

## Screenshots
`overview`, `waterfront`, `suburb`, `night_overview`, plus a hill and a river camera.
