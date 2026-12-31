# Antigravity list A: the living city (every 2 hours)

**MOVED TO CHATGPT, 31 December. Antigravity and Sakshi's Claude: do not do any job in this list.** Unfinished jobs are now in `docs/CHATGPT-LIST-2.md`. Sakshi's Claude only combines finished branches, then does speed. The list below is kept for the job details.

**Read `docs/RULEBOOK.md` first, every run.**

Owner: Safar. Read this file from `main` at the start of every run.

## Rules
- Start from `main`. One branch `ag/<job>` and one draft pull request per job, titled "[hidden] <item>" for items from `docs/HIDDEN-AND-LATER.md`. Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- Claim first: look at the open pull requests and branches. If anyone already has a job, leave it.
- Not yours: menus, screens and panels (ChatGPT 1), land, maps and terrain (ChatGPT, list 4), importing models, building preview and undo (OpenCode). Do not design looks: Gemini does.
- Run Godot and the tests before you push. Mark anything you could not run "untested". Do as many jobs per run as you can finish. No run may end with nothing done: when the list is finished, test your own jobs again and fix what fails.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.
- End each run with 4 short lines: Status, PR link, What changed, What is left.

## FIRST: parks, new buildings and disasters (moved from ChatGPT, 29 December)
Do these before the jobs below (finish a job you already started first). The job details are in `docs/CHATGPT-LIST-5.md`, all jobs and its extra sections; that list is now yours. Jobs 1 and 2 are half built on branch `gpt/parks-buildings` (pull request 661): start your branch `ag/parks-buildings` from it, so nothing is redone, then connect it into the game.

## Jobs, in order
1. Trade by real trucks and trains: goods move on roads and rails, a jam costs money. Check what the trade prices pull request already does.
2. Trade deals with neighbouring cities: offer, accept, cancel, monthly money, saved with the city.
3. Starting cities and their special rules.
4. Crop seasons and living farms.
5. Building life: ageing, wear, repair and its cost.
6. Hospital growth: more patients, more wings, more ambulances.
7. Policy maker: each policy has a real, tested effect and a cost.
8. The three region packs load and play.
9. Jobs and workers: buildings need workers, workers travel to them, shortages show in the numbers.
10. Happiness by age group (children, adults, elderly) and its effect on growth.
11. Service coverage follows real road distance and traffic, with tests.
12. Economy balance: 50 game years on three sample cities without impossible money or population; write what you changed.

## More jobs (29 December, night)
13. Traffic that is a real puzzle: lanes, turns and signal timing the game sets well by itself, with live rerouting when a road is cut.
14. Public transport as one system: buses, trams, metro and rail with stops, routes, transfers, ridership and ticket income.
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
