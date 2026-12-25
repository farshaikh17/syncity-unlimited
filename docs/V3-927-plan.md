# V3-927 Pack models in the game — plan (blocked on V3-926)

## Status: claimed, blocked

Branch: `oc/V3-927-pack-models`  
Owner: OpenCode (chat 12)  
Depends on: V3-926 (Quaternius pack review → `assets/models/quaternius/` copied) and V3-925 merged. Neither is on `main` yet, so `assets/models/quaternius/` does not exist.

## What V3-927 must do (once assets exist)
Wire Quaternius pack models into the four view files, one group per pull request, each with a far (LOD) version, without dropping FPS (brief 51):
- `game/building_view.gd` — buildings from the pack, far box/mid LOD versions
- `game/car_sampler.gd` + `game/vehicle_models.gd` — vehicles from the pack, far versions
- `game/pedestrian_view.gd` — people from the pack, far versions

## Current state on main (reference, not Quaternius)
All four files already implement models + far LOD using existing blender assets under `assets/models/blender/`:
- `vehicle_models.gd` `get_mesh(body, detail)` loads `res://assets/models/blender/vehicles/<name>.glb` at detail 0 and uses procedural detail 1/2 far models.
- `building_view.gd` already has `lod_full_distance`/`lod_cull_distance`, `_chunk_mid_meshes`, `_chunk_lod_boxes`.
- `car_sampler.gd` already calls `VehicleModels.get_mesh` with `_pick_detail()`.
- `pedestrian_view.gd` draws people with a procedural mesh (`get_pedestrian_mesh`); no person GLB exists yet.

## Gap / what is missing
- Quaternius pack assets copied to `assets/models/quaternius/<pack>/` (V3-926).
- Licence confirmation for each pack (CC0 required; record beside files + one line per pack in `assets/CREDITS.md`).
- A person/citizen GLB (none exists on main yet).

## Plan once unblocked
1. V3-926 lands `assets/models/quaternius/<pack>/` + CC0 recorded.
2. For each group (buildings, vehicles, people): open its own PR, point the view file at the pack glb paths, add far LOD versions, verify FPS does not drop, add tests, push, never merge.
