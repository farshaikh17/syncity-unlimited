# OpenCode chat job list

## Rules for all chats
- Take the next unticked job under your name; tick it when pushed.
- Work on your own clone and your own branch; never touch another chat's folder or branch.
- Open a draft pull request into `claude/playtest` when you push; do not merge it.
- Safar judges all looks and is the only one who merges.

## Region chat
1. Build on the finished region rebuild (`claude/region-rebuild`, in `claude/playtest`; do not redo it): check founding and expanding a city work and fix what does not; random region map with real-life geography; better tree models and textures already in the project.
2. Tests for founding and expanding cities.
3. Speed fault S1 in `docs/PLAYTEST-2.md`: find what made Low and Medium slower.

## Faults chat
1. ~~Faults 1 to 6 in `docs/PLAYTEST-2.md`.~~ (done: 1-3 already fixed on playtest; 4 fixed in `sim/growth.gd`; 6 fixed in `sim/utilities.gd` + `sim/mega_projects.gd`; 5 not checked — needs owner input)
2. Test save and load for everything added on 30 December (vehicles, construction animation, new buildings). ← in progress

## Import chat A
- Homes, shops, industry, decorations, textures, bridges, vehicles merge, city model limit, compile fixes; then list missing approved models.

## Import chat B
- Downtown, civic, sports, stations, power, farms, future buildings; then list missing approved models.
