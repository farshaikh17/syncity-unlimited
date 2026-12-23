# 29. Nature sanctuaries, wildlife and forestry (V3-710). After brief 24.

- The player paints a forest or wetland as a **sanctuary**: only paths, visitor centre, watch towers and ranger station may be built; removing it costs and upsets people.
- Forestry service: ranger station and trucks (pictures), lowers forest fire spread (`sim/fires.gd`, `sim/disasters.gd`).
- Visitors walk in and out; tourism and hotel demand rise; nature-loving residents move near (brief 24), others complain of animals.
- A few animals as cheap pictures (none on Low).
- Files: new `sim/sanctuaries.gd`, `sim/command_bus.gd`, `sim/land_value.gd`, `sim/hotels.gd`, new `game/wildlife_view.gd`, `tests/`.

## Rules for this task
**Not to be started until the owner assigns it** (and never while the PAUSED notice is up). Rules in `sim/` (no drawing), player actions through `CommandBus` with undo, numbers in `data/`, old saves open with no sudden penalty, one plain warning with what to do, a help topic in `sim/help_topics.gd`. New drawing goes in new files with simple original stand-ins (GPT restyles later); never edit files an open GPT pull request changes. Unit tests only, no play testing. If something here does not fit the code, open a `To plan:` issue instead of guessing.
