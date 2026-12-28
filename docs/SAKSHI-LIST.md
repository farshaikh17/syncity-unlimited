# Sakshi's Claude list: how the city looks and moves (technical)

Read this file from `main` at the start of every run. Do the next job not yet done, and as many more as you can finish and test. Owner: Safar.

## Rules
- Technical work only: Gemini designs all looks. ChatGPT owns menus and screens (`docs/CHATGPT-LIST-2.md`); OpenCode owns importing new approved models and the building preview and undo. Do not take their jobs.
- One branch and draft pull request per job. Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- Check first: if the game already does it, test it, note that, and go on.
- Never end a run with nothing to do: when every job is done, test your own finished jobs again in a rendered game, fix what fails, and write what you checked.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.

## Jobs
1. Find why models look hazy, flat and blurry in the game and fix it for all of them without slowing the game (start from pull request 649, docs/CHATGPT-S0-CLARITY.md).
2. Finish upgradable services (pull request 635).
3. Night: building windows light up, signs stay readable, street lamp light spreads softly and wider.
4. Near, mid and far versions of models swap cleanly with no popping; far views stay cheap. Add tests.
5. Trees and plants: reuse the existing tree models everywhere they look right, with natural placing and slight size and turn changes.
6. Decorations (benches, lamps, bins) place themselves along streets and in parks, the player can add or remove them, with a small land value effect and a limit.
7. The city grows by itself from small houses to towers as land value rises, using the approved models that are already in the game.
8. Smoke from industry, fire with fire engines answering, and rain and storm effects, each with an off switch.
9. Trade by real trucks and trains: goods move on the roads and rails, and a jam costs money.
10. Cars, buses, people and animals move naturally: stop at signals and stops, never pass through each other; add tests.
11. Water, beaches and river banks: clean edges and no flickering.
12. Shadows and daylight through the whole day: no black patches, no washed-out noon. Show pictures.
13. Camera: smooth zoom and turn, never goes under the ground, double click moves to a place.
14. Sounds that match what is on screen: traffic, water, parks, factories, construction, following the volume setting.
15. Approved textures (wooden shingle roof, timber board wall, green planted roof) used on the buildings they fit.
16. Bankruptcy, fire and disaster states are clearly visible on the buildings themselves.
17. A repeatable picture tool: the same views of three sample cities, so before and after can be compared.
