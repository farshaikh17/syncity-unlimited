# How new models get into the game by themselves

No AI is needed. New models are pushed to the branch `drive/models` (the Google Drive sync does that). A script connects them.

## The short version
1. Models arrive on `drive/models` as `<id>_near.glb`, `<id>_mid.glb`, `<id>_far.glb` in a folder under `assets/models/owner/`.
2. The workflow `.github/workflows/auto-models.yml` runs (on every push to `drive/models`, every 30 minutes, or by hand under Actions > "Auto-connect new models" > Run workflow).
3. It runs `tools/model_import/import_models.py`, lets Godot import the files, runs `tools/check_models.gd`, takes out what Godot refuses (`prune_refused.py`), draws the build-menu card pictures and runs every test.
4. **All tests pass: the result goes into `claude/final` by itself.** A test fails: nothing goes in, and a draft pull request "Connect new models" (branch `auto/models-import`) says which test. What was connected, replaced and left out, and why, is in `docs/MODEL-IMPORT-REPORT.md`.

Models that Safar rejected stay out. Nobody judges the looks in this step.
The workflow file has to be on `main` for the timed runs. The first import of all models takes a few hours.

## Repaired and moving versions
- **Repaired:** a file on `drive/models` that differs from what the game last took (recorded in `tools/model_import/source_shas.txt`) replaces the game's copy. The copy script in Safar's Drive account never overwrites a file of the same name, so a repair reaches `drive/models` only if someone commits it there.
- **Moving:** `<id>_anim_near/mid/far.glb` is put beside `<id>` and the game draws it instead (`OwnerModels.building_files`). Pieces move up close (`game/moving_parts.gd`), hold still further away, on the Low graphics setting and when the game is paused.

## What it adds for each kind of model
| model is in folder | what the game gets |
|---|---|
| `homes`, `shops`, `industry` (and not named like a service) | `<id>.model.json` (kept if the source has one, else a starting guess from the name: density, wealth), see `docs/MODEL-CATALOGUE.md` |
| `parks`, `services` | an entry in `data/imported/services.json` or `data/imported/utilities.json` with `model`, `folder`, `menu`, `unlock`, `size` (from the model's footprint), `cost`, `upkeep` and the rest copied from a similar building in the game, scaled by area |
| `street_items` (bridges, tunnels, harbour pieces) | the files only; game code picks them up by name |

Services and landmarks (names like `sc##_`, `l4_`, `b6_`, `utility_`, `x2_`, `x6_`, `x8_`) are never registered as homes or shops.
The game draws a building that has a `model` from that model (near, middle, far) fitted into its footprint, and shows it as a card on the menu named in `menu` (`game/model_defs.gd`, `game/model_buildings.gd`). The unlock follows the building it is "like" (`unlock`).

## Left out, always with a reason
- Not approved: `tools/model_import/not_approved.txt` (one pattern per line with the reason; delete the line when Safar approves).
- Connected by hand somewhere else: `tools/model_import/handled_by_hand.txt`.
- Already in the game (same id): skipped quietly.
- Broken: missing near or far file, not a real .glb, empty, more than 60,000 near or 2,000 far triangles, wrong size (not in metres), near and far files of different sizes.
- No matching feature: hydro dams, substations, transit depots, airports and gondolas, kits of pieces.

## Changing the numbers
The rules (which name becomes which building, and which existing building supplies the numbers) are the tables at the top of `import_models.py`. After changing one, run it with `--regenerate` to write the entries again.

## Running it by hand
```
git worktree add ../drive origin/drive/models
python3 tools/model_import/import_models.py --source ../drive --repo . [--dry-run]
godot --headless --path . --import --quit
godot --headless --path . --script res://tools/check_models.gd > check.txt
python3 tools/model_import/prune_refused.py --repo . --check check.txt
godot --path . --script res://tools/make_card_pictures.gd -- res://assets/cards id1,id2   # card pictures (needs a display or xvfb with lavapipe)
```
