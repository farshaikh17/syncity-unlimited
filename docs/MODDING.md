# Making mods for Syncity Unlimited

A mod is a folder. Put it in the mods folder next to your saves (in the game, open **World, Mods** to see the exact place) and restart the game.
Mods shipped with the game live in `res://mods/`. The folder `mods/example_mod` is a complete working example: copy it and change it.

```
my_mod/
  mod.json            required
  buildings.json      optional  new buildings
  policies.json       optional  new city rules
  styles.json         optional  extra colours for building looks
  maps.json           optional  start maps for the New City screen
  scenarios.json      optional  new scenarios
  achievements.json   optional  new trophies
```

Anything wrong in a file is skipped and listed under **World, Mods**. A broken mod never stops the game.

## mod.json
```json
{"id": "my_mod", "name": "My Mod", "version": "1.0", "author": "You", "description": "What it adds", "enabled": true}
```
`id` must be unique. Set `"enabled": false` to switch a mod off without deleting it.

## buildings.json
A list of buildings. They appear by themselves when a lot of the right size and zone grows.
```json
[{"id": "my_bakery", "name": "My Bakery", "zone": "commercial", "density": 1, "tier": 1, "size": [1, 1],
  "residents": 0, "jobs": 14, "power_use": 1, "water_use": 1, "height_m": 6.0, "model_path": ""}]
```
| field | meaning |
|---|---|
| id, name | unique id (not used by the base game) and the name shown |
| zone | `residential`, `commercial` or `industrial` |
| density | 1 low, 2 medium, 3 high |
| tier | 1 to 3, the wealth level |
| size | `[width, height]` in tiles, 1 to 6 |
| residents, jobs | people living or working there |
| power_use, water_use | needs |
| height_m | height in metres |
| model_path | a `.glb` model inside the game, or empty to use the generated look |

## policies.json
```json
[{"id": "my_rule", "name": "My Rule", "group": "Transport", "cost_per_1000": 10, "population": 0, "text": "Shown in the list", "effects": {"pollution": -0.05}}]
```
`effects` use the same names as `data/policies.json` in the game.

## styles.json
Adds colours to the building looks. Group names are the ones in `data/styles.json` (brick, render, siding, stone, roof_pitch, roof_flat, awning, glass).
```json
{"palettes": {"brick": ["#b5523b", "#8f3d2c"]}}
```

## themes.json
A list of city themes: `{"id": "lagoon", "name": "Lagoon", "text": "Shown in the menu", "palettes": {"wall": ["#aee3e0"], "roof_pitch": ["#2d6c7c"]}}`. A theme from a mod draws the normal building shapes in your colours; the group names are the ones in `styles.json` plus `wall`, `accent` and `roof`. The built-in themes are in `data/themes.json`.

## maps.json, scenarios.json, achievements.json
Maps: `[{"id": "x", "name": "Lakeside", "seed": 4711, "size": 192, "text": "..."}]`.
Scenarios follow `data/scenarios.json` (goals use the stats: population, funds, net, rating, education, health, crime, air, buildings, years, neighbours, deals, districts, forest, disasters_survived).
Achievements: `{"id", "name", "text", "stat", "op", "value"}` with op one of `>= <= > <`.
