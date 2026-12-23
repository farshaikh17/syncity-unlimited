# 16. A real sewage system (V3-602), owner: Antigravity

## Today
Power and water flood-fill from sources along lines and pipes (`sim/utilities.gd`, `data/utilities.json`, `HOOKUP_TILES` 3). A big city's water turns dirty and `water_treatment` (3x3, `"cleans": true`) fixes it (`sim/civics.gd`, `dirty_water` lowers health by `water_penalty`). There are no sewer pipes or sewage plants, and water itself is not polluted.

## Build
- **Sewage made** by every occupied building, in the same units as water used. **Sewer pipes** (like `water_pipe`; to stay simple, a water pipe laid from 24 December on carries both, so the player lays one thing) with the same road hook-up rule.
- **Sewage outlet** (1x1, on a shore, cheap, pollutes the water around it) and **sewage treatment plant** (3x3, costly, cleans, small air pollution). Capacity, cost and upkeep in `data/utilities.json`; budget department `water`.
- **Water pollution** layer like the air layer (`sim/pollution.gd`): spreads from outlets and heavy industry along water tiles, decays slowly. A pump or water works drawing dirty water gives dirty water unless treated.
- Too little sewage capacity: warning, lower health and desirability, growth of higher densities held back. **Small towns are exempt** (as with garbage self-help) so the start stays easy. Existing saves: exempt until the player builds or passes the threshold, with a notice.
- Buy and sell with neighbours like other utilities (`sim/neighbours.gd`) is optional.

## Files
`sim/utilities.gd`, `sim/civics.gd`, `sim/pollution.gd`, `data/utilities.json`, `data/tuning.json`, `sim/command_bus.gd`, `sim/save_load.gd`, `ui/toolbar.gd`, new `game/sewage_view.gd`, `tests/`.

## Done
- [ ] Sewage flows only to connected plants; capacity shared like water.
- [ ] Outlet pollutes, plant does not; a dirty intake shows.
- [ ] Old save loads with no sudden penalty.

## Rules for this task
Rules go in `sim/` (no drawing code there), player actions through `CommandBus` (with undo), numbers in `data/`, old saves must open and behave sensibly. Draw new things with simple stand-ins of your own in **new files**; GPT restyles them later, so do not edit GPT's open files. Add the build card, help topic (`sim/help_topics.gd`) and plain words for every message. The player is a beginner: one clear warning with what to do, never jargon. Test with unit tests; no play testing.
