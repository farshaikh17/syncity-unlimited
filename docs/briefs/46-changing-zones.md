# 46. V3-803: changing zones (first release)

The owner wants to remove a zone, raise density from low to medium to high on land already zoned, and bulldoze where needed.

Today: painting another density over zoned land goes through `_paint_zone_rect`, and `sim/growth.gd` replaces buildings upward over time. There is no de-zone tool: only the bulldozer clears a zone, and it takes roads, pipes and services with it.

## Build
- A **de-zone** tool in the toolbar that clears only the zone: roads, pipes, power lines and services stay.
- Decide what happens to a standing building when its zone is removed, lowered in density or changed in type, and **say it on screen** (and in a help topic) before or as it happens.
- Undo works for every one of these.
- Check that raising density on a built-up area really leads to taller buildings, and fix it if not.

## Tests
Up, down, change of type and removal, each with and without buildings, and undo for each.
