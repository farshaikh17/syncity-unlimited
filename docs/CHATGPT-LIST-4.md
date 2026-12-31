# ChatGPT list 4: land, maps and region (every 3 hours)

**Read `docs/RULEBOOK.md` first, every run.**

Read this file from `main` at the start of every run. Work on branch `gpt/land-maps` with one draft pull request (speed and the moved Antigravity jobs use their own branches, named below). Owner: Safar. These jobs are yours alone.

Order: **speed first**, then the jobs under "Jobs", then "Moved from Antigravity".

## Rules
- Big runs: finish as many jobs as you can and test, not just one.
- Technical work only: Gemini designs every look. Use approved designs and models (`docs/APPROVED-MODELS.md`), otherwise the game's current plain look.
- Safar: no levels and no unlocking. Everything can be built from the start.
- If git cannot reach GitHub, read and commit through the GitHub connector instead. If Godot is missing, try the official Godot 4.8 download; if that fails too, still write the code and its tests, push, and read the "Godot Headless Tests" result on the pull request at the next run. Mark such work "untested" until it passes. Never end a run with nothing to do.
- Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.
- When every job is done, test your own jobs again, fix what fails and write what you checked.

## FIRST: speed (31 December)
Branch `gpt/speed`, from `origin/claude/final` (it contains `claude/combine-30dec` and the speed work already done on 30 December: read `docs/TECHNICAL-FINISH.md` there and do not redo it). Its own draft pull request.
- Target: 30 frames a second with a large city on an Intel UHD laptop at 1920x1080.
- A one-click speed report in the game that Safar can run and send back. It shows the frame rate and what is slow: ground, water, sky, trees, buildings, cars and interface separately, on three sample cities.
- Do not lower how close-up views look. If anything looks different, show before and after with 👀 LOOK AT THIS.
- Known lead: about 2,000 draw calls at 37,000 people (budget 1,000), from 123 different models in one city.
- You cannot measure the real frame rate in the cloud. Say so, and ask Safar to run the report.
This includes job 14 of `docs/ANTIGRAVITY-LIST-B.md`.

## Jobs
1. Terraforming, the whole tool set: raise, lower, level and smooth land with brush size and strength, with cost, cost preview and undo.
2. Make water and landforms: dig rivers and lakes, add sea coast, build hills, mountains and cliffs; water fills correctly, roads and bridges still work, buildings are protected or asked about first.
3. A god mode before a city starts: shape the land for free and place forests, then start building.
4. Map maker: new maps with choices (river, coast, mountains, islands, flat) and a seed, usable from the New City screen.
5. Heat maps over the city: traffic, pollution, land value, happiness, crime, fire risk, health, education, power, water, noise; one consistent switcher and legend, updating while the game runs.
6. Click any spot on a heat map to see why it has that value.
7. Remove every level and unlock gate so all buildings, roads and tools are available from the start; update the tests to match.
8. Region play: cities in one region trade power, water, garbage and commuters.
9. Buy land step by step until the city reaches its neighbour, and buy extra road and rail connections.

## Moved from Antigravity (31 December)
After the jobs above. Antigravity is out of limit; nobody else does these now. Job details are in `docs/ANTIGRAVITY-LIST-A.md`. Jobs 1 to 14 already have pull requests: do not redo them.

**First, finish the ones whose tests do not pass.** Work on each job's own branch. If `claude/final` already contains the work, leave it.
- Tests fail: 703 `ag/parks-buildings`, 722 `ag/building-life`, 723 `ag/crop-seasons`, 724 `ag/hospital-growth`, 727 `ag/region-packs`, 729 `ag/jobs-workers`, 730 `ag/age-happiness`, 733 `ag/economy-balance`.
- Test run was cancelled, so run it: 719 `ag/starting-cities`, 732 `ag/service-coverage`.

**Then list A jobs 15 to 24**, one branch `gpt/<job>` and one draft pull request each, started from `claude/final`. Check first what already exists, including open pull requests 635 (services and road response, for 19) and 666 (density, for 16). Jobs 17 and 23 now include L17 and L23 of list 2; if the menus chat already pushed those, build on them.
15. Freight: stations, port and airport move goods and earn money.
16. City grows by itself into towers where land value, demand and transport allow; decline and abandonment where they do not.
17. Money in depth: income by zone and wealth, loans, bonds, bankruptcy and recovery.
18. Electricity, water and sewage networks with capacity, shortages and pollution that spreads and can be fixed.
19. Fire, police and health response by real road travel, and what happens when they are too slow.
20. Education and its effect on jobs, wealth and industry type.
21. Tourism: landmarks, airport and cruise port bring visitors and money.
22. Time and events: seasons, weekends, rush hours and city events that change traffic and demand.
23. City achievements and rewards that are recorded and saved. They unlock nothing.
24. A short report each game month: what changed, why, and what to do, as data the screens can show.
Screens belong to the menus chat (list 2): here build the working logic only.

When every job in this list is done, take items from the "Hidden or half-built" part of `docs/HIDDEN-AND-LATER.md`, following its claim rule.
