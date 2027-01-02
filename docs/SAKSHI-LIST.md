# Sakshi's Claude list: finish the combined version

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.**

## CLAIMED by Claude (2 January, 00:35 IST): roads and traffic, do not do these
Safar asked Claude to build road making and traffic: drawing and joining roads, the preview while dragging, junctions, bends, T-joins, road sizes, bridges, highway joins, grids, how cars drive, lanes and signals, and job 12 (cars driving through each other at junctions without lights). Road **panels and menus** stay with ChatGPT. Branch: `claude/project-thread-pxptcl`, merging into `claude/final`.

**A second chat builds what is left: its jobs are in `docs/SAKSHI-BUILD-LIST.md`. Not this chat's.**

## NEW (1 January, evening): play the first hour. This wins over anything below.
Work on branch `claude/first-hour`, started from `claude/final`, with one draft pull request into `claude/final`. Play the first hour as a new player and fix what breaks, each fix with a test. Also do the jobs below, moved from `docs/CHATGPT-LIST-2.md`. Check `claude/final` first; if something is already done, mark it done. **Do not style screens:** the two ChatGPT chats own how screens look. **MOVED (2 January) to `docs/SAKSHI-BUILD-LIST.md`, job 0: do not do the region and its sample cities here (S2 too).** The old wording: one complete region, with empty plots and sample cities in it, all playable from the start** (`docs/NEXT-VERSION.md`, point 1). It goes with S2 below. The Mumbai map and further regions are later and not part of it. The region has four kinds of sample city (small town, farming town, industrial city, big city), reusing what exists where it fits, and a new city opens paused (points 11 and 12).

Never weaken or delete a test. Music (S3) was fixed but nobody has heard it: listen while you play.

S2. Sample cities: ready-to-play finished cities that load from the New City screen, one small, one medium, one large, built by the game's own rules.
S4. From `docs/PLAYTEST-2.md`, two technical faults are left: 5 (the view or panel turns when a new road is made) and 23. Faults 1 to 4, 6, 31 and 32 were seen fixed in code (`docs/TECHNICAL-FINISH.md` on `claude/final`).
9. City start repair (pull request 626, already in `claude/final`; fix what is still wrong there): a new city left alone for 24 months keeps its money; the starting highway looks like a highway and, with the railway, avoids lakes and beaches; the guide does not count the starting road; fix `tests/test_border_isolation.gd` line 68.
10. (The six kinds can already be chosen in `claude/final`; check their models show.) Kinds of farm: wheat, vegetable, rice paddy, orchard, vineyard, dairy, chosen when placing and changeable later. Models come in `assets/models/owner/farms` as `farm_TYPE_PIECE_near.glb`.
T3. Settings changes and first load never freeze the game: measure and fix the longest stalls. Chat 2 owns the loading screen (L25).
T5. Random input test: every tool used on every kind of tile without errors.
T6. Every button and menu item that does nothing: list them and fix those that are not menu design. Do this with L26, once (both yours).
T8. Undo and redo for every tool, with tests.
T9. Keyboard, mouse and camera faults: stuck keys, clicks passing through panels, camera going under ground.
T10. Sound faults: missing, doubled or looping sounds; volume settings obeyed.
L26. Wire every approved screen's buttons to real actions; list any button that does nothing.
Part 2. Remove every level and unlock gate, so all buildings, roads and tools are available from the start; update the tests to match. None of it is done yet. Leave the unlock line in `tools/model_import/import_models.py` to Sakshi's Claude.


**31 December, night: your current task is the one-off prompt Safar pastes from the board** (finish combining, speed, pedestrian streets, full tests, Windows game, handoff note in docs/HANDOFF-FINISH.md). Where this list differs, the prompt wins.

**Every model in every city: DONE on 1 January by a Claude thread (pull requests 770 and 771 into `claude/final`). Do not redo it.** The 200-model limit is gone, detail meshes load when a building comes close (at most 200 models at once), and the 434 new models are in. Part of your speed work: measure video memory, draw calls and frame rate in a big city, and the Windows build time and size, none of which were measured after this change. The automatic model import does not set BC7 on textures of 512 px and up; set it after each new batch, or add that step to the import.

**Frame rate after pull request 764 (part of your speed work):** buildings now keep their real shape much farther out; measure the frame rate with this change, and if it is too slow, lower `mid_m` (450) and `mid_tri_budget` (350000) in `data/owner_buildings.json`.

**Left over from OpenCode (it has stopped; the laptop is off). Yours:**
1. Game folder, pull request 763 (`Syncity.exe` plus a separate `Syncity.pck`): read but never built or run. No installer yet.
2. Game size, branch `oc/texture-copies-wip`: removes extracted PNG copies. Textures are not checked and size is not measured. Do not merge before both are done.
3. Sample cities, pull request 766: an untested industrial city. First check whether the `sample_*.city` files in `assets/showcase` open from the game menu, and use a small, an industrial and a mixed one from those if they are good enough.

**Sample cities:** use the three from `oc/sample-cities` for all testing (if that is not finished, make the three yourself). When a test run grows one into a better city, save it as the new sample city in the game. Keep any other good new city as an extra sample; never delete one.

Read this file from `main` at the start of every run. Runs are every 2 hours. Your weekly limit is nearly used: do only the four jobs below, in order, and keep reports short. Owner: Safar.

## Current order (31 December)
**Read this file again from `main` after every merge: it changes.**

The importer (done), the region map tunnel fix (pull request 731, done) and the first merge of `gpt/style-b` are behind you.

1. **Finish combining into `claude/final`.**
   - Every remaining `ag/` branch is yours alone, with its conflicts and its failing tests. Antigravity's new branches are named `ag2/`; leave them.
   - Pull requests 687, 639, 686 and 628: check what is already in, finish what is missing and bring in one version of each. Leave `oc/connect-models`, `oc/approved-buildings-b` and `oc/save-load-30dec` alone.
   - Merge `gpt/style-b` again if it has new commits.
   - Bring the approval lines in `docs/APPROVED-MODELS.md` from `gemini/verdicts` into `claude/final`, keeping the lines of both sides.
2. **Run the full tests** and fix what fails.
3. **Update `claude/playtest`.**
4. **Make the Windows build** and tell Safar where it is and how to start it. Then stop.

Speed, the single 7x7 nuclear plant and your older jobs now belong to Antigravity (`docs/ANTIGRAVITY-LIST-A.md`). Do not start them.

## Rules
- Technical work only: Gemini designs all looks. ChatGPT owns menus and screens (`docs/CHATGPT-LIST-2.md`); do not take those jobs. The model importer is yours: keep "Auto-connect new models" working.
- Never merge into `main`, never force-push, never weaken or delete a test, keep old saved cities loading.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.
