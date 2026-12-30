# How new models get into the game by themselves

No AI is needed. New models are pushed to the branch `drive/models` (the Google Drive sync does that). A script connects them.

## The short version
1. Models arrive on `drive/models` as `<id>_near.glb`, `<id>_mid.glb`, `<id>_far.glb` in a folder under `assets/models/owner/`.
2. The workflow `.github/workflows/auto-models.yml` runs (on every push to `drive/models`, every 30 minutes (including new recorded owner verdicts), or by hand under Actions > "Auto-connect new models" > Run workflow).
3. It runs `tools/model_import/import_models.py`, lets Godot import the files, runs `tools/check_models.gd`, takes out what Godot refuses (`prune_refused.py`), draws the build-menu card pictures, and runs the full Godot suite, then opens one draft pull request per exact game/source/verdict commit triple, "Connect new models", on a branch named `auto/models-import-<base>-<source>-<verdict>`. It never force-pushes.
4. The pull request lists what was connected and what was left out and why (`docs/MODEL-IMPORT-REPORT.md`, plain English). Nobody has judged the looks: Safar does that from the pictures.

One-time setting: Settings > Actions > General > "Allow GitHub Actions to create and approve pull requests". Without it the branch is still pushed but the run fails, so it cannot misleadingly report success.
Scheduled and manual runs only work once the workflow file is on the default branch. The workflow tests the candidate itself before opening a draft; PRs created using the default GITHUB_TOKEN may require a repository writer to click "Approve workflows to run" for separate CI. The pull request is made against `main`; set the repository variable `MODELS_BASE_BRANCH` to use another base.

## What it adds for each kind of model
| model is in folder | what the game gets |
|---|---|
| `homes`, `shops`, `industry` (and not named like a service) | `<id>.model.json` (kept if the source has one, else a starting guess from the name: density, wealth), see `docs/MODEL-CATALOGUE.md` |
| `parks`, `services` | an entry in `data/imported/services.json` or `data/imported/utilities.json` with `model`, `folder`, `menu`, `unlock`, `size` (from the model's footprint), `cost`, `upkeep` and the rest copied from a similar building in the game, scaled by area |
| `street_items` (bridges, tunnels, harbour pieces) | the files only; game code picks them up by name |

Services and landmarks (names like `sc##_`, `l4_`, `b6_`, `utility_`, `x2_`, `x6_`, `x8_`) are never registered as homes or shops.
Construction, damaged and night samples, growth-stage kits, and explicitly superseded v2 zone versions never participate in normal zone selection. The files remain available for dedicated features.
The game draws a building that has a `model` from that model (near, middle, far) fitted into its footprint, and shows it as a card on the menu named in `menu` (`game/model_defs.gd`, `game/model_buildings.gd`). The unlock follows the building it is "like" (`unlock`).

## Left out, always with a reason
- Not approved: explicit positive approval is mandatory. The committed `tools/model_import/approved_snapshot.json` records exact IDs, folders and Git blob hashes from the December 30 approval history (`gemini/verdicts` 980cf7bd) and the Drive branch snapshot (08770076). Its entries expand only those reviewed sets at that snapshot. No future wildcard matches are admitted.
- Future verdicts must be recorded on the game branch or the designated `gemini/verdicts` branch in `docs/APPROVED-MODELS.md` using `- APPROVE: exact_versioned_id | folder: homes | catalogue: ...`. Never reuse an ID for revised artwork; give a new version a new ID and get Safar's verdict. A wildcard is not a positive approval for a new ID. Update the snapshot if an approved pinned model's bytes legitimately change.
- Rejections win: `REJECT:` lines in either trusted document and `tools/model_import/not_approved.txt`. When there is a conflicting verdict, leave the model out until Safar resolves it. The Drive checkout is never an approval source.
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
