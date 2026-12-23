# 30. Seasons by region (V3-704)

## Today
`sim/weather.gd` has four seasons with weather chances and a temperature; only traffic, solar and wind react. Mumbai has the same climate as everywhere.

## Build
- A climate per map or region in data: temperate, cold, hot and wet (Mumbai), dry. Monthly temperature and weather chances per climate.
- **Demand:** cold places need more power in winter (heating); Mumbai and hot places more in summer (cooling); water use rises in hot months. Warn two months ahead. Keep the swing moderate (start at 20%) and exempt small towns.
- **Looks, only if cheap:** grass and tree colour changes and light snow with no new models, off on Low; measure frame time and memory before and after and drop it if they rise noticeably. The demand effect does not depend on this.
- Monsoon flooding stays under "Later".

## Files
`sim/weather.gd`, `sim/utilities.gd`, `data/tuning.json`, new `data/climates.json`, `sim/region_land.gd`, `sim/mumbai_land.gd`, `tests/`.

## Rules for this task
**Not to be started until the owner assigns it** (and never while the PAUSED notice is up). Rules in `sim/` (no drawing), player actions through `CommandBus` with undo, numbers in `data/`, old saves open with no sudden penalty, one plain warning with what to do, a help topic in `sim/help_topics.gd`. New drawing goes in new files with simple original stand-ins (GPT restyles later); never edit files an open GPT pull request changes. Unit tests only, no play testing. If something here does not fit the code, open a `To plan:` issue instead of guessing.
