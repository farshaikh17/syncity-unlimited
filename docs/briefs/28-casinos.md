# 28. Casinos (V3-706)

- A casino (3x3) and a casino resort (5x5): visitors, hotel demand, jobs and tax; raises crime nearby unless police cover it; some residents dislike it (lower happiness within a radius). Unlocks at a population, listed with tourism buildings. A city option can switch it off.
- No playable gambling and no real brands.
- Files: `data/services.json`, `sim/hotels.gd`, `sim/crime.gd`, `sim/neighbourhoods.gd`, `sim/city_options.gd`, `tests/`.

## Rules for this task
**Not to be started until the owner assigns it** (and never while the PAUSED notice is up). Rules in `sim/` (no drawing), player actions through `CommandBus` with undo, numbers in `data/`, old saves open with no sudden penalty, one plain warning with what to do, a help topic in `sim/help_topics.gd`. New drawing goes in new files with simple original stand-ins (GPT restyles later); never edit files an open GPT pull request changes. Unit tests only, no play testing. If something here does not fit the code, open a `To plan:` issue instead of guessing.
