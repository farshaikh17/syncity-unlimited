# 26. Dams, floods, flood walls and geothermal (V3-703). After brief 21.

## Today
Floods are a random disaster over low land (`sim/disasters.gd`, with 3 days' warning). Rivers lie at sea level (`sim/land_gen.gd`). Power plants are in `data/utilities.json`.

## Build
- **Hydro dam** across a river: large steady power, a reservoir, water supply. Where rivers are flat, say what the map needs (hills or a valley) and offer it only where it fits; if the rivers cannot hold a height difference today, open a `To plan:` issue before changing terrain.
- **Risk:** a dam sited badly or left unpaid can fail and flood downstream. The preview (brief 21) shows the chance and which homes are at risk; a warning comes first; a switch turns dam failure off.
- **Flood walls and levees** drawn like a road; rain floods and dam floods stop at them. Seasons raise river risk.
- **Geothermal plant:** steady clean power, only on marked hot ground.

## Files
`sim/disasters.gd`, `sim/utilities.gd`, `data/utilities.json`, new `sim/dams.gd`, new `game/dam_view.gd`, `sim/city_options.gd`, `tests/`.

## Rules for this task
**Not to be started until the owner assigns it** (and never while the PAUSED notice is up). Rules in `sim/` (no drawing), player actions through `CommandBus` with undo, numbers in `data/`, old saves open with no sudden penalty, one plain warning with what to do, a help topic in `sim/help_topics.gd`. New drawing goes in new files with simple original stand-ins (GPT restyles later); never edit files an open GPT pull request changes. Unit tests only, no play testing. If something here does not fit the code, open a `To plan:` issue instead of guessing.
