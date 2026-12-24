# 41. Trees and ground that look finished (24 December)

**Later on 24 December: the OpenCode trials failed and are stopped. Antigravity does both, ground first (see its queue in `TASKS.md`).**

The owner rejected the look again: cone and blob trees, flat pale green ground, washed-out far views. ChatGPT is off graphics. **Two trials first** (changed 24 December, evening): OpenCode chat 10 does only the tree, chat 11 only the ground. Each opens a draft pull request and stops for review. A no-Godot rule does not apply to these two: they need Blender or Godot to show pictures, one run at a time. **Antigravity** meanwhile does light and far views, then streets, and leaves `tree_models.gd` and `terrain_ground.gdshader` alone until the trials are reviewed.

## What failed before (do not repeat)
- V3-815 (branch `gpt/V3-815-trees`): flat see-through leaf cards with bare trunk and sticks showing. They read as paper fans or dead saplings, and parks looked empty.
- Older trees: smooth cones, faceted blobs and brown lumps, mixed in one view.
- Good from that branch, keep it: the loading of `.glb` trees for streets, gardens, parks, civic lots and planted forests, the near/mid/far switching and its tests. Replace the models.

## First step only: one tree and one patch of ground, then stop for review
**Tree** (one broadleaf, Blender script `tools/blender/make_trees.py`, own design, CC0 textures only, `assets/textures/`):
- Close: a dense rounded crown about as wide as two thirds of the height, the same shape from every side, little sky through the middle, leaves breaking only the edge, trunk forking into the crown, light and dark clumps, a soft shadow.
- Play height (the normal camera): reads as a full tree, not a ball and not sticks.
- Far: keeps its colour and mass; a group of them reads as woodland.
- Limits: close 2,500 triangles or fewer, middle 140 or fewer, far uses the existing batches; one shared leaf texture, 512 px.

**Ground** (`game/shaders/terrain_ground.gdshader` and what feeds it):
- Close: grass, soil and bare patches from the CC0 textures, no smooth plastic colour, no visible repeating squares.
- Play height: patches of two or three greens and earth, a clear edge at pavements and water.
- Far: deeper, warmer green with variation, not pale yellow; no wash-out.

**Limits for the whole view:** Low and Medium stay within 1,000 draw calls and 700,000 triangles. The target laptop has Intel UHD graphics only.

**Show:** before and after at close, play height and far (`tools/capture.gd`), beside one real photograph of a tree and one of ground, with a plain list of what still differs. Open a draft pull request and stop. Nothing else until the review says yes.

## After the yes, in this order
More tree kinds (four at least), then light and far views, then streets (V3-817, start from `gpt/V3-817-close-streets`: its kerbs and paving cannot yet be seen), cars (V3-816 is in, still toy-like), and putting Blender buildings into the game (V3-819, start from `gpt/V3-819-commercial-buildings`: keep its loading, fitting, night windows and tests; fix offices that turned near-black, repeated copies and unreadable signs).
