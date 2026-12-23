# 20. Noise (V3-606), owner: Antigravity

## Today
Not simulated. The help text already says industry makes smoke and noise. Air pollution is a monthly 4x4 coarse diffusion (`sim/pollution.gd`); land value and happiness read pollution (`sim/land_value.gd`, `sim/neighbourhoods.gd`).

## Build
- A noise layer computed monthly the same coarse, cheap way (spread the rows over days as pollution does; keep big maps fast, see brief 15): road traffic by volume and road kind, rail and high-speed lines, flyovers (higher spreads further), industry, airport, seaport, stadium and events. Tunnels and metro under ground make none.
- **Quietening:** trees, parks, planted medians, distance, pedestrian streets.
- Effect: homes near noise lose some land value and happiness; shops and industry hardly care. Keep it gentle so existing cities do not collapse: state the numbers.
- **Map view** "Noise" (quiet to loud) in `game/info_view_overlay.gd` and `ui/info_view_bar.gd`, and a line in the neighbourhood page.

## Files
new `sim/noise_pollution.gd`, `sim/land_value.gd`, `sim/neighbourhoods.gd`, `sim/sim_world.gd`, `data/tuning.json`, the two view files, `tests/`.

## Rules for this task
Rules go in `sim/` (no drawing code there), player actions through `CommandBus` (with undo), numbers in `data/`, old saves must open and behave sensibly. Draw new things with simple stand-ins of your own in **new files**; GPT restyles them later, so do not edit GPT's open files. Add the build card, help topic (`sim/help_topics.gd`) and plain words for every message. The player is a beginner: one clear warning with what to do, never jargon. Test with unit tests; no play testing.
