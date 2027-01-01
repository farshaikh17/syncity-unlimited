# Antigravity list A: the living city (every 2 hours)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.**

**Active again when your limit resets. Order: FIRST job, SECOND job (model repairs), the 7x7 nuclear plant, then jobs 16 to 24, then the older jobs at the end.** Speed, pedestrian streets and freight (15) are no longer yours: Sakshi's Claude has them. Jobs 1 to 14 are done as far as you are concerned: they have pull requests, which Sakshi's Claude is bringing in.

**Read `docs/RULEBOOK.md` first, every run.**

Owner: Safar. Read this file from `main` at the start of every run.

## CLAIMED by Claude (2 January, 00:35 IST): roads and traffic, do not do these
Safar asked Claude to build road making and traffic: drawing and joining roads, the preview while dragging, junctions, bends, T-joins, road sizes, bridges, highway joins, grids, how cars drive, lanes and signals, and job 12 (cars driving through each other at junctions without lights). Road **panels and menus** stay with ChatGPT. Branch: `claude/project-thread-pxptcl`, merging into `claude/final`.

## CLAIMED by Claude (2 January, 00:15 IST): do not redo or merge these
Claude is merging `ag2/repairs`, `ag2/nuclear-plant` and `ag2/tower-growth-decline` into `claude/final` and making the Windows build. **Do not merge them and do not redo them.** Carry on with the card pictures on `ag2/left-out-combined`, which stays yours.

## DO FIRST (1 January, evening): repair the card pictures on `ag2/left-out-combined`
**Do not merge that branch into `claude/final` until every new card is right.** This comes before everything else on this list.

The sample `docs/captures/cards_preview_sample.png` (commit 68914b6) was checked and none of its nine pictures can be used as a build card:
- The top three look like models with missing or inside-out surfaces, seen from the wrong angle (possibly from underneath; that is a guess). Open those three models too and check whether the model itself is broken. Write broken models in the Drive document SYNCITY MODEL FAULTS.
- The cemetery also looks wrong.
- The other five are shrunken review sheets with four views, some with caption text, instead of one picture of the building.

Each card must show **one building**, from the same angle and in the same style as the cards already in the game (`assets/cards/`). Only that sample was looked at, so check **every** new card on the branch, not just these nine. Save a contact sheet of all new cards, with a line starting 👀 LOOK AT THIS.

Then finish the branch: all tests pass (never weaken or delete one), and merge it into `claude/final`. GitHub's test run finishes again since 1 January: merge the latest `claude/final` into your branch to get it. It runs only for pull requests into `main`; on your own machine run `TEST_PART=1/3`, `2/3` and `3/3` one after the other, because all tests in one go ran out of memory.

## Rules
- Start from `origin/claude/final`, not `main`. One branch `ag2/<job>` and one draft pull request (into `claude/final`) per job, titled "[hidden] <item>" for items from `docs/HIDDEN-AND-LATER.md`. The old `ag/` branches and their pull requests are not yours: do not push to them or repair them. Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- Claim first: look at the open pull requests and branches. If anyone already has a job, leave it.
- Not yours: menus, screens, panels, land and maps (ChatGPT), the region map and main menu (pull request 731), the model importer, combining and every old `ag/` branch (Sakshi's Claude), the model checker (Gemini). Do not design looks: Gemini does.
- Run Godot and the tests before you push. Mark anything you could not run "untested". Do as many jobs per run as you can finish. No run may end with nothing done: when the list is finished, test your own jobs again and fix what fails.
- **Pictures (Safar, 31 December 21:13 IST):** you do not need Safar's approval for looks. Never wait for it. Still save a picture of anything new that can be seen, with a line starting 👀 LOOK AT THIS.
- End each run with 4 short lines: Status, PR link, What changed, What is left.

## FIRST job, before 15: put the left-out approved designs into the game
`docs/MODEL-IMPORT-REPORT.md` on `claude/final` (31 December, 13:46 IST) lists 139 designs under "Left out". Nobody else owns them. Read the newest report first, then give each approved design a sensible place in the game: cost, effect and menu entry, or the transport or construction feature it belongs to. No unlocks. Menus keep their present look: add entries only.
- **Rejected or being redone** (the report says which): skip.
- **No building in the game it could stand for** (54): add the building.
- **Needs transport code** (15): stops and lines, using the transport features in `claude/final`.
- **Pieces for another feature** (construction, damage, night, growth looks, kits): connect them to that feature.
- **Substation and hydro-power** (4): the game has no such building yet; add it.
- **"Has to be exported in metres"** (40): look before you believe this. These are road and pavement pieces, lamps, signs, bins, fences, barriers and birds whose sizes look right for what they are. The importer rejects them for being too flat or thin to be a building. Wire them into roads and streets.
- **A real fault** (wrong size or a missing file): do not repair the model. Write it in the Drive document SYNCITY MODEL FAULTS for Gemini. If you cannot write there, list it in your pull request.
Work in batches, one kind at a time, and show each kind in the running game with 👀 LOOK AT THIS.

## SECOND job: get the repaired models into the game
Gemini repairs faulty model files and saves them in the Drive folder "Syncity queue / Results 2 / REPAIRS" (https://drive.google.com/drive/folders/1oQQIpiuetMKeR6Qjo8RQ8dCMUDTFEgkn). The hourly copy script skips every file name it already has, so **these repairs never reach the game unless you bring them in.** You are the only owner of that.
- If you cannot open the Drive folder, ask Safar once to download it to the laptop.
- Replace the old files of the same name on the branch `drive/models` (a normal commit, never a force-push), and the game's copy of them through your `ag2/repairs` branch. `.model.json` files already there stay unless the repair is to that file.
- **75 repairs move a model** (origin off-centre and wrong ground height, listed in SYNCITY MODEL FAULTS, section 6). Before replacing one, check in the running game that no code or data already shifts it to make up for the old position. If something does, remove that shift in the same pull request.
- Look at repaired models in the running game and save before and after with 👀 LOOK AT THIS. Repairs are approved: do not wait. In JOB FIX-015 to 018 (colour) only, leave out a copy whose colour plainly differs from the near file, and write it in SYNCITY MODEL FAULTS for Gemini to redo.
- Gemini's Worker 4 keeps adding repairs. Check the folder again at the start of each run.

## Animated models and the automatic model import: not yours (Claude, 2 January)
A Claude thread owns both now: making the animated models move in the game, and `tools/model_import/` with `.github/workflows/auto-models.yml` (new and repaired models from `drive/models` reach `claude/final` by themselves when the tests pass). Do not start either. The left-out designs and their card pictures stay yours.

## Model load check: not yours
Moved to OpenCode chat 2 on 1 January (`docs/OPENCODE-LIST.md`).

## THIRD job: one 7x7 nuclear plant (Safar agreed the size)
The built-in plant is 7x7. The imported nuclear stations in `data/imported/utilities.json` are 4x3 and 5x5, cheaper and weaker, and on the same menu. Make their models looks for the one 7x7 plant, not separate smaller plants. Check the airport, the seaport and the other imported power and water buildings the same way.

## Then jobs 16 to 24
Gemini's Worker 1 is writing `LEFT_OUT_DATA.json` (Drive, Syncity queue / Results 2): suggested menu, cost and effect for the left-out designs. Use it for the FIRST job if it is there.
Build the working logic first; screens use the current plain look until the new one is approved. Check first what already exists in `claude/final`, including pull requests 635 (services and road response, for 19) and 666 (density, for 16). ChatGPT's list has related screen jobs (notifications, graphs, building pop-ups): use what is there and do not redo it.

16. City grows by itself into towers where land value, demand and transport allow; decline and abandonment where they do not.
17. Money in depth: income by zone and wealth, loans, bonds, bankruptcy and recovery.
18. Electricity, water and sewage networks with capacity, shortages and pollution that spreads and can be fixed.
19. Fire, police and health response by real road travel, and what happens when they are too slow.
20. Education and its effect on jobs, wealth and industry type.
21. Tourism: landmarks, airport and cruise port bring visitors and money.
22. Time and events: seasons, weekends, rush hours and city events that change traffic and demand.
23. City achievements and rewards that unlock nothing but are recorded and saved (there is no locking of buildings).
24. A short report each game month: what changed, why, and what to do, as data the screens can show.

## Last: older jobs still open (after job 24)
The first version of the older jobs is built and in `claude/final`; redo a look only when Safar asks. The numbers are the old job numbers.
Model looks against previews, and shadows and daylight, are not yours: a separate Claude thread owns both.
12. Junctions without lights: cars still drive through each other there. Fix it and add a test.

When these are done, take items from the "Hidden or half-built" part of `docs/HIDDEN-AND-LATER.md`, following its claim rule.

## Last job: more maps (start only when the job lists are done and there is a build that can be played)
**The first complete region and its sample cities moved to Sakshi's Claude on 1 January: not yours.** What stays here, for later: further regions of different kinds in the approved map style, each with its own sample cities, and the existing Mumbai map (`assets/maps/mumbai.bin`) opened from the same region screen. Check first what already works and reuse it. Keep the approved map look as it is, and add little to the game size.

## Fallback, so no run ends with nothing (about 40 hours)
After the list: (1) play-test `claude/final` yourself, one system at a time (roads, zoning, services, money, transport, save and load, settings), and fix each fault with a test; (2) check the Drive folder REPAIRS again and bring in new repairs; (3) menu icons Gemini saves in Results 2 / ICONS: put them on the build menu entries that have no clear picture.
