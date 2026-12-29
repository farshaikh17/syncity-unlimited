# Antigravity list A: the living city (every 2 hours)

**Read `docs/RULEBOOK.md` first, every run.**

Owner: Safar. Read this file from `main` at the start of every run.

## Rules
- Start from `main`. One branch `ag/<job>` and one draft pull request per job, titled "[hidden] <item>" for items from `docs/HIDDEN-AND-LATER.md`. Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- Claim first: look at the open pull requests and branches. If anyone already has a job, leave it.
- Not yours: menus, screens and panels (ChatGPT 1), land, maps and terrain (ChatGPT, list 4), parks, new buildings and disasters (ChatGPT, list 5), importing models, building preview and undo (OpenCode). Do not design looks: Gemini does.
- Run Godot and the tests before you push. Mark anything you could not run "untested". Do as many jobs per run as you can finish. No run may end with nothing done: when the list is finished, test your own jobs again and fix what fails.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.
- End each run with 4 short lines: Status, PR link, What changed, What is left.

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
10. Happiness by age group (children, adults, elderly) and its effect on growth. Leave the park feature code to list 5.
11. Service coverage follows real road distance and traffic, with tests.
12. Economy balance: 50 game years on three sample cities without impossible money or population; write what you changed.
