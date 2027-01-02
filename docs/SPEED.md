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

## Measured on 2 January 2027 (claude/final), `tools/draw_budget.gd`, worst of four directions, over the densest part
City: `grown_union_harbor.city`, 32,971 people, 1,931 buildings, Medium. Limit per picture: 1,000 draw calls, 700,000 triangles (shadows included).

**UNCONFIRMED (2 Jan evening): two pictures taken with the same camera aim showed empty land, not the city, so it is not proven that these counts were taken looking at the city centre. Redo after the camera aim is fixed (docs/progress/speed.md).**

**Settled picture (the tool now waits until every detailed building model the camera asked for has loaded; this is what a player sees after a few seconds):**

| Zoom (camera distance) | Draw calls | of which shadows | Triangles | Within budget |
|---|---:|---:|---:|---|
| 1 (50 m) | 167 | 33 | 269,954 | yes |
| 2 (95 m) | 696 | 52 | 420,056 | yes |
| 3 (180 m) | **1,075** | 70 | 577,404 | NO (draw calls) |
| 4 (340 m) | **1,083** | 43 | 570,383 | NO (draw calls) |
| 5 (640 m) | 482 | 74 | 427,885 | yes |
| 6 (1200 m) | 494 | 80 | 469,799 | yes |

Video memory at the end of that run (compression off, see above): 1,937 MB, of which textures 1,653 MB. The real build compresses textures, so the
real figure is lower; not measured here.

**Unsettled pictures (first 6 frames after the camera moves, models still loading; earlier tool version, shown so nobody trusts them again):**
Low 340 to 664 draws and up to 812,689 triangles; Medium 419 to 722 draws and up to 830,195 triangles; High up to 989 draws and 1,187,091 triangles.
These counted far copies and half-loaded models, not the settled city.

Small city, `sample_large.city` (722 people, 252 buildings), Medium, unsettled: 305 to 519 draws, 402,399 to 624,998 triangles.

### What this says
1. **Draw calls are the problem in the middle distance (180 m and 340 m: 1,075 and 1,083 against 1,000).** Every loaded detailed model is its own
   set of draws. Triangles are fine once settled (at most 577k).
2. While models are still loading (after moving the camera far) the picture holds many far copies and more triangles; the load is one file a frame.
3. Where the draw calls come from at 180 m is not yet split by part; the per-part list of `draw_budget.gd ... parts` is **not reliable**
   (it does not wait for loads between parts). Next step: make `parts` settle like the main count, then merge draws of the detailed models
   (one MultiMesh per model and detail level already exists; the count of distinct models in view is what grows) in `game/owner_building_layer.gd`
   once the freeze repair there is merged.
4. Lowering `mid_tri_budget` from 350,000 to 250,000 was tried on the unsettled measure and made triangles go UP (far copies cost more than mid
   models); reverted. Do not lower it without measuring settled.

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

## Job 3: game rules, month-end day (measured 2 January, `tools/slow_days.gd`, 50,000-person benchmark city)
Before: the day-30 (month end) day took 133 ms on average, about twice any other day, in four slices of up to 51 ms; a one-off 108 ms slice in the first month.
Cause (per call, ms): budget income 40 (of which harvest 20, specialisations 9 to 11, freight 7 to 8), city-wide checks `wide.step_month` 22 to 31
(achievements 7 to 14, season warning 12), beach count `waterfront.step_month` 26, tax sum 10, history 11, and in the first month only
`road_wear.step_month` 110 (first wear and accident set-up; not yet fixed).
Change (only in the day-sliced month; the old one-go month is unchanged): the beach count runs on day 20 (for next month's season), the achievement
and season checks on day 23, the tax sum on day 22. Result in one quiet run: day 30 about 100 ms (from 133), longest slice 40 ms; the
longest-share check (45 ms) passed in one run and failed with 46.4 ms in another. The whole-day check (90 ms) is **still not met**:
121 to 135 ms in the test on this noisy machine (it was 170 before), and days 17 to 19 (land value rows) are now as heavy as day 30.
Next: spread the land-value rows of days 17 to 19 over more days; cheapen `LivingFarms.settle_harvest`; find the first-month `road_wear` one-off.

## Job 4: loading, memory and the size of the Windows game (read in the repository, 2 January; NOT measured or changed)
- The repository holds 40,537 PNG and about 17,000 JPG texture files under assets/models/owner (1.56 GB PNG), next to 2.32 GB of .glb models.
  Of about 79,000 texture import files, 67,312 use `compress/mode=0` (lossless, not VRAM-compressed) and 11,919 use mode 2 (VRAM compressed).
  A sample of 400 of the mode 0 ones: 85 percent are 256 px, 12 percent 128 px or smaller, 2 percent 512 px; about 14 KB each as a file.
- So the big texture group is small textures kept lossless. Switching them to VRAM compression (BC7) would cut the video memory about 4 times
  (a 256 px picture with mip levels is about 350 KB uncompressed, about 87 KB in BC7), but a BC7 file is larger on disk than a 14 KB lossless
  one, so it would **not** make the download smaller and it changes how textures look slightly. Making the download smaller needs the
  extracted copies removed (branch oc/texture-copies-wip, unmerged, not checked) or fewer copies per model.
- No Windows export template is installed in the cloud box, so the packed size cannot be measured here. Nothing was changed for job 4.

## Jobs 5 and 6 (2 January)
- Job 5 is already in the game (first-start preset by graphics adapter, governor that lowers hidden costs, switch in Settings). Not changed.
- Job 6: the result panel now shows a short result first (recommended quality, one line per quality with its slowest view and its slowest moments),
  small enough for one screenshot. "Copy result" still copies every view. Tested in tests/test_speed_test.gd. It tests the player's own city,
  not an empty map plus a busy city; that part of the brief is not done.
