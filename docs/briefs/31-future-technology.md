# 31. Unlockable technology and top upgrades (V3-700, V3-701). After brief 21.

## Today
Future buildings open at 8,000 people or from the start (`sim/city_options.gd`). Fusion is the top after nuclear. Resources can be switched never to run out (`sim/resources.gd`). Every power plant and mine has at least one upgrade (`data/extensions.json`). `sim/cheats.gd` has `unlock_everything`.

## Build
- **Branches:** nuclear, solar, wind, hydro, mining, oil, industry, water. A goal opens a branch (for nuclear: heavy nuclear use for some years opens fusion), then a **research centre** (new building) researches it over months, costing money and power.
- **Unlimited top steps** for every resource that can run out: deep mantle drilling (ore and coal), the same for oil and gas; very expensive, power-hungry, small earthquake risk (preview from brief 21, switchable off). Farmland never runs out already.
- **Top upgrade** for solar, wind and hydro (and anything without one).
- **Cheat menu:** unlock each branch on its own, and all.
- Old saves keep whatever they have already built or unlocked.

## Files
new `sim/research.gd`, `data/extensions.json`, `data/utilities.json`, `data/services.json`, new `data/research.json`, `sim/resources.gd`, `sim/cheats.gd`, `ui/cheat_panel.gd`, new `ui/research_panel.gd`, `tests/`.

## Rules for this task
**Not to be started until the owner assigns it** (and never while the PAUSED notice is up). Rules in `sim/` (no drawing), player actions through `CommandBus` with undo, numbers in `data/`, old saves open with no sudden penalty, one plain warning with what to do, a help topic in `sim/help_topics.gd`. New drawing goes in new files with simple original stand-ins (GPT restyles later); never edit files an open GPT pull request changes. Unit tests only, no play testing. If something here does not fit the code, open a `To plan:` issue instead of guessing.
