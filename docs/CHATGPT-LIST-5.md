# ChatGPT list 5: parks, new buildings and disasters (every 5 hours)

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.**

**PAUSED, 29 December: these jobs moved to Antigravity (`docs/ANTIGRAVITY-LIST-A.md`). ChatGPT: do not work on them.**

**Read `docs/RULEBOOK.md` first, every run.**

Read this file from `main` at the start of every run. Work on branch `gpt/parks-buildings` with one draft pull request. Owner: Safar. These jobs are yours alone.

## Rules
- Big runs: finish as many jobs as you can and test, not just one.
- Technical work only: Gemini designs every look. Use approved designs and models (`docs/APPROVED-MODELS.md`), otherwise the game's current plain look.
- Safar: no levels and no unlocking. Everything can be built from the start.
- If git cannot reach GitHub, read and commit through the GitHub connector instead. If Godot is missing, try the official Godot 4.8 download; if that fails too, still write the code and its tests, push, and read the "Godot Headless Tests" result on the pull request at the next run. Mark such work "untested" until it passes. Never end a run with nothing to do.
- Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.
- When every job is done, test your own jobs again, fix what fails and write what you checked.

## Jobs
1. Park tool: drag a park area of any size; grass and paths fill in; add, move, upgrade and remove benches, trees, lamps, fountain, gazebo, playground, gardens and pond.
2. Happiness by age from a park's contents and size, with its reach shown, and a screen of ages and districts that lack something to do.
3. Sports grounds (softball, skate park, athletics, swimming pool and the rest), zoo and botanical garden.
4. Places of worship, court house, city jail, TV and film studio, stock exchange, convention centre, each with cost and benefit.
5. Quick money with a price in happiness or pollution: prison for hire, toxic waste dump, nuclear waste store, military base.
6. A buildable hydro dam, then geothermal and tidal power.
7. Upgrades in parts: passenger station (also freight) to grand station; ferry terminal to car ferry, harbour and cruise port.
8. Disasters system first (read sim/disasters.gd): warning, chosen place and strength, effects, damage, service response, recovery, off switch, tests. Improve forest fire, flood and earthquake.
9. Add volcano, lightning storm, hurricane, tsunami, blizzard, drought, landslide and sinkhole. No robots or monsters.

When every job in this list is done, take items from the "Hidden or half-built" part of `docs/HIDDEN-AND-LATER.md`, following its claim rule.
