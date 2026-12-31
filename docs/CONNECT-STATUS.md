# Model Connection Status

Track record of imported models, file-only entries, and rejections.

## File-only models (GLB exists but no .model.json - needs manual connect or Blender)

### Towers
- `tower_01` (01_near.glb, 01_mid.glb, 01_far.glb): GLB files too large/complex to fix without Blender. No .model.json file.
- `tower_04` (04_near.glb, 04_mid.glb, 04_far.glb): GLB files too large/complex to fix without Blender. No .model.json file.
- `tower_05` (05_near.glb, 05_mid.glb, 05_far.glb): GLB files too large/complex to fix without Blender. No .model.json file.
- `tower_06` (06_near.glb, 06_mid.glb, 06_far.glb): GLB files too large/complex to fix without Blender. No .model.json file.
- `tower_08` (08_near.glb, 08_mid.glb, 08_far.glb): GLB files too large/complex to fix without Blender. No .model.json file.
- `tower_10` (10_near.glb, 10_mid.glb, 10_far.glb): GLB files too large/complex to fix without Blender. No .model.json file.
- `tower_16` (16_near.glb, 16_mid.glb, 16_far.glb): GLB files too large/complex to fix without Blender. No .model.json file.

### Industry
- `farm_field_veg` (farm_field_veg_near.glb, farm_field_veg_mid.glb, farm_field_veg_far.glb): GLB files incompatible with game. No .model.json file.

### Rejected Models (per APPROVED-MODELS.md)
- Power stations (B12 Nuclear, G2 Coal/Gas/Oil): Rejected per 30 Dec evening verdict - "power stations redo" being redone.
- `x10_mansion_rotunda_palazzo`: Rejected per 29 Dec evening verdict - textures wrong and buildings too small (high-wealth mansions).
- `x10_mansion_wave_modern`: Same rejection reason as above.

### Models Left Out (per MODEL-IMPORT-REPORT.md)
- `softball_ground_v1`: Approved but left out - "someone connects it by hand on another branch"
- `utility_garbage_dump`: Not approved yet: being redone
- `utility_water_pumping_station`: Not approved yet: being redone

## Successfully Imported by Auto-import (from COMBINE-30DEC)

The automatic import workflow added 149 models successfully:
- 104 models added and connected (homes, shops, industry, services, civic)
- 45 bridge/tunnel/harbour pieces added as files-only (game code picks up by name)

See `docs/MODEL-IMPORT-REPORT.md` for the full list.

## Models Added by Manual Connection (oc/connect-models branch)

### Sports Fields
- None currently - b7_* sports fields and softball_ground_v1 were rejected or missing GLB files

### Power Stations
- None currently - g2_* and b12_* power stations were rejected per APPROVED-MODELS.md

## Summary
- Total GLB files imported: ~925 from origin/drive/models
- Models with .model.json: 145 (passes check_models.gd)
- Models file-only: 21 (bridges, tunnels, harbour pieces, towers 01/04/05/06/08/10/16, farm_field_veg)
- Models rejected: 4+ (power stations B12/G2, mansion wave_modern/rotunda_palazzo)
- Models left out: 5+ (softball_ground_v1, utility_garbage_dump, utility_water_pumping_station, etc.)

Last updated: December 2026