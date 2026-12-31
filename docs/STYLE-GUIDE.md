# Syncity Unlimited — Visual & 3D Asset Style Guide (JOB X13)

*Compiled by Gemini Worker 1 from direct inspection of approved Syncity
Unlimited previews in Google Drive, SYNCITY QUEUE 9, and SYNCITY
RULEBOOK. Every figure, hex value, and rule below reflects only what is
directly visible in approved and rejected work.*

## 1. Approved Reference Previews (Included in This Folder)

All nine reference images below are copied directly into
Results/STYLE_GUIDE:

1.  ref_01_tv_film_studio_approved.png — TV and Film Studio (Pass 2
    > Repaired; Near 3,452 / Mid 1,696 / Far 122 tris)

2.  ref_02_brick_cottage_v3_approved.png — Brick Cottage V3 (14.0 × 9.50
    > × 14.0 m; Near 648 / Mid 492 / Far 102 tris)

3.  ref_03_bakery_and_cafe_v3_approved.png — Bakery & Cafe V3 (16.1 ×
    > 10.28 × 14.0 m; Near 1,166 / Mid 968 / Far 104 tris)

4.  ref_04_small_office_v3_approved.png — Small Office V3 (18.2 × 12.15
    > × 14.0 m; Near 1,276 / Mid 1,120 / Far 98 tris)

5.  ref_05_warehouse_v3_approved.png — Warehouse V3 (28.0 × 11.05 × 20.0
    > m; Near 848 / Mid 656 / Far 92 tris)

6.  ref_06_winery_v3_approved.png — Winery V3 (4-angle PBR preview)

7.  ref_07_mid_rise_apartments_v3_redo_approved.png — Mid-Rise
    > Apartments V3 Redo (20.7 × 23.35 × 16.6 m; Near 5,404 / Mid 3,948
    > / Far 108 tris; shows embedded Albedo, OpenGL Normal, and
    > Roughness maps)

8.  ref_08_x2_power_stations_coal_oil_gas_nuclear_approved.png — X2
    > Power Stations V3 Redo (**Approved**: Coal 2,262 tris, Oil 1,992
    > tris, Gas 1,720 tris, Nuclear 2,804 tris; **Rejected on same
    > sheet**: Hydro Dam 992 tris, Solar Grid Hub 1,524 tris)

9.  ref_09_x4b_side_menu_3d_icons_approved.png — X4B Full 36 Side-Menu
    > 3D Icons (Style A Isometric Miniature Diorama on Style B dark
    > translucent HUD tiles — quality target for icons)

## 2. Textures and Materials

Every approved 3D building uses **embedded PBR textures** inside the
.glb (never flat untextured solid-colour boxes):

- **Three-map PBR pipeline** (explicitly illustrated on
  > ref_07_mid_rise_apartments_v3_redo_approved.png):

  - **Albedo (Base Color)**: Rich surface variation per brick, stone
    > block, timber plank, or corrugated rib with clear mortar joints,
    > seam lines, and subtle weathering.

  - **Normal Map (OpenGL Y+)**: Crisp recessed mortar lines, vertical
    > siding ribs, roof standing seams, and stone block relief so
    > surfaces catch directional light cleanly at isometric zoom.

  - **Roughness / MetallicRoughness Map**: High roughness (~0.75–0.92)
    > on matte masonry, brick, concrete, asphalt, and turf; lower
    > roughness (~0.25–0.45) and metallic response on galvanized roofs,
    > stainless tanks (winery_v3), safety railings, and glazing.

- **Readable architectural contrast**: Approved buildings separate
  > ground-floor plinths/bases (limestone, travertine, or concrete) from
  > upper facades (brick, terracotta, cedar timber, or corrugated metal)
  > using horizontal trim bands, cornices, awnings, or parapet copings.

- **Ground planes & lot detail**: Paved asphalt lots with crisp
  > yellow/white parking and loading-zone striping (tv_film_studio),
  > concrete sidewalks/plinths (small_office_v3,
  > mid_rise_apartments_v3_redo), or gravel/turf yards
  > (brick_cottage_v3, winery_v3).

- **Signage**: High-contrast dark-background plaques with crisp light or
  > warm-gold lettering mounted over main entrances or parapets (STAGE
  > 1, SUNRISE BAKERY, NORTHSTAR, APEX LOGISTICS).

## 3. Colour Palette (Measured Hex Values from Approved Previews)

All hex values below were sampled directly from the lit material
surfaces of the approved reference previews:

| **Material / Role**                 | **Sampled Hex** | **Observed In**                                                |
|-------------------------------------|-----------------|----------------------------------------------------------------|
| Fluted Terracotta Cladding (albedo) | \#D0875F        | mid_rise_apartments_v3_redo                                    |
| Ochre Brick                         | \#936C46        | brick_cottage_v3                                               |
| Warm Red-Brown Brick                | \#724A2E        | bakery_and_cafe_v3, x2 power plant bases                       |
| Cedar Timber Cladding               | \#85623D        | small_office_v3                                                |
| Timber Barn Wall                    | \#785132        | winery_v3                                                      |
| Warm Limestone / Travertine Base    | \#9D9385        | bakery_and_cafe_v3, mid_rise_apartments_v3_redo                |
| Architectural Concrete Wall         | \#797670        | tv_film_studio                                                 |
| Cooling Tower Concrete              | \#959792        | x2 Coal & Nuclear power stations                               |
| Galvanized Corrugated Roof          | \#A0A1A5        | warehouse_v3                                                   |
| Stainless Tank Steel                | \#B1B4BA        | winery_v3                                                      |
| Sage-Grey Corrugated Siding         | \#4D5654        | warehouse_v3                                                   |
| Industrial Blue Steel Siding        | \#2C4F6A        | x2 Gas CCGT power plant                                        |
| Recessed Blue-Grey Window Glass     | \#27425A        | small_office_v3, brick_cottage_v3, mid_rise_apartments_v3_redo |
| Dark Charcoal Standing-Seam Roof    | \#30373D        | brick_cottage_v3, winery_v3                                    |
| Slate-Green Shingle Roof            | \#46554D        | bakery_and_cafe_v3                                             |
| Asphalt Lot / Paving                | \#555759        | tv_film_studio, warehouse_v3, x2 power stations                |
| Crimson Fascia Accent               | \#A2372F        | tv_film_studio                                                 |
| Safety Red Band / Trim              | \#9D241C        | x2 Coal, Oil & Nuclear cooling towers/stacks                   |
| Yellow Lot / Hazard Striping        | \#DEB53D        | tv_film_studio                                                 |
| Lawn / Turf Green                   | \#568038        | brick_cottage_v3, winery_v3                                    |

*Palette rule*: Grounded, slightly desaturated architectural tones
dominate walls, roofs, and paving; high-chroma accents (crimson fascia
\#A2372F, safety red \#9D241C, yellow striping \#DEB53D, striped cafe
awnings) are used sparingly for focal readability.

## 4. Level of Detail (LOD) & Triangle Budgets

Measured directly from the approved preview headers:

| **Approved Asset**          | **Footprint & Height (m)** | **Near LOD (tris)** | **Mid LOD (tris)** | **Far LOD (tris)** |
|-----------------------------|----------------------------|---------------------|--------------------|--------------------|
| brick_cottage_v3            | 14.0 × 14.0 × 9.50 m       | 648                 | 492                | 102                |
| warehouse_v3                | 28.0 × 20.0 × 11.05 m      | 848                 | 656                | 92                 |
| bakery_and_cafe_v3          | 16.1 × 14.0 × 10.28 m      | 1,166               | 968                | 104                |
| small_office_v3             | 18.2 × 14.0 × 12.15 m      | 1,276               | 1,120              | 98                 |
| x2 Gas CCGT Plant           | Utility lot                | 1,720               | —                  | —                  |
| x2 Oil Power Plant          | Utility lot                | 1,992               | —                  | —                  |
| x2 Coal Thermal Station     | Utility lot                | 2,262               | —                  | —                  |
| x2 Nuclear Station          | Utility lot                | 2,804               | —                  | —                  |
| tv_film_studio (Pass 2)     | Studio compound            | 3,452               | 1,696              | 122                |
| mid_rise_apartments_v3_redo | 20.7 × 16.6 × 23.35 m      | 5,404               | 3,948              | 108                |

**Observed LOD guidelines**:

- **Near LOD**: ~650–1,300 tris for small
  > residential/commercial/warehouse buildings; ~1,700–3,500 tris for
  > medium civic, studio, and power/utility facilities; up to ~5,400
  > tris for tall multi-story urban buildings with balconies and full
  > 4-sided recessed windows.

- **Mid LOD**: Typically ~50%–85% of Near tris (~490–1,700 tris for
  > small/medium, ~3,950 tris for dense mid-rise). Preserves primary
  > silhouette, windows, roof equipment, and main signage while
  > simplifying small props, railings, and secondary trim.

- **Far LOD**: Consistently **90–125 tris** across all building
  > footprints. Preserves the recognizable massing silhouette, roof
  > colour/trim band, and major lot markings with zero tiny ground
  > clutter (see tv_film_studio Far LOD panel at 122 tris).

## 5. Real Sizes in Metres & Coordinate Convention

- **Origin & Grounding**: center_xz = \[0.0, 0.0\], min_y = 0.0
  > (verified on mid_rise_apartments_v3_redo_preview.png).

- **Observed real-world footprints & heights**:

  - Small house / cottage: 14.0 × 14.0 m, height 9.50 m

  - 2-story local shop / cafe: 16.1 × 14.0 m, height 10.28 m

  - 3-story small office: 18.2 × 14.0 m, height 12.15 m (~3.5–3.8 m per
    > floor)

  - Industrial warehouse: 28.0 × 20.0 m, height 11.05 m

  - 6-story + penthouse mid-rise apartment: 20.7 × 16.6 m, height 23.35
    > m (~3.3–3.5 m per floor)

- Scale must read realistically next to adjacent buildings and road
  > lanes — undersized lots (such as the rejected L2-14 mansions) fail
  > review.

## 6. Windows

- **Full 4-sided glazing**: Every approved building wraps windows
  > cleanly around front, sides, and rear elevations (never leaving
  > blank rear walls; see rear 3/4 views of brick_cottage_v3,
  > bakery_and_cafe_v3, small_office_v3, warehouse_v3,
  > mid_rise_apartments_v3_redo, and tv_film_studio).

- **Recessed & framed**: Dark slate-blue / blue-grey glass (#27425A) set
  > inside dark charcoal mullions/frames and light stone/concrete sills
  > or surrounds.

- **Ground-floor differentiation**: Retail, lobby, and service facades
  > use larger storefront/entry glazing under canopies or striped
  > awnings (bakery_and_cafe_v3, small_office_v3,
  > mid_rise_apartments_v3_redo), while industrial/studio rear walls use
  > high clerestory windows (tv_film_studio, warehouse_v3).

## 7. Roofs

Two clear roof families appear across approved models:

- **Pitched / Gabled Roofs** (brick_cottage_v3, bakery_and_cafe_v3,
  > warehouse_v3, winery_v3): Standing-seam dark charcoal metal
  > (#30373D), slate-green shingles (#46554D), or ribbed galvanized
  > metal (#A0A1A5), broken up by dormers, brick chimneys, or ridge
  > vents.

- **Flat Parapet Roofs** (small_office_v3, tv_film_studio,
  > mid_rise_apartments_v3_redo, x2 power stations): Textured dark grey
  > gravel/membrane roofs framed by raised parapet walls/copings (dark
  > charcoal, concrete, or crimson fascia \#A2372F) and populated with
  > readable rooftop equipment — HVAC chillers, skylights, solar panels,
  > satellite dishes, vents, or rooftop pergolas.

## 8. The Game's Own Trees (29 December Rule)

- Earlier approved v3 previews (bakery_and_cafe_v3, small_office_v3)
  > still contained simple cone trees, and mid_rise_apartments_v3_redo
  > used multi-clump leafy trees.

- **Current binding rule (SYNCITY RULEBOOK & SYNCITY QUEUE 9, 29
  > December)**: **Custom simple trees (cones, balls, cubes) are
  > strictly forbidden on all new and redone models.**

- Use only the game's own tree assets from assets/models/owner/trees in
  > farshaikh17/syncity-unlimited. Where a worker cannot fetch the repo
  > trees (for example, in an offline cloud build), render and export
  > the building **cleanly without trees**, leaving turf or planters
  > ready for engine-side tree placement.

- **1:1 Preview Rule**: Every preview picture must show the exact .glb
  > geometry with zero extra props added only for the screenshot.

## 9. Icons & UI Quality Reference

- **Approved quality bar**: ref_09_x4b_side_menu_3d_icons_approved.png
  > (JOB X4B — 36 isometric 512×512 transparent RGBA miniature diorama
  > icons displayed on Style B dark translucent HUD tiles).

- **Typography**: Space Grotesk font; consistent menu interaction across
  > all side lists.

## 10. What Was Rejected and Why

Recorded directly from SYNCITY QUEUE 9 owner verdicts and the inspected
x2 preview sheet:

| **Rejected Item**                                               | **Why It Was Rejected**                                                                                                                                                                                                  |
|-----------------------------------------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| **X4** side menu icons                                          | Very bad — code-drawn simple flat shapes instead of rich 3D isometric diorama icons (replaced by approved **X4B**).                                                                                                      |
| **SC-85** lotus observatory                                     | Looked like a generic glass house instead of an observatory shaped like a lotus (needed an observatory dome, telescope slit, and lotus petals).                                                                          |
| **L2-14** high-wealth mansions                                  | Too small in real-world scale and lacked rich stone, brick, roof, and window textures.                                                                                                                                   |
| **L2-16** slim high-wealth towers                               | Lacked sufficient facade detail and surface texture.                                                                                                                                                                     |
| **L5-23** suspension bridges                                    | Looked childish; lacked real bridge engineering (proper towers, main cables, vertical hangers, deck girders, road markings, concrete/steel textures).                                                                    |
| **V1 & V2** original v3 Mid-Rise Apartments & Villa with Garden | Too little surface texture and bad simple trees (V1 redo with fluted terracotta/travertine/cedar PBR was subsequently approved).                                                                                         |
| **X2** Hydro Dam (992 tris) & Solar Grid Hub (1,524 tris)       | On ref_08, the Hydro Dam read as a blocky grey slab with a yellow bar instead of a believable dam wall, spillway, and water; the Solar Grid Hub used small jagged panels instead of large, clean, readable solar arrays. |
| **X7** original commercial vehicles                             | Looked like plain boxes instead of detailed recognizable vehicles (contrast with approved buses and service vehicles).                                                                                                   |
| **Earlier Power Stations redo & Sewage/Water Works redo**       | Failed visual quality review for insufficient architectural realism and detail.                                                                                                                                          |
| **Services side list**                                          | Rejected for inconsistent menu behaviour — all menus must work the same way.                                                                                                                                             |
| **Any model with custom simple trees**                          | Cones, balls, and cubes break visual cohesion; rejected under the 29 December rule.                                                                                                                                      |
