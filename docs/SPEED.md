# Speed of Syncity (owner: the "Make Syncity run smoothly" thread)

Target: 30 fps or more on Low and Medium in a busy city on Safar's laptop (Intel UHD, i7-10510U, 16 GB, 1920x1080).

## Honest limits of these numbers
- The cloud machine has no graphics card. Draw calls, triangles and object counts are the same on every computer, so they are reported.
  **Frame rates from the cloud (software renderer) mean nothing for the laptop and are NOT reported as such.**
  The last frame rates measured on the laptop itself were on 28 December (empty map: Low about 19, Medium 16, High 6, Very high 3).
  Nothing has been measured on the laptop since. Safar's own speed test (Settings) is the only real measure.
- The cloud copy is imported with texture compression OFF (as CI does, to save hours), so **texture and video memory here are higher than
  in the real Windows build** and must not be compared with the build's 1.53 GB. Use them only to compare two runs of the same kind.
- Pictures were counted at 640x360 (same scene, smaller window, because a software renderer needs about 15 minutes per city at 1920x1080).
  Counts may differ slightly from a 1920x1080 window because level of detail can depend on screen size.

## Measured on 2 January 2027 (claude/final at 55159ecff), `tools/draw_budget.gd`, worst of four directions, over the densest part
City: `grown_union_harbor.city`, 32,971 people, 1,931 buildings. Limit per picture: 1,000 draw calls, 700,000 triangles (shadows included).

| Zoom (camera distance) | Low draws | Low triangles | Medium draws | Medium triangles |
|---|---:|---:|---:|---:|
| 1 (50 m) | 340 | 599,831 | 419 | 681,027 |
| 2 (95 m) | 444 | 700,068 (over) | 505 | 606,160 |
| 3 (180 m) | 649 | 812,689 (over) | 722 | 830,195 (over) |
| 4 (340 m) | 664 | 673,228 | 698 | 709,265 (over) |
| 5 (640 m) | 482 | 465,851 | 594 | 501,219 |
| 6 (1200 m) | 492 | 521,899 | 600 | 559,081 |

Small city, `sample_large.city` (722 people, 252 buildings), Medium: 305 to 519 draw calls, 402,399 to 624,998 triangles, all within budget.

Memory (compression off, see above): union harbor Low: video 1,058 MB (textures 797 MB); Medium: video 559 MB (textures 341 MB).
The two differ a lot for reasons not yet found (which detailed models happen to be loaded when the run ends); treat as noisy.

### What this says
1. **Draw calls are not the problem** (at most 722 of 1,000). The old worry of about 2,000 calls is gone after the grouping work.
2. **Triangles are the problem** in a 33,000-person city from 95 m to 340 m: up to 830,000 against 700,000. Low is hardly cheaper than Medium
   (812k against 830k at 180 m), so the Low preset saves little geometry; its savings are shadows (0 on Low), resolution and effects.
3. Buildings are the biggest block of triangles at 180 m (about 450,000 of 830,000 in the parts list); then trees, roads, cars.
4. The per-part list from `draw_budget.gd ... parts` is **not reliable** (it hides one node after another without restoring the counts
   between frames, so every line contains noise). Do not use it to rank parts until that tool is fixed.

## Ten most expensive things (by the counts above, not by laptop time)
Buildings' middle-distance models, trees/nature, road meshes, cars, shadows (Medium and up: about 20 to 30 percent of draws and up to 200k
triangles), ground map, overlays (each view mesh adds a few draws), weather particles, menus (not drawn in 3D; not measured),
game rules (see job 3). Rank by laptop time is **not known**.

## Limits for new models and features (plain words, for the other AIs)
- A close-up model: at most 60,000 triangles. A far copy: at most 2,000 triangles and built from the model's own colours.
- Only 200 detailed models are held at once; load them one file at a time (Godot 4.8 can freeze for good with several background loads).
- Middle-distance building triangles per picture: at most 350,000 (times the quality factor). Close: at most 32,000.
- A picture at any of the six zoom steps on Medium: at most 1,000 draw calls and 700,000 triangles.
- A new view or overlay must draw with one MultiMesh or one merged mesh, not one node per item.
- Textures of 512 px and above must be compressed (BC7) in the real import.
- Game day: the slowest day in a 50,000-person city at most 90 ms; the longest single stall at most 45 ms.
- Guard: `tests/test_speed_guard.gd` fails when the data limits above are raised. `tools/draw_budget.gd <save> <quality>` checks the real counts on a computer that can draw.
  Run it before a change that adds models or views: `DRAW_W=640 xvfb-run -a godot --path . --script res://tools/draw_budget.gd -- res://assets/showcase/grown_union_harbor.city 1`.

## Jobs 5 and 6 (already in the game, read in code, not played here)
- First start picks a level by graphics adapter (`GameSettings.preset_for_adapter`: integrated starts on Medium).
- `GraphicsApplier` + `QualityGovernor` lower render scale, shadows and fine detail step by step when the frame rate stays low (switchable in Settings).
- `game/speed_test.gd` is the in-game speed test (three views per level, 1% lows, best level). Not yet brought up to the one-screenshot result screen asked for.
