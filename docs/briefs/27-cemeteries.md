# 27. Cemeteries and crematoriums (V3-707). After brief 23.

- Deaths (brief 23) need places: cemetery (3x3, fills up, quiet green, lowers value a little next door), crematorium (2x2, no filling, some smoke). Hearses as pictures only. Without places: one warning, lower health. Small towns exempt, as for rubbish.
- Religion-neutral stand-ins of our own.
- Files: `sim/services.gd`, `data/services.json`, `sim/civics.gd`, `tests/`.

## Rules for this task
**Not to be started until the owner assigns it** (and never while the PAUSED notice is up). Rules in `sim/` (no drawing), player actions through `CommandBus` with undo, numbers in `data/`, old saves open with no sudden penalty, one plain warning with what to do, a help topic in `sim/help_topics.gd`. New drawing goes in new files with simple original stand-ins (GPT restyles later); never edit files an open GPT pull request changes. Unit tests only, no play testing. If something here does not fit the code, open a `To plan:` issue instead of guessing.
