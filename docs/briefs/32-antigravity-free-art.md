# 32. Download the free art (V3-720), owner: Antigravity. One short run.

**Only CC0, no purchase, no sign-up.** Sources checked on 2026-12-24:
- **ambientCG**: CC0 for all asset files (docs.ambientcg.com/license). Good for surfaces. It has **no** tree or car models (its 34 3D models are food, a stump and a stick).
- **Poly Haven**: CC0 (polyhaven.com/license). Has surfaces and some trees, for example `fir_tree_01`, `pine_tree_01`, `tree_small_02`, `island_tree_03`. They are very detailed film assets: expect to need heavy reduction. Use normal downloads or its public API under its terms; never scrape.
- **Cars:** no realistic CC0 car set is known to us. The CC0 car packs we know of (Kenney, Quaternius) look cartoonish. Spend a little time looking; if nothing realistic with a clear CC0 licence exists, **say so and add none**. Never take a car from a site whose licence or origin is unclear.

## Bring in, in this order (stop cleanly if credits run low)
1. Surfaces, 1K, colour + normal + roughness: asphalt (2), pavement slabs or setts (2), concrete (2), brick (3), plaster (3), roof tiles (2), flat roof or gravel (1), grass (2), soil (1), rock (1), sand (1), bark (2).
2. Leaf and grass cut-outs with transparency, if available.
3. Two or three trees, reduced; if they cannot be reduced, bring only their bark and leaf textures.

## Where and limits
- `assets/textures/<name>/` and `assets/models/nature/`. Godot import settings: mipmaps on, GPU compressed.
- Textures at most **1024 px**, JPG (quality about 85); one surface at most 2 MB. A model file at most 3 MB; tree close at most 3,000 triangles, mid at most 400, far a flat card. **All new art together at most 80 MB.**
- One line per file or folder in `assets/CREDITS.md`: **source, link to the asset page, licence (CC0), date** (a test fails otherwise).
- Change no game code. List in the pull request what you took, sizes, and what you could not get.
