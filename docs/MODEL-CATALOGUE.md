# Adding building models

A building model is three files in a folder under `assets/models/owner/` (any folder, also a new one):

- `<id>_near.glb`, `<id>_mid.glb` (optional), `<id>_far.glb` (a simple textured box)
- `<id>.model.json`, the description

Smallest description:

```json
{"type": "homes", "density": 1, "wealth": 2}
```

| word | meaning | if left out |
|---|---|---|
| `type` (required) | `homes`, `shops`, `industry`, or a list | |
| `density` (required) | 1, 2 or 3, or a range `[1, 2]` | |
| `wealth` | 1, 2 or 3, or a range | all |
| `size` | plot side in tiles it is meant for, `[1, 2]` | any plot |
| `height` | building heights in metres it suits, `[0, 34]` | any |
| `weight` | how often it is picked next to the others | 3 |
| `corner` | `true` for corner plots only | false |
| `kinds` | building kinds it is only for, such as `["offices"]` | all |
| `order` | keeps the picking order of the first models; leave it out for new ones | after those |

One model can have several uses: `{"rows": [ {...}, {...} ]}`.

Open the project in Godot once so it imports the new GLB files, then check:

```
godot --headless --path . --script res://tools/check_models.gd
```

A refused model is left out and the reason is printed; the game keeps running. A file is refused for: bad or unknown
words, a missing near or far file, a GLB that does not load, more than 60,000 near or 2,000 far triangles, or a size that
shows it was not exported in metres.

One city shows at most 90 different models (`data/owner_buildings.json`, `catalogue`), because each one costs loading
time, memory and draw calls (measured on the sample city, 1080p, Medium: 55 models 688 draw calls at the worst zoom,
110 models 971, the budget is 1,000). With more than that, each city gets its own share, covering every type, density and wealth.

Adding a model changes which model some plots show, also in saved cities (the choice is not stored in the save).
This covers zone buildings only. Parks, services, trees, vehicles and street items are still named in code.
An exported game cannot take new GLB files; they go in before the export.
