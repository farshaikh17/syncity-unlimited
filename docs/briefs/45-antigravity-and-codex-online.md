# 45. Antigravity and ChatGPT/Codex online, on schedules (25 December)

Around 3 AM India time the laptop goes off, so OpenCode and Goose stop. From then on only Antigravity and ChatGPT/Codex build, both from GitHub.

**First read `docs/BOARD.md` and sign your task as it says.** It replaces the one-hour rule.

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

After your first list, take your looks tasks from `docs/BOARD.md`.

Trees (V3-815) belong to nobody until the plan thread names a list, after chat 12's trial.

## Antigravity automation (about every 5 hours, a fresh conversation, next to chats A, B and C)
1. Get the latest `main`. For lists A, B and C, find when each was last pushed (its open pull requests and branches).
2. Take the list that has gone longest without a push, skipping any pushed in the last 2 hours, and continue its open work under its rules.
3. If that list already has two pieces waiting for review, take the next one.
4. If all three are waiting (or were pushed in the last 2 hours), take technical work from the **bottom** of the ChatGPT/Codex list below. Claim it with a draft pull request before starting.
Push, report briefly, stop. Never merge.

## ChatGPT/Codex: technical only (list of 25 December, 3:30 AM India time)

**The laptop is off and OpenCode and Goose have stopped. Every `oc/` and `goose/` branch is now yours: take them over, push to the same branch. Nothing is "claimed" by them any more, and there is no waiting rule.** This replaces every older "skip" or "claimed" line. No graphics, models, textures or looks. Work down the list without stopping; do several per run. A red pull request is done when "Godot Headless Tests" is green. Merge `main` into an old branch first. If a job is already on `main` or another pull request did it, say so and go on.

**Release jobs first**
1. V3-600, cars on slip ramps and flyovers: #489 (red).
2. V3-801, the residential sample city: #485 (red).
3. V3-802, the check that sample cities load and run (after 801; new pull request).

3b. **V3-803, changing zones** (brief 46), right after V3-802. First release.

**Then finish features**
4. #449 confirm before big things: show the card and connect Build and Cancel (see its comment).
5. #437 rubbish (V3-603). 6. #477 sanctuaries: make the code do what its help text says (newer work may be on `laptop-backup/chat7-sanctuaries`; use what is good). 7. #464 dams (V3-703). 8. #460 research (V3-700, 701). 9. #456 then #458, ages and cemeteries. 10. #448 seasons. 11. #488 advisors (V3-708). 12. #415 cards without help. 13. #469 the model check: it must pass on `main` and fail the three broken house roofs on `oc/V3-811-homes`.

**Features with no code yet (part of the release):** V3-604 (brief 18), V3-705 (brief 25), and V3-710 (brief 29) if #477 does not carry it.

**Then red tests and fault hunts** (a red hunt may be a real fault: fix the game if so, never weaken the check; close a duplicate by saying so in it)
14. #459, #461, #462, #463 (or #493), #482, #472, #483. 15. #497, #500, #506, #509 (or #511), #508, #510, #514, #507.

**Then new work**
16. Tests V3-855 (`neighbourhoods`: the try on `goose/V3-855-neighbourhoods` expects 7 factors, `main` has 8) and V3-856 to V3-873 (`docs/briefs/43-goose-second-list.md`), as `tests/test_<name>.gd`, several per pull request.
17. Fault hunts and speed: the Shared spare list in `TASKS.md`.

The other `laptop-backup/` branches are old copies of work already on `main`: ignore them, delete nothing.
