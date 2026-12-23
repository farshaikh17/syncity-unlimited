# 17. Rubbish trucks and landfills that fill up (V3-603), owner: Antigravity

## Today
`sim/civics.gd` `_step_garbage` adds rubbish made (per resident and job), capacity from buildings with a `garbage` field (landfill 4x4, recycling centre 3x3, zero waste tower, waste-to-energy 450) and export to neighbours; the surplus piles up and raises `garbage_stress`. Landfills never fill and no truck exists. Rubbish bags are drawn by `game/fire_view.gd` (`_refresh_bags`).

## Build
- Each landfill holds a **total amount**; what goes there fills it. At 75% warn, at 100% it takes no more (it can be emptied slowly once the city burns or recycles more; demolishing a full one costs money). Recycling and burning reduce what reaches landfill.
- Show how full it is when clicked, and a rising mound.
- **Trucks** drive on roads from the facility to streets and back, like `game/emergency_view.gd` (reuse its route code): more trucks with more funding, fewer in jams. Pictures only; the numbers stay monthly.
- Settings for old saves: landfills start empty.
- The switch "running out" (as for coal and oil, `sim/city_options.gd`) also turns landfill filling off.

## Files
`sim/civics.gd`, `sim/services.gd`, `data/services.json`, `data/tuning.json`, `sim/city_options.gd`, `sim/save_load.gd`, new `game/refuse_view.gd`, `ui/building_info_panel.gd`, `tests/`.

## Rules for this task
Rules go in `sim/` (no drawing code there), player actions through `CommandBus` (with undo), numbers in `data/`, old saves must open and behave sensibly. Draw new things with simple stand-ins of your own in **new files**; GPT restyles them later, so do not edit GPT's open files. Add the build card, help topic (`sim/help_topics.gd`) and plain words for every message. The player is a beginner: one clear warning with what to do, never jargon. Test with unit tests; no play testing.
