# Progress: ag2/european-buildings

## Current Job
Job A6: Regional buildings as Gemini finishes each set (European, Indian, Chinese) — European regional commercial shops set (`eu_shop_01` to `eu_shop_12`).

## Status
- Files connected:
  - `assets/models/owner/shops/`: 12 European commercial shop models (`eu_shop_01` through `eu_shop_12`) with full 3-level LOD meshes (`_near.glb`, `_mid.glb`, `_far.glb`) and `.model.json` catalogue descriptions (48 asset files total).
  - Repaired UTF-8 BOM in 5 existing catalogue description files (`brick_cottage_v2.model.json`, `bakery_and_cafe_v2.model.json`, `small_office_v2.model.json`, `warehouse_v2.model.json`, `night_warehouse_sample.model.json`) so Godot 4.8 JSON parser loads them cleanly.
  - `tools/model_import/source_shas.txt`: recorded blob SHA-1 hashes for all 36 newly imported `eu_shop_*.glb` files.
  - `assets/CREDITS.md`: added CC0 1.0 license credit for European regional shop models.
  - `tests/test_european_shops.gd`: added test suite verifying metadata, LOD glTF binary magic, BOM-free catalogue files, and ModelCatalogue description parsing.
  - `docs/captures/regional/EUROPEAN_SHOPS_SHOWCASE.png`: 1920x1080 contact sheet for Safar's visual inspection showing 3D isometric perspectives and metadata for all 12 shops.
  - `docs/TESTED.md`: added test report entry.
- What is pushed: this run's commit.
- Half done: none (Job A6 European shops fully connected, checked, and ready).
- Exact next step: Push branch `ag2/european-buildings` and open draft pull request to `claude/final`.
