# 24. Empty land gains or loses value, and shows it (V3-709)

## Today
`sim/land_value.gd` works monthly on a coarse map; land within 4 tiles of water gets +40; busy roads and pollution lower it. Empty plots look alike wherever they are.

## Build
- Empty and zoned-waiting plots take value from their surroundings: power plants, landfill, sewage, noise, industry lower it; parks, water, views, forest, good transport raise it.
- **Seen:** 3 states of empty ground (neglected with weeds and litter; plain; well kept with grass and flowers), drawn cheaply in a new view file (instanced, nothing on Low).
- **Residents differ:** near forests some homes complain of animals and insects (lower value for them), nature lovers like it and move there (higher). Store a simple taste share per district.
- Land value view shows the reason when a plot is clicked.

## Files
`sim/land_value.gd`, `sim/neighbourhoods.gd`, new `game/plot_view.gd`, `ui/building_info_panel.gd`, `data/tuning.json`, `tests/`.
## Done
- [ ] A plot by a coal plant is worth less than one by a park, and looks it.
- [ ] No noticeable cost per frame (state triangles and draw calls).

## Rules for this task
**Not to be started until the owner assigns it** (and never while the PAUSED notice is up). Rules in `sim/` (no drawing), player actions through `CommandBus` with undo, numbers in `data/`, old saves open with no sudden penalty, one plain warning with what to do, a help topic in `sim/help_topics.gd`. New drawing goes in new files with simple original stand-ins (GPT restyles later); never edit files an open GPT pull request changes. Unit tests only, no play testing. If something here does not fit the code, open a `To plan:` issue instead of guessing.
