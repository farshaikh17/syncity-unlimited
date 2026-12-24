# 19. Fuel refinery, and factories that use our goods (V3-605), owner: OpenCode, chat 3 (moved 24 December)

## Today
`sim/resources.gd`: stocks coal, oil, ore, farmland, gas, steel, plastics, electronics; `GOODS`; prices `BASE_PRICE`; sell modes `off`, `reserve`, `all`; `FUEL` for plants. Processors in `data/utilities.json` have `"recipe": {"in": {}, "out": {}}` (steel mill, plastics plant, electronics factory). Ordinary industry uses none of it. `sim/goods.gd` moves goods to shops.

## Build
- New stock **fuel**; **Fuel Refinery** (processor, 3x3, oil to fuel, polluting), price, sell mode, stock row (`ui/speciality_page.gd` or where stocks are listed: find it).
- Ordinary industrial buildings **may** use steel, plastics and fuel: a city that has them in stock gets a modest bonus (more jobs filled or tax from industry, numbers in data), and pays less than importing. **A city with none loses nothing**: never a new requirement.
- Oil power plants keep burning oil. Buses and trucks cost a little less to run with own fuel (optional).
- Plastics and steel unchanged otherwise. Save and load the new stock; old saves start at zero.

## Files
`sim/resources.gd`, `sim/demand.gd` or `sim/budget.gd` (the bonus only), `data/utilities.json`, `data/tuning.json`, `sim/save_load.gd`, resource stock UI, `tests/`.

## Rules for this task
Rules go in `sim/` (no drawing code there), player actions through `CommandBus` (with undo), numbers in `data/`, old saves must open and behave sensibly. Draw new things with simple stand-ins of your own in **new files**; GPT restyles them later, so do not edit GPT's open files. Add the build card, help topic (`sim/help_topics.gd`) and plain words for every message. The player is a beginner: one clear warning with what to do, never jargon. Test with unit tests; no play testing.
