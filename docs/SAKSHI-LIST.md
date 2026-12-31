# Sakshi's Claude list: how the city looks and moves (technical)

Read this file from `main` at the start of every run. Runs are every 2 hours. Take big bites: finish as many jobs as you can in each run and test them. Owner: Safar.

## Rules
- Technical work only: Gemini designs all looks. ChatGPT owns menus and screens (`docs/CHATGPT-LIST-2.md`); OpenCode owns importing new approved models and the building preview and undo. Do not take their jobs.
- One branch and draft pull request per job. Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- Check first: if the game already does it, test it, note that, and go on.
- Never end a run with nothing to do: when every job is done, test your own finished jobs again in a rendered game, fix what fails, and write what you checked.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.

## Jobs
1. Models must look in the game like their own preview pictures, on the LOWEST graphics setting. Safar saw the first fix (pull request 656): better, but wants much more; the target is the third (preview) picture. Continue on that pull request. Check what else loses detail, for example OwnerBuildingBake keeping only two textured surfaces and muting the rest, texture size and compression, mesh distance swaps, lighting and tone. Do not hold back quality for speed: Safar says speed work comes later. Show before, after and preview for several different buildings.
2. Make room for hundreds, later thousands, of building models: a folder-driven catalogue (drop in a model with a small description file and it appears, with size, wealth, density and type), checks that reject broken files, and no hand-written list per building. Test with many models.
3. Rich and poor areas look clearly different (buildings, gardens, street life), and separately density follows the locality and the transport it has: dense only where roads and transit can carry it.
4. Finish upgradable services (pull request 635).
5. Night: building windows light up, signs stay readable, street lamp light spreads softly and wider.
6. Near, mid and far versions of models swap cleanly with no popping; far views stay cheap. Add tests.
7. Trees and plants: reuse the existing tree models everywhere they look right, with natural placing and slight size and turn changes.
8. Decorations (benches, lamps, bins) place themselves along streets and in parks, the player can add or remove them, with a small land value effect and a limit.
9. The city grows by itself from small houses to towers as land value rises, using the approved models that are already in the game.
10. Smoke from industry, fire with fire engines answering, and rain and storm effects, each with an off switch.
11. Trade by real trucks and trains: goods move on the roads and rails, and a jam costs money.
12. Cars, buses, people and animals move naturally: stop at signals and stops, never pass through each other; add tests.
13. Water, beaches and river banks: clean edges and no flickering.
14. Shadows and daylight through the whole day: no black patches, no washed-out noon. Show pictures.
15. Camera: smooth zoom and turn, never goes under the ground, double click moves to a place.
16. Sounds that match what is on screen: traffic, water, parks, factories, construction, following the volume setting.
17. Approved textures (wooden shingle roof, timber board wall, green planted roof) used on the buildings they fit.
18. Bankruptcy, fire and disaster states are clearly visible on the buildings themselves.
19. A repeatable picture tool: the same views of three sample cities, so before and after can be compared.

When every job here is done, take items from the "Hidden or half-built" part of `docs/HIDDEN-AND-LATER.md`, following its claim rule.

## After combining: speed (31 December)
Do this once the finished branches are combined into `claude/final`. It is yours alone; ChatGPT does not do it.
Branch `gpt/speed`, from `origin/claude/final`, with its own draft pull request. Read `docs/TECHNICAL-FINISH.md` there first and do not redo the speed work already done on 30 December.
- Target: 30 frames a second with a large city on an Intel UHD laptop at 1920x1080.
- A one-click speed report in the game that Safar can run and send back. It shows the frame rate and what is slow: ground, water, sky, trees, buildings, cars and interface separately, on three sample cities.
- Do not lower how close-up views look. If anything looks different, show before and after with 👀 LOOK AT THIS.
- Known lead: about 2,000 draw calls at 37,000 people (budget 1,000), from 123 different models in one city.
- If you cannot measure the real frame rate, say so, and ask Safar to run the report.
This includes job 14 of `docs/ANTIGRAVITY-LIST-B.md`.
