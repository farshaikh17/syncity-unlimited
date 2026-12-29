# ChatGPT list 4: land, maps and region (every 3 hours)

**Read `docs/RULEBOOK.md` first, every run.**

Read this file from `main` at the start of every run. Work on branch `gpt/land-maps` with one draft pull request. Owner: Safar. These jobs are yours alone.

## Rules
- Big runs: finish as many jobs as you can and test, not just one.
- Technical work only: Gemini designs every look. Use approved designs and models (`docs/APPROVED-MODELS.md`), otherwise the game's current plain look.
- Safar: no levels and no unlocking. Everything can be built from the start.
- If git cannot reach GitHub, read and commit through the GitHub connector instead. If Godot is missing, try the official Godot 4.8 download; if that fails too, still write the code and its tests, push, and read the "Godot Headless Tests" result on the pull request at the next run. Mark such work "untested" until it passes. Never end a run with nothing to do.
- Never merge, never force-push, never weaken or delete a test, keep old saved cities loading.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.
- When every job is done, test your own jobs again, fix what fails and write what you checked.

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

When every job in this list is done, take items from the "Hidden or half-built" part of `docs/HIDDEN-AND-LATER.md`, following its claim rule.
