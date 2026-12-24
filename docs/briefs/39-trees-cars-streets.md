# 39: Trees, cars and streets that look finished (V3-815 to V3-817)

**24 December, later: Antigravity does these now, not GPT (brief 41).**

**GPT builds all three** (changed 24 December).

For the first release (the owner, 24 December: no half-finished look). Same way of working as `38-blender-buildings.md`: Blender scripts, finished `.glb` files in the game, own designs or CC0, compared with real photographs before you show it.

Start from `origin/claude/project-thread-91b2xh` while it is not yet in `main`; it has a first tree and car in `tools/showcase_tree.gd` and `tools/showcase_car.gd` for reference only.

| Task | What | Files |
|---|---|---|
| V3-815 | Trees: at least four kinds that look like trees close and far, used everywhere trees stand | `tools/blender/make_trees.py`, `game/tree_models.gd` |
| V3-816 | Cars and buses: rounded shapes, wheels and glass, several colours and types | `tools/blender/make_vehicles.py`, `game/vehicle_models.gd` |
| V3-817 | Streets close up: asphalt, markings, pavements, kerbs, lamps (textures are in `assets/textures/`) | `game/road_mesh_builder.gd`, `game/shaders/road_surface.gdshader` |

One task, one pull request, with pictures close, at play height and far. Keep Low and Medium within 1,000 draw calls and 700,000 triangles.
