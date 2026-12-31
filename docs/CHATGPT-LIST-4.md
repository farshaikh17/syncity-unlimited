# ChatGPT list 4: land, maps and region (every 3 hours)

**Read `docs/RULEBOOK.md` first, every run.**

Read this file from `main` at the start of every run. Work on branch `gpt/land-maps` with one draft pull request (the moved Antigravity jobs use their own branches, named below). Owner: Safar. These jobs are yours alone.

Order: the jobs under "Jobs", then "Moved from Antigravity". Speed is not yours: it belongs to Sakshi's Claude.

## Every run must commit (31 December)
Having no local Godot and no direct git is normal for you. It never blocks a run.
- Work through the GitHub connector: make small commits on `gpt/land-maps` (draft pull request 660), or on the branch a moved job names.
- GitHub's checks are your test. Read the "Godot Headless Tests" result, read the failure log, and fix what fails. Check the result of your last push before you start something new.
- A run with no commit is not acceptable. If one job is stuck, take the next one.

## Rules
- Big runs: finish as many jobs as you can and test, not just one.
- Technical work only: Gemini designs every look. Use approved designs and models (`docs/APPROVED-MODELS.md`), otherwise the game's current plain look.
- Safar: no levels and no unlocking. Everything can be built from the start.
- If git cannot reach GitHub, read and commit through the GitHub connector instead. If Godot is missing, try the official Godot 4.8 download; if that fails too, still write the code and its tests, push, and read the "Godot Headless Tests" result on the pull request at the next run. Mark such work "untested" until it passes. Never end a run with nothing to do.
- Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.
- When every job is done, test your own jobs again, fix what fails and write what you checked.

## Jobs
Checked in the code of `claude/final` and pull request 731 on 31 December (read, not played). `claude/final` already has your earlier `gpt/land-maps` work, so **read the code there before you write anything**, and build only what is listed as left. The numbers are the old job numbers.

1. Terraforming. Built: raise, lower, level, smooth, slope, river, lake, brush size and cost preview. **Left:** a strength control on the Land screen, and undo and redo for land tools.
2. Water and landforms. Built: digging rivers and lakes, raising hills. **Left:** tools for sea coast, mountains and cliffs; test that water, roads, bridges and buildings stay right.
4. Map maker. Built: the kind of land is chosen on the New City screen, and random region maps with a seed are in pull request 731. **Left:** let the player see and type the seed on the New City screen.
5. Heat maps. Built: the switcher, legend and views for traffic, pollution, land value, crime, fire, health, schools, power, water, noise and more. **Left:** happiness and fire risk.
6. Click a spot to see why. Built: service views show why a building is not covered. **Left:** a click explanation for the other views.
7. Remove every level and unlock gate, so all buildings, roads and tools are available from the start; update the tests to match. All of it is left. Leave the unlock line in `tools/model_import/import_models.py` to Sakshi's Claude.
8. Region play. Built: buying and selling power and water and sending garbage away. **Left:** commuters between cities.

Done, do not redo: 3 (shaping land and planting forest is free before the city is founded) and 9 (buying land and extra road and rail exits; pull request 731 does it on the random maps).

## Moved from Antigravity (31 December)
After the jobs above. Antigravity is out of limit; nobody else does these now. Job details are in `docs/ANTIGRAVITY-LIST-A.md`. Jobs 1 to 14 already have pull requests: do not redo them. Every `ag/` branch, its conflicts and its failing tests belong to Sakshi's Claude: do not touch them.

**List A jobs 15 to 24**, one branch `gpt/<job>` and one draft pull request each, started from `claude/final`. Check first what already exists, including pull requests 635 (services and road response, for 19) and 666 (density, for 16), both already in `claude/final`. Jobs 17 and 23 now include L17 and L23 of list 2; if the menus chat already pushed those, build on them.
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
