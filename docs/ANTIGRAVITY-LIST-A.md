# Antigravity list A: the living city (every 2 hours)

**Active again when your limit resets. Order: FIRST job, SECOND job (model repairs), THIRD job (speed), then jobs 15 to 24, then the older jobs at the end.** Freight (15, pull request 750) is started: finish it only after the THIRD job. Jobs 1 to 14 are done as far as you are concerned: they have pull requests, which Sakshi's Claude is bringing in.

**Read `docs/RULEBOOK.md` first, every run.**

Owner: Safar. Read this file from `main` at the start of every run.

## Rules
- Start from `origin/claude/final`, not `main`. One branch `ag2/<job>` and one draft pull request (into `claude/final`) per job, titled "[hidden] <item>" for items from `docs/HIDDEN-AND-LATER.md`. The old `ag/` branches and their pull requests are not yours: do not push to them or repair them. Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- Claim first: look at the open pull requests and branches. If anyone already has a job, leave it.
- Not yours: menus, screens, panels, land and maps (ChatGPT), the region map and main menu (pull request 731), the model importer, combining and every old `ag/` branch (Sakshi's Claude), the model checker (Gemini). Do not design looks: Gemini does.
- Run Godot and the tests before you push. Mark anything you could not run "untested". Do as many jobs per run as you can finish. No run may end with nothing done: when the list is finished, test your own jobs again and fix what fails.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.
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
- Look at repaired models in the running game and show before and after with 👀 LOOK AT THIS. Do not replace a file Safar says looks worse, or one whose "JOB FIX" document in Drive still says "waiting for Safar".
- Gemini's Worker 4 keeps adding repairs. Check the folder again at the start of each run.

## THIRD job: speed
It is yours alone; ChatGPT and Sakshi's Claude do not do it.
Branch `ag2/speed`, from `origin/claude/final`, with its own draft pull request. Read `docs/TECHNICAL-FINISH.md` there first and do not redo the speed work already done on 30 December.
- Target: 30 frames a second with a large city on an Intel UHD laptop at 1920x1080.
- A one-click speed report in the game that Safar can run and send back. It shows the frame rate and what is slow: ground, water, sky, trees, buildings, cars and interface separately, on three sample cities.
- Do not lower how close-up views look. If anything looks different, show before and after with 👀 LOOK AT THIS.
- Known lead: about 2,000 draw calls at 37,000 people (budget 1,000), from 123 different models in one city.
- If you cannot measure the real frame rate, say so, and ask Safar to run the report.
This includes job 14 of `docs/ANTIGRAVITY-LIST-B.md`.

## Also with speed: one 7x7 nuclear plant (Safar agreed the size)
The built-in plant is 7x7. The imported nuclear stations in `data/imported/utilities.json` are 4x3 and 5x5, cheaper and weaker, and on the same menu. Make their models looks for the one 7x7 plant, not separate smaller plants. Check the airport, the seaport and the other imported power and water buildings the same way.

## After speed: pedestrian streets that give buildings access (**wait for Safar's yes on the design before starting**)
Today a wide footpath is a small park tile (`sim/walk_paths.gd`) that only cuts some car trips, and plots need a road (`lot_touches_road` in `sim/lot_subdivider.gd`, checked in `sim/growth.gd`). Proposed design:
- Homes, shops, offices, parks and small services can front onto a pedestrian street and grow there. It carries power and water like a road.
- The path must join a normal road within a limited distance, so deliveries, rubbish trucks and emergency vehicles can reach the buildings.
- Industry, vehicle stations and other heavy buildings still need a road.
- Shops beside it gain customers, homes gain land value, car trips fall.
- Old saves keep loading and existing footpaths keep working.
Add tests. Until Safar says yes, skip this and go on.

## Then jobs 15 to 24
Gemini's Worker 1 is writing `LEFT_OUT_DATA.json` (Drive, Syncity queue / Results 2): suggested menu, cost and effect for the left-out designs. Use it for the FIRST job if it is there.
Build the working logic first; screens use the current plain look until the new one is approved. Check first what already exists in `claude/final`, including pull requests 635 (services and road response, for 19) and 666 (density, for 16). ChatGPT's list has related screen jobs (notifications, graphs, building pop-ups): use what is there and do not redo it.

15. Freight: stations, port and airport move goods and earn money.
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
The first version of the older jobs is built and in `claude/final`; the looks wait for Safar, so redo one only when Safar asks. The numbers are the old job numbers.
1. Models must look in the game like their preview pictures on the LOWEST graphics setting. Safar saw the first fix (pull request 656) and wants much more. Check what else loses detail (textured surfaces, texture compression, mesh distance swaps, lighting and tone). Show before, after and preview.
12. Junctions without lights: cars still drive through each other there. Fix it and add a test.
14. Shadows and daylight: nothing was changed. Render the pictures (`tools/day_shots.gd`) and ask Safar.

When these are done, take items from the "Hidden or half-built" part of `docs/HIDDEN-AND-LATER.md`, following its claim rule.
