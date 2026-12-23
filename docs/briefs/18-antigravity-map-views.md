# 18. Missing map views (V3-604), owner: Antigravity. The Parking view and a simple Rubbish view are **Goose's** (V3-732, V3-733, brief 34): do not redo them. **Antigravity, after V3-602, V3-603 and V3-733:** water pollution, sewage, piled rubbish.

## Today
`game/info_view_overlay.gd` (`ViewMode`: POWER, WATER, LAND_VALUE, POLLUTION, TRAFFIC, CRIME, POLICE, FIRE, HEALTH, EDUCATION, ZONES, HOMES, FOOT) and the list with legend in `ui/info_view_bar.gd` (label, mode, one plain line, colour key; key V).

## Add, in the same style
- **Water pollution** (from V3-602's layer) and **Sewage** (which buildings are connected).
- **Garbage:** facility reach, how full each landfill is, streets with piled rubbish.
- **Parking:** where parking is short or plenty (`sim/parking.gd`); greyed with a line saying how to switch parking on when it is off.
- **Noise** comes with V3-606: add it there.
- Append new modes at the end of the enum. Colour-blind safe pairs. The list must still fit at 1366x768.

## Files
`game/info_view_overlay.gd`, `ui/info_view_bar.gd`, `tests/`.

## Rules for this task
Rules go in `sim/` (no drawing code there), player actions through `CommandBus` (with undo), numbers in `data/`, old saves must open and behave sensibly. Draw new things with simple stand-ins of your own in **new files**; GPT restyles them later, so do not edit GPT's open files. Add the build card, help topic (`sim/help_topics.gd`) and plain words for every message. The player is a beginner: one clear warning with what to do, never jargon. Test with unit tests; no play testing.
