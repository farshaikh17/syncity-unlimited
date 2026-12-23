# Making mods for Syncity Unlimited

The game is complete without mods. A mod is a folder with a few text files. To use one:
1. In the start menu open **Mods**, then **Open the mods folder**. Put the mod's folder in there. The folder `example_mod` in it is a complete working example: copy it, give the copy a new `id` in `mod.json` and new ids inside, and change it.
2. Open the **Mods** page again and switch the mod on.
3. Press **Restart the game now**.

**What a mod can do:** add and change the things below. **What it can't do:** run code, open files or use the internet. A mod is only names, numbers and colours. The game never runs anything from a mod and never loads a Godot scene, script or resource from one.

Every mod is off until the player switches it on. If the game fails to start with mods on, the next start leaves them all off and says so.

```
my_mod/
  mod.json            required
  changes.json        optional  other prices, numbers and names for what is already in the game
  buildings.json      optional  new buildings
  policies.json       optional  new city rules
  styles.json         optional  extra colours for building looks
  themes.json         optional  new city themes
  maps.json           optional  start maps for the New City screen
  scenarios.json      optional  new scenarios
  achievements.json   optional  new trophies
```

Anything wrong in a file is skipped and listed on the **Mods** page. Cities stay playable when a mod is switched off: buildings that already stand stay, and no new ones of that kind are built.

## mod.json
```json
{"id": "my_mod", "name": "My Mod", "version": "1.0", "author": "You", "description": "What it adds"}
```
`id` must be unique.

## changes.json
Changes what is already in the game. The first name is a file of `data/`, then the ids and fields in it:
```json
{"services": {"police_station": {"cost": 900, "name": "Police Post"}}, "tuning": {"economy": {"starting_funds": 80000}}}
```
- Files: `buildings`, `services`, `utilities`, `roads`, `policies`, `transit`, `civics`, `extensions`, and these parts of `tuning`: demand, desirability, land_value, pollution, crime, economy, disasters, moving_out, traffic, limits.
- Only numbers, on/off values, `name` and `text` can change, and only fields that exist. Ids and sizes stay.
- A number can become up to 10 times smaller or bigger (3 times for a radius). Costs, upkeep and pollution can also be 0.
- When two mods change the same number, the last one read wins.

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
| residents, jobs | people living or working there, up to 5000 and 6000 |
| power_use, water_use | needs |
| height_m | height in metres, up to 500 |
| model_path | leave empty. The game draws the building itself; own 3D models are not possible yet |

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
Maps (read and checked, but the New City screen doesn't offer them yet): `[{"id": "x", "name": "Lakeside", "seed": 4711, "size": 192, "text": "..."}]`.
Scenarios follow `data/scenarios.json` (goals use the stats: population, funds, net, rating, education, health, crime, air, buildings, years, neighbours, deals, districts, forest, disasters_survived).
Achievements: `{"id", "name", "text", "stat", "op", "value"}` with op one of `>= <= > <`.

Scenario maps are 64 to 256 tiles wide, in steps of 32. Goals use `>= <= > < ==`.
