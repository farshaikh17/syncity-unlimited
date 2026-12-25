# V3-926: Model packs review & PR reviews (#553, #562, #566)

Reviewer: Antigravity (remote Linux VM)  
Base commit: `origin/main` (`0802b03`)  
Brief: `docs/briefs/53-quaternius-models.md`  
Note: `docs/BOARD.md` was not present on `origin/main` at `0802b03`.

---

## 1. Local model packs in `C:\Users\admin\Downloads\3D`

**Blocked / not accessible from this remote Linux environment.**

- This session runs on a remote Linux VM (`os: linux`, no Windows drive mounts, nothing in `/home/antigravity/upload`).
- Brief 53 explicitly notes: *"needs an AI that can read that folder"*.
- Therefore, **no files were copied** to `assets/models/quaternius/<pack>/`, no licence files from `Downloads\3D` could be verified, and `assets/CREDITS.md` was not modified.
- To finish this part of V3-926: run it from a local AI on the Windows laptop that can read `C:\Users\admin\Downloads\3D`, or upload the packs (with each pack's licence file intact) so they can be inspected here.

---

## 2. Pull request reviews (brief 53, rule 4)

Rule: *same style (clean, slightly cartoonish Quaternius look; do not mix with realistic models), licence recorded, not heavier than what they replace. Pass or fail with the reason.*

### PR #553 — `[V3-815][Antigravity] Trees for forests and streets` (`ag/V3-815-trees`)
- **Verdict: FAIL (style mismatch with brief 53)**
- **Style:** **Fail.** Built for the *earlier* realistic art direction using photorealistic ambientCG leaf cutouts (`leaf_cutout_01`, `leaf_cutout_02`) and Poly Haven bark texture (`tree_bark_ph_01`). Under brief 53 (*"One style only; do not mix it with realistic models"*), it does not match the clean stylized Quaternius look.
- **Licence recorded:** **Pass.** `assets/CREDITS.md` credits `assets/textures/foliage_atlas_512.png` as CC0 1.0 (derived from existing CC0 ambientCG leaf sets + procedural conifer needles).
- **Weight vs replaced:** **Pass.** Close meshes go from 33–130 tris to 206–564 tris (well under the 2,500 limit), mid LODs stay 5–30 tris (limit <= 140), far LOD stays 4 tris, and all trees share one `ShaderMaterial` (zero added draw calls).
- **Visual check (viewed directly):**
  - `after_close.png`: Broadleaf tree in foreground with flared, furrowed brown bark trunk forking into angled branches and dense layered maple leaf-spray cards, casting an irregular dappled shadow on bright green grass; street trees, birch, tiered pine, narrow cypress, and weeping willow stand behind.
  - `after_lineup.png`: Six distinct species silhouettes plus street trees along a grey road. Technically clean and readable, just photorealistic rather than Quaternius-style.

### PR #562 — `[V3-816][OpenCode, chat 10] Trial CC0 cars, train, animated citizen & animal GLBs` (`oc/V3-816-trial-cc0-cars-train-citizen-animal`)
- **Verdict: FAIL (missing licences, missing CREDITS, false animation claim, no LODs, heavy buildings)**
- **Style:** Likely **pass** on Quaternius source packs (Downtown City MegaKit / Quaternius assets), **but unverified visually** because the PR includes **zero screenshots/renders**.
- **Licence recorded:** **Fail.**
  - `assets/CREDITS.md` is **not modified at all**.
  - Only **one** licence file is present (`assets/models/cc0_trial/licenses/License_Standard.txt`), which covers only **Downtown City MegaKit** (`quaternius.com`, CC0 1.0). There are **no licence files** for the Car Pack (`NormalCar1`), Train Pack (`CargoTrain_Wagon`), Animated Men (`Male_Casual`), or Farm Animals (`Pig`).
- **Weight & technical issues (measured from git blobs):**
  - **Total added size:** `20,534,561` bytes (**19.58 MB**), including duplicate `.obj`/`.mtl` source files committed alongside `.glb` files.
  - **Textures:** All PNGs in `building/` are <= 1024 px (`1024x1024` for base/normal/ORM, `512x512` for interiors).
  - **Animation claim is inaccurate:** `Male_Casual.glb` has **`0` animations** (1 mesh, 1 mat, 1,854 tris) — static OBJ conversion, not animated.
  - **Triangle counts / materials (no far LODs added anywhere):**
    | Asset | Triangles | Anims | Materials | Size |
    | --- | ---: | ---: | ---: | ---: |
    | `animal/Pig.glb` | 562 | 0 | 1 | 60.4 KB |
    | `car/NormalCar1.glb` | 2,954 | 0 | 1 | 312.7 KB |
    | `citizen/Male_Casual.glb` | 1,854 | 0 | 1 | 196.7 KB |
    | `train/CargoTrain_Wagon.glb` | 8,096 | 0 | 1 | 855.0 KB |
    | `building/Building_Medium_2_001.gltf` | 25,612 | 0 | 12 | ~2.44 MB `.bin` |
    | `building/Building_Small_1.gltf` | 18,344 | 0 | 13 | ~1.56 MB `.bin` |
  - Building models carry **12–13 separate materials** (12–13 draw calls each unless merged/batched) and 18k–25k triangles with no far versions. Train wagon is 8,096 tris; car is 2,954 tris; citizen is 1,854 tris.

### PR #566 — `[V3-819][Codex] Street props batch 1 (benches, lamps, bus stops, bins, lights, signs)` (`gpt/V3-819-street-props-batch-1`)
- **Verdict: FAIL as drop-in replacements / PASS on style & licence (merge materials or add LODs before wiring)**
- **Style:** **Pass.** Clean, slightly cartoonish low-poly proportions with flat untextured materials — matches the Quaternius look well.
- **Licence recorded:** **Pass.** `assets/CREDITS.md` credits `assets/models/street_props/*.glb` as original Syncity Unlimited work under CC0 1.0, reproducible via `tools/blender/make_street_props.py`.
- **Weight vs replaced:** **Fail (for direct replacement).** File sizes are tiny (`246,016` bytes / **0.23 MB** total), but every GLB has **3–5 separate material surfaces** and **no far LOD**:
  | Prop | Triangles | Materials | GLB size |
  | --- | ---: | ---: | ---: |
  | `park_bench.glb` | 644 | 4 | 44.1 KB |
  | `street_lamp.glb` | 372 | 3 | 23.9 KB |
  | `bus_stop.glb` | 940 | 5 | 73.5 KB |
  | `trash_bin.glb` | 592 | 3 | 34.8 KB |
  | `traffic_light.glb` | 740 | 5 | 41.3 KB |
  | `road_sign.glb` | 192 | 3 | 15.4 KB |
  - Existing procedural street furniture uses **1 single vertex-coloured surface** per prop. Swapping in 3–5 materials per prop multiplies draw calls unless baked to 1 material/atlas (or vertex colours) before wiring into `game/road_furniture.gd`.
- **Visual check (viewed directly):**
  - `lineup.jpg`: Six props lined up on a pale-grey concrete pavement strip against a neutral grey backdrop — wooden-slat bench with dark metal legs, tall slender grey lamp with angled head, grey-framed glass bus shelter with wooden bench and timetable card, muted green cylindrical-topped trash bin with dark slot, grey traffic-light pole with red/amber/green lenses, and thin pole holding a blue sign with a white right arrow. Clean and well-proportioned.

---

## Summary table

| Item | Style (Quaternius) | Licence / CREDITS | Weight / LODs | Verdict |
| --- | --- | --- | --- | --- |
| `C:\Users\admin\Downloads\3D` | Not accessible on remote Linux VM | Not accessible | Not accessible | **Blocked** (needs local laptop AI or uploaded packs) |
| PR #553 (trees) | Realistic (mismatch) | Pass (CC0 in `CREDITS.md`) | Pass (206–564 tris, 1 mat, LODs kept) | **FAIL** (style mismatch with brief 53) |
| PR #562 (trial CC0 models) | Unverified (no images) | Fail (no `CREDITS.md`, only 1 of 5 licences) | Fail (19.58 MB, dup `.obj`, 0 anims on citizen, 18k–25k tri / 12–13 mat buildings, no LODs) | **FAIL** |
| PR #566 (street props) | Pass (clean low-poly) | Pass (CC0 in `CREDITS.md`) | Fail for drop-in (0.23 MB, but 3–5 mats/prop, 192–940 tris, no LODs) | **FAIL** until merged to 1 mat / LOD added |
