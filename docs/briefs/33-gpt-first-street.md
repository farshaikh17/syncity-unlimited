# 33. One finished street with free art (V3-721, continues V3-161), owner: GPT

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
