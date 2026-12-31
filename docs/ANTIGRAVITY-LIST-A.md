# Antigravity list A: the living city (every 2 hours)

**Active again from 1 January: do jobs 15 to 24 only.** Jobs 1 to 14 are done as far as you are concerned: they have pull requests, which Sakshi's Claude is bringing in.

**Read `docs/RULEBOOK.md` first, every run.**

Owner: Safar. Read this file from `main` at the start of every run.

## Rules
- Start from `origin/claude/final`, not `main`. One branch `ag2/<job>` and one draft pull request (into `claude/final`) per job, titled "[hidden] <item>" for items from `docs/HIDDEN-AND-LATER.md`. The old `ag/` branches and their pull requests are not yours: do not push to them or repair them. Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- Claim first: look at the open pull requests and branches. If anyone already has a job, leave it.
- Not yours: menus, screens, panels, land and maps (ChatGPT), the region map and main menu (pull request 731), importing models, combining, speed and every old `ag/` branch (Sakshi's Claude), the model checker (Gemini). Do not design looks: Gemini does.
- Run Godot and the tests before you push. Mark anything you could not run "untested". Do as many jobs per run as you can finish. No run may end with nothing done: when the list is finished, test your own jobs again and fix what fails.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.
- End each run with 4 short lines: Status, PR link, What changed, What is left.

## Jobs, in order: 15 to 24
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
