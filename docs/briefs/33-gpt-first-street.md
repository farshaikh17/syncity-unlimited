# 33. One finished street with free art (V3-721, continues V3-161), owner: GPT

One street of the showcase block (brief 02) as good as it can be. **Nothing is spread to the rest of the city until the owner approves the pictures.**

1. Finish #320 (the fixed scene and cameras) and take **before** pictures.
2. When V3-720 is on `main` (textures in `assets/textures/`, credited): ground, then trees, then wall, roof and road surfaces through the existing shaders (`terrain_ground`, `foliage`, `building_facade`, `road_surface`). Keep one material per batch (texture arrays), no new draw calls. Reuse what was good in #225.
3. Then cars, only if V3-720 found realistic CC0 ones; otherwise improve our own car shapes and say so.
4. **After** pictures at the same cameras, side by side, and triangles, draw calls and texture memory before and after. Low must still run on Intel UHD graphics: give Low plain or smaller textures.

Do not download art yourself and do not edit `assets/textures/`. While V3-720 is not on `main` yet, do the screen tasks (brief 11).
