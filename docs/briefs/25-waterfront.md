# 25. A waterfront people use (V3-705). V3-607 (seaport on the shore) first; better with brief 24.

## Today
Sandy low shore is scenery (`sim/land_gen.gd`). Seaport and cruise berth exist (`data/services.json`, `extensions.json`); land near water is worth more; no leisure from water.

## Build
- **Drawn along the shore like a road:** beach, promenade, riverfront walk, each with a price per tile and upkeep. Marina (on shore, boats), piers, lifeguard post, cafes.
- People go there (visible, more in summer), with happiness, visitors and tourism; polluted water (V3-602) closes a beach, with a warning.
- **Sea view:** homes that see water gain value; tall buildings in front reduce it. Sea-view homes grow dear and push poorer households out unless affordable housing (`sim/housing.gd`, council homes) is near.
- Cruise ships and marinas add to tourism and hotels (`sim/hotels.gd`).

## Files
new `sim/waterfront.gd`, `sim/land_value.gd`, `sim/housing.gd`, `sim/hotels.gd`, `sim/command_bus.gd`, `data/services.json`, new `game/waterfront_view.gd`, `ui/toolbar.gd`, `tests/`.
## Done
- [ ] Nothing can be drawn away from water; undo works.
- [ ] Value and happiness change as stated, with numbers in data.

## Rules for this task
**Not to be started until the owner assigns it** (and never while the PAUSED notice is up). Rules in `sim/` (no drawing), player actions through `CommandBus` with undo, numbers in `data/`, old saves open with no sudden penalty, one plain warning with what to do, a help topic in `sim/help_topics.gd`. New drawing goes in new files with simple original stand-ins (GPT restyles later); never edit files an open GPT pull request changes. Unit tests only, no play testing. If something here does not fit the code, open a `To plan:` issue instead of guessing.
