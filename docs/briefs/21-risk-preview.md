# 21. Cost, benefits and risks before you confirm (V3-711). Build first: dams, drilling and advisors use it.

## Today
Planning mode (`sim/plan_mode.gd`) tries changes on a copy of the city and gives `cost()`, `upkeep_change()` and `effect()` without spending. Hover text while placing comes from `game/tool_controller.gd` (`_describe_preview` and the other `_describe_*`). **Extend these; do not make a second estimator.**

## Build
- One `sim/consequences.gd` that returns, for a building or action: price, monthly upkeep, benefits (power, water, jobs, visitors, land value, happiness, how many homes reached) and **risks** (name, chance in plain words: low, medium, high, and what would be damaged).
- A small card before confirming big or risky things, with Build and Cancel; the same data in planning mode. Cheap things keep the one-line hover text.
- Risks are computed from the place (height, water, neighbours), never invented text.

## Files
new `sim/consequences.gd`, `sim/plan_mode.gd`, `game/tool_controller.gd`, new `ui/consequence_card.gd`, `tests/`.
## Done
- [ ] Numbers on the card match what happens after building (tested for power, upkeep, price).
- [ ] No money is spent and the city is unchanged until Build.

## Rules for this task
**Not to be started until the owner assigns it** (and never while the PAUSED notice is up). Rules in `sim/` (no drawing), player actions through `CommandBus` with undo, numbers in `data/`, old saves open with no sudden penalty, one plain warning with what to do, a help topic in `sim/help_topics.gd`. New drawing goes in new files with simple original stand-ins (GPT restyles later); never edit files an open GPT pull request changes. Unit tests only, no play testing. If something here does not fit the code, open a `To plan:` issue instead of guessing.
