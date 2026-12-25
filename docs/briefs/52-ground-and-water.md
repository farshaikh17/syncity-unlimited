# 52. Ground and water (V3-921)

The owner, 26 December: colour, flatness, everything. In Antigravity's earlier far-view pictures the grass was greener and the water much bluer; **in the game on the laptop it is not**.

## First find out why pictures and game differ
Not checked yet. Likely causes:
- **Season and weather tints:** the ground shader mixes grass toward brown in the bare and autumn seasons and pale straw in the dry one (`season_bare`, `season_autumn`, `season_dry`, set in `game/weather_view.gd`).
- Time of day, overcast fog, exposure and saturation 0.90 (`game/day_night.gd`). The pictures use a fixed noon.
- The laptop build may be older than the merge (#520, #540). Say which commit was tested.

Render the far view in every season, in clear and cloudy weather, on a new city exactly as a player starts it.

## Wanted
- Clearly green grass and clearly blue water from far away, in every season but snow (autumn may be warmer, never brown mud).
- Visible relief: hills read through shading; fields and forest differ; no flat one-colour plain; no repeating squares; shores clear.
- **Cheaper than today** (brief 51): fewer texture reads and noise calls per pixel, less or no see-through water on Low and Medium. Clean and slightly cartoonish is the style (brief 53), so simple colour is welcome.
- Before and after pictures: far, neighbourhood, street, same camera; say what is in each.
