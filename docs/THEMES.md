# City looks and the futuristic expansion (V3-50 to V3-56)

**Looks:** Indian, American, European, glass, futuristic, and single colour (any colour). Pick at New City, or later in World > Look. A look covers the whole city; a district can have its own; "mixed" blends looks by weight. Industry, farms and other roles a look does not cover keep their classic shape, painted in the look's colours. Mods can add looks (`themes.json`, see MODDING.md).

**Code:** `data/themes.json`, `sim/city_themes.gd` (choosing/mixing), `game/buildinggen/theme_*.gd` (shapes), `ui/theme_panel.gd`. A building's look is `b["theme"]`; its style id is `theme:base`. Saved in `wide.city_theme / theme_mix / mono_colour`; old saves load as classic.

**Futuristic:** Fusion Plant (clean power), Holo Plaza (park), Skyspire Tower (3x3 landmark; add sections homes x2, market x2, offices x2, garden, crown; sections take no land and raise the home, shop and office limits). Unlocked by the "mega" milestone. Code: `game/buildinggen/future_landmarks.gd`, `sim/extensions.gd` (`stack` flag).

**Pictures:** `docs/images/themes/`. Render with `tools/shot_city_themes.gd`, `tools/shot_themes.gd`, `tools/shot_future.gd`.

**Cost (showcase city, 206 buildings, normal camera 140 m, software renderer, so only the counts matter):**

| Look | Draw calls | Triangles |
|---|---|---|
| classic | 401 | 438,630 |
| Indian | 400 | 448,981 |
| American | 399 | 439,296 |
| European | 399 | 435,359 |
| Glass | 401 | 422,415 |
| Futuristic | 402 | 448,143 |
| One colour | 401 | 439,190 |

Draw calls do not change; triangles move by under 3%. Frame rate on Intel UHD was not measured (no such hardware in the cloud).
