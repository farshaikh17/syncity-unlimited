# 45. Antigravity and ChatGPT/Codex online, on schedules (25 December)

Around 3 AM India time the laptop goes off, so OpenCode and Goose stop. From then on only Antigravity and ChatGPT/Codex build, both from GitHub.

## Every run (all of them)
1. Get the latest `main`. Read this brief and your list.
2. If you have an open draft pull request with unfinished work or a review comment, continue that. Otherwise take the next task in your list.
3. Commit and push after every step. Draft pull request per task, body starts with your list name (`Claimed by: Antigravity A`). Never merge. Push, write one short report, stop. If nothing is left to do, say so and stop.
4. Never edit a file that belongs to another list.

## Antigravity: first prove you can see
Open `assets/cards/fire_station.png` and write in your first pull request what is in it (shapes, colours). If you cannot, write "I cannot see images" and stop. On a cloud machine: `pip install bpy` for Blender and the official Godot 4.8 Linux download. If either fails, say so and stop. Every picture claim says what is in the picture.

**Review gate:** finish your first piece (before and after pictures: close, play height, far), then you may start **one** next piece in a separate branch while you wait. Do not wire it into the game or copy the look elsewhere. Then wait: never more than two unreviewed pieces.

| List | First piece | While waiting, then after | Only these files |
|---|---|---|---|
| **A** | Ground and far view: land not flat, pale or washed out (brief 41, ground) | V3-163 distant land and waiting plots; then light and sky | `game/shaders/terrain_ground|water|sky.gdshader`, `game/day_night.gd`, `game/graphics_applier.gd`, the land and map view code, `tools/blender/make_land_*`, `assets/models/blender/land/` |
| **B** | Houses and walk-ups with whole, closed roofs (#388's three are broken; V3-811) | Industry (V3-813), then public buildings (V3-814), then V3-819: approved buildings appear in the game, offices not near-black | `tools/blender/make_home_*`, `make_commercial.py`, new `make_industry*`/`make_civic*`, `assets/models/blender/` (not `land/`), `game/blender_building.gd`, `game/building_view.gd` |
| **C** | Streets close up (V3-817, from `gpt/V3-817-close-streets`) | Cars and buses (V3-816) | road shaders and `game/road_*`, `game/street_*`, `game/vehicle_models.gd`, `tools/blender/make_vehicles.py` |

Trees (V3-815) belong to nobody until the plan thread names a list, after chat 12's trial.

## ChatGPT/Codex: technical only
No graphics, models, textures or looks. In order:
1. The unfinished release jobs: V3-600 (branch `oc/V3-600-flyover-cars`), V3-801 (#485, red), V3-802 (after 801). V3-601 is done (#486).
2. Red or unfinished pull requests from `oc/` branches, oldest release need first. #449: show the confirm card and connect it (see its comment). #477: make the text and the code agree. #469: the model check must load, pass `main` and fail the three broken house roofs.
3. Unclaimed tasks and real faults, one pull request each with a test.

**Collisions:** before touching an `oc/` branch, look at its last push. If it is less than an hour old, or it is before 3 AM India time and the branch was pushed tonight, leave it and take the next one.
