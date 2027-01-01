# Antigravity list B: break it and fix it (every 3 hours)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.**

**MOVED TO CHATGPT, 31 December. Antigravity and Sakshi's Claude: do not do any job in this list.** Unfinished jobs are now in `docs/CHATGPT-LIST-2.md`, and the speed job (14) is in `docs/ANTIGRAVITY-LIST-A.md`. Sakshi's Claude only combines finished branches. The list below is kept for the job details.

**Read `docs/RULEBOOK.md` first, every run.**

Owner: Safar. Read this file from `main` at the start of every run.

## Rules
- Start from `main`. One branch `ag/<job>` and one draft pull request per job, titled "[hidden] <item>" for items from `docs/HIDDEN-AND-LATER.md`. Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- Claim first: look at the open pull requests and branches. If anyone already has a job, leave it.
- Not yours: menus, screens and panels (ChatGPT 1), land, maps and terrain (ChatGPT, list 4), parks, new buildings and disasters (Antigravity list A), importing models, building preview and undo (OpenCode). Do not design looks: Gemini does.
- Run Godot and the tests before you push. Mark anything you could not run "untested". Do as many jobs per run as you can finish. No run may end with nothing done: when the list is finished, test your own jobs again and fix what fails.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.
- End each run with 4 short lines: Status, PR link, What changed, What is left.

## Jobs, in order
1. Run the whole test suite on `main`; fix every failure and warning that is a real fault.
2. `docs/PLAYTEST-2.md` fault 1: flyover refusals are shown before the player lets go, in plain words. Skip any fault OpenCode already has.
3. Fault 2: coal and oil deposits are visible while the cheat brush is held; find the cause of the lag.
4. Fault 4: zoning 3 low density tiles builds on all that can build; if one cannot, the game says why.
5. Fault 5: find why the view or panel turns when a new road is made.
6. Fault 6: every placed building, including the wind turbine, has a building stage.
7. Save and load: every feature survives a round trip; saves from older versions still load. Add tests.
8. Long run: simulate many game years on large cities; fix crashes, errors in the log and memory leaks.
9. Settings changes and first load never freeze the game; measure and fix the longest stalls.
10. Hundreds of models in one city: find and fix errors and missing files. Do not lower looks.
11. Random input test: every tool used on every kind of tile without errors.
12. Every button and menu item that does nothing: list them, fix those that are not menu design.

## More jobs (29 December, night)
13. A scripted full playthrough test on an empty map up to a large city, checking no errors at any step.
14. A speed report tool: frame cost of ground, water, sky, trees, buildings, cars and interface separately, on three sample cities. Fix clear waste that changes nothing on screen (PLAYTEST-2 S1).
15. Loading: show progress, never a frozen window; measure start and load times.
16. Model checker: every model has near, mid and far files, sits on the ground, faces the road, has textures and a sensible size; write a report.
17. Undo and redo for every tool, with tests (leave bulldoze to OpenCode if it has it).
18. Autosave, several save slots and recovery from a broken save file.
19. Keyboard, mouse and camera faults: stuck keys, clicks passing through panels, camera going under ground.
20. Sound faults: missing, doubled or looping sounds; volume settings obeyed.
21. Every error and warning printed during a long run is fixed or explained.
22. Keep the Windows export working: check the export settings and that no file is missing from it.
