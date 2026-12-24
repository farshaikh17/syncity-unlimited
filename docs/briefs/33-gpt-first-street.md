# 33. One finished street with free art (V3-721, continues V3-161), owner: GPT

**24 December: no longer GPT's. Do not work on this.**

One street of the showcase block (brief 02) as good as it can be. **Nothing is spread to the rest of the city until the owner approves the pictures.**

1. Finish #320 (the fixed scene and cameras) and take **before** pictures.
2. **The art is in `assets/textures/` (V3-720, merged)**: ground, then trees, then wall, roof and road surfaces through the existing shaders (`terrain_ground`, `foliage`, `building_facade`, `road_surface`). Keep one material per batch (texture arrays), no new draw calls. Reuse what was good in #225.
3. Then cars: no free realistic ones were found, so improve our own car shapes.
4. **After** pictures at the same cameras, side by side, and triangles, draw calls and texture memory before and after. Low must still run on Intel UHD graphics: give Low plain or smaller textures.

## What came in
- 26 folders, 1K, ambientCG and Poly Haven, all CC0 (`assets/CREDITS.md`). `brick_02` is the yellow brick and `paving_02` a red brick pattern; `brick_01`, `brick_03` and `rock_01` are **stone blocks**, not brick.
- **No tree models** and no grass cut-outs. Build trees ourselves from `bark_01`, `bark_02` or `tree_bark_ph_*` on the trunks and clumps of `leaf_cutout_01` (maple) and `leaf_cutout_02` (round leaf) as crossed cards, with alpha scissor (not blending), mid and far versions, within brief 32's triangle limits. If you know a clearly better free way (CC0, no sign-up), say so in the pull request before using it.
- Check the normal maps light the right way (Godot expects the OpenGL direction); if bumps look sunken, flip the green channel in the import settings.

Do not edit `assets/textures/` or download more art without saying so first.

## The owner rejected the first after pictures (24 December): "does not look realistic" and "looks like AI slop"
This replaces the order of work above. **Do not repeat these faults:**
- **Shapes first, textures after.** A 10-storey block must not wear a cottage's pitched roof. Walls need depth: recessed windows with frames and sills, a ground floor, cornices, a proper roof edge. Balconies are slabs with thin railings, never solid black blocks.
- **Materials.** Not the same blue-grey stone on everything. Neighbours get different, believable materials (brick, painted plaster, concrete, glass) at true scale (a brick is about 22 cm long).
- **Trees.** No faceted balls, cones with a leaf picture wrapped round them, or brown blobs. A trunk with branches and leaf cards you can see through. You may use reduced Poly Haven tree models (brief 32, CC0) if you can reduce them to the limits.
- **Cars and people.** No box car with flat windows, no stick people. A car needs a real body shape, wheels in arches, glass and lights. **No car close-ups until it has them.**
- **Ground.** Not one flat pale green with a street ending in empty grass: mixed grass and soil, verges, kerbs, yards, and neighbours or a junction at the street ends.
- **Light.** No over-saturated colours or blue walls in shadow; things need contact shadow where they meet the ground.

**Order of work:** one building done really well, then one tree, then one car, each shown close up in the pull request; only then the full street.

**Check before showing the owner anything:** compare each view with real street photos and Cities: Skylines 2 screenshots (**to look at only: never copy from them or put them in the repository**). Write in the pull request what still gives the view away as computer-made, fix the worst three, and repeat until you cannot name an obvious one. A view that fails is not shown as finished. The triangle and texture budgets still apply. If something cannot be made believable with what we have, say so plainly instead of showing it.

