# Review: roads, traffic and transport (23 Dec 2026)

Tested on main at 966bbb9 (after PR 111), except where marked "older build" (b15bb50, a few hours earlier).
The older build's full test suite passed. "Ran" means tested in the running game code. "Read" means seen in the code only.

## Works
- Straight, curved, bent and free-angle roads. Curves are visible from above and look smooth (ran, picture, older build).
- A highway bridge over an avenue: both keep working, also after saving and loading (ran).
- Diamond interchange: every turn works if the highway is continued from the right tile, see problem 2 (ran). Cloverleaf and trumpet are new, not tested yet.
- One-way roads, stop signs, traffic lights, roundabouts, truck bans, "worst junctions" list (exist; one-way, lights, stops and roundabouts ran).
- Widening a road in place keeps its buildings (ran).
- Bus, tram and metro lines take riders off the road (ran). Two metro lines carried 4,736 rides a day in a 19,400 person city (older build).

## Broken or missing, most important first
1. **New roads silently cut old ones (ran).** A street drawn under a bridge breaks the bridge. A ground highway across an avenue, or a street across a highway, cuts the road it crosses. No warning, and the hint says it is fine.
2. **Continuing a highway from the end of an interchange or bridge disconnects it (ran).** Roads now snap to that end tile, so this is what most players will do.
3. **A bypass does nothing (ran).** 400 workers from one street all took the same road (100 % full) while an equal second road stood empty (0 %). Everyone on a street is routed as one group.
4. **Jams barely matter (ran, older build).** With 336 % on the worst road and 37 of 62 roads over their limit, the average commute was 1.05 minutes; with roads ten times wider it was 0.94. Cutting all road capacity to a quarter for a year lowered population by 5 % (20,156 against 21,212).
5. **Nobody drives home (read).** Cars only run from home to work, morning and evening alike. Rush hour changes only how many are drawn.
6. **Jams can't be seen (read).** Cars never slow down or queue on a full road.
7. **A roundabout on a crossroads doesn't work (ran, picture).** The old roads stay inside it and cars drive straight through the island.
8. **No bus lanes and no lane control (read).** Both are on the owner's must-have list.
9. **Bridges and tunnels are too limited (ran).** No tunnel under a road, no bridge over a junction, over two roads side by side, or over another bridge.
10. **Few routes stand for the whole city (ran).** All freight uses 8 routes. Factories send no trucks if there are no shops, and none go to ports or neighbours (read).
11. **Public transport (read).** No changing between lines, and only commuters ride; shoppers and pupils never do. No lines to neighbouring cities.
12. **Highways are one tile with both directions (ran).** Two one-way highways side by side join at every tile, so real twin carriageways aren't possible without a gap.

## Build order
Fix 1, 2 and 7 together; then 3, 4, 5 and 6 (what makes traffic a puzzle); then bus lanes and lane control; then 9, 11, 10, 12; then futuristic transport.
